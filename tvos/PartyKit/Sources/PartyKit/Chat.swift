import Foundation
import Observation

/// A line of the chat (chat.go's say, web/viewer/types.ts ChatLine): someone's message, or the party's
/// own note ("Sam joined", a page turned)
public struct ChatLine: Decodable, Equatable, Identifiable, Sendable {
    public enum Kind: String, Decodable, Sendable { case msg, system }
    public let type: Kind
    public let name: String?
    public let text: String
    public let at: Double
    public var id: String { "\(at) \(name ?? "") \(text)" }

    public init(type: Kind, name: String?, text: String, at: Double) {
        self.type = type
        self.name = name
        self.text = text
        self.at = at
    }
}

/// What the host says on the chat socket, as far as this app cares: the rest (apps, documents, subtitles)
/// is the viewer page's, and is let by
public enum FromHost: Equatable, Sendable {
    case hello(history: [ChatLine], online: [String])
    case line(ChatLine)
    case online([String])
    case full
    case other

    public static func decode(_ data: Data) -> FromHost {
        struct Head: Decodable { let type: String }
        struct Hello: Decodable { let history: [ChatLine]?; let online: [String]? }
        struct Online: Decodable { let online: [String]? }
        let json = JSONDecoder()
        guard let head = try? json.decode(Head.self, from: data) else { return .other }
        switch head.type {
        case "hello":
            guard let h = try? json.decode(Hello.self, from: data) else { return .other }
            return .hello(history: h.history ?? [], online: h.online ?? [])
        case "msg", "system":
            guard let l = try? json.decode(ChatLine.self, from: data) else { return .other }
            return .line(l)
        case "online":
            return .online((try? json.decode(Online.self, from: data))?.online ?? [])
        case "full":
            return .full
        default:
            return .other
        }
    }
}

/// What this app says on it (chat.go): its name, once and on every reconnect, and what's typed
public enum ToHost: Encodable, Sendable {
    case join(name: String)
    case say(text: String)

    private enum Keys: String, CodingKey { case type, name, text }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: Keys.self)
        switch self {
        case let .join(name):
            try c.encode("join", forKey: .type)
            try c.encode(name, forKey: .name)
        case let .say(text):
            try c.encode("say", forKey: .type)
            try c.encode(text, forKey: .text)
        }
    }
}

/// A name as chat.go takes one: trimmed, at most 40 characters (nameMax)
public func partyName(_ s: String) -> String {
    String(s.trimmingCharacters(in: .whitespacesAndNewlines).prefix(40))
}

/// The party's chat, kept up for a view: connected while it's wanted, again after a drop (1 s, doubling to
/// 10 s, as the page does), over when the host quits (they close with 1001: Going Away) or is full.
@MainActor @Observable
public final class Chat {
    public enum State: Equatable, Sendable { case connecting, connected, reconnecting, full, ended }

    public private(set) var lines: [ChatLine] = []
    public private(set) var online: [String] = []
    public private(set) var state: State = .connecting
    public static let kept = 200

    private let link: PartyLink
    private let name: String
    private let session: URLSession
    private var task: URLSessionWebSocketTask?
    private var running: Task<Void, Never>?

    public init(link: PartyLink, name: String, session: URLSession = .shared) {
        self.link = link
        self.name = partyName(name)
        self.session = session
    }

    public func start() {
        guard running == nil else { return }
        running = Task { [weak self] in await self?.run() }
    }

    public func stop() {
        running?.cancel()
        running = nil
        task?.cancel(with: .goingAway, reason: nil)
        task = nil
    }

    public func say(_ text: String) {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        send(.say(text: String(text.prefix(500))))
    }

    private func send(_ m: ToHost) {
        guard let task, let data = try? JSONEncoder().encode(m), let s = String(data: data, encoding: .utf8) else { return }
        task.send(.string(s)) { _ in }
    }

    private func run() async {
        var wait: UInt64 = 1
        while !Task.isCancelled {
            let task = session.webSocketTask(with: link.chat)
            self.task = task
            task.resume()
            if !name.isEmpty { send(.join(name: name)) }
            var heard = false
            while !Task.isCancelled {
                guard let m = try? await task.receive() else { break }
                if !heard { heard = true; wait = 1; state = .connected }
                let data: Data
                switch m {
                case let .string(s): data = Data(s.utf8)
                case let .data(d): data = d
                @unknown default: continue
                }
                take(FromHost.decode(data))
                if state == .full { task.cancel(with: .normalClosure, reason: nil); return }
            }
            if Task.isCancelled { return }
            if task.closeCode == .goingAway { state = .ended; return } // the host quit: the party's over
            state = .reconnecting
            try? await Task.sleep(nanoseconds: wait * 1_000_000_000)
            wait = min(wait * 2, 10)
        }
    }

    func take(_ m: FromHost) {
        switch m {
        case let .hello(history, online):
            lines = Array(history.suffix(Self.kept))
            self.online = online
        case let .line(l):
            lines.append(l)
            if lines.count > Self.kept { lines.removeFirst(lines.count - Self.kept) }
        case let .online(o):
            online = o
        case .full:
            state = .full
        case .other:
            break
        }
    }
}
