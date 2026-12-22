import Foundation

/// A party's link, as the host's Copy-link button hands it out: `http://192.168.1.20:8765/<key>/` on the
/// same Wi-Fi, or Cloudflare's `https://<words>.trycloudflare.com/<key>/`. Everything a viewer reaches is
/// under `/<key>/` (web.go): the stream as HLS, the chat socket, the status.
public struct PartyLink: Equatable, Sendable {
    /// `scheme://host[:port]/<key>`, no slash at the end
    public let base: URL
    public let key: String

    /// Reads a link as a person pastes it: with or without its scheme (http then), with or without the
    /// slash at its end, with spaces around it. Nil for anything that isn't a party's link.
    public init?(_ text: String) {
        var s = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.isEmpty { return nil }
        if !s.contains("://") { s = "http://" + s }
        guard var c = URLComponents(string: s),
              let scheme = c.scheme?.lowercased(), scheme == "http" || scheme == "https",
              let host = c.host, !host.isEmpty
        else { return nil }
        let parts = c.path.split(separator: "/", omittingEmptySubsequences: true)
        // the key is the first part of the path; a link to a page under it (…/<key>/status) is still its party
        guard let first = parts.first, Self.isKey(first) else { return nil }
        c.scheme = scheme
        c.path = "/" + first
        c.query = nil
        c.fragment = nil
        guard let base = c.url else { return nil }
        self.base = base
        self.key = String(first)
    }

    /// session keys are URL-safe base64 (host.go): letters, digits, - and _
    static func isKey(_ s: Substring) -> Bool {
        s.count >= 8 && s.count <= 64 && s.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") }
    }

    /// the stream: MediaMTX's HLS through the host's proxy (fMP4, H.264 and Opus)
    public var stream: URL { base.appending(path: "hls/index.m3u8") }

    /// the chat socket: ws, or wss for an https link
    public var chat: URL {
        var c = URLComponents(url: base.appending(path: "ws"), resolvingAgainstBaseURL: false)!
        c.scheme = c.scheme == "https" ? "wss" : "ws"
        return c.url!
    }

    /// the link as it's shown back to the person: `host:port`, nothing secret
    public var place: String {
        let c = URLComponents(url: base, resolvingAgainstBaseURL: false)
        return [c?.host, c?.port.map(String.init)].compactMap { $0 }.joined(separator: ":")
    }
}
