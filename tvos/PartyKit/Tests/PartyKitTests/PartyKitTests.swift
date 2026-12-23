import Foundation
import Testing
@testable import PartyKit

@Test func linksAsPeoplePasteThem() throws {
    let lan = try #require(PartyLink("  http://192.168.1.20:8765/s1Qh5RtBwMq5-uKPkq5dCA/ \n"))
    #expect(lan.base.absoluteString == "http://192.168.1.20:8765/s1Qh5RtBwMq5-uKPkq5dCA")
    #expect(lan.stream.absoluteString == "http://192.168.1.20:8765/s1Qh5RtBwMq5-uKPkq5dCA/hls/index.m3u8")
    #expect(lan.chat.absoluteString == "ws://192.168.1.20:8765/s1Qh5RtBwMq5-uKPkq5dCA/ws")
    #expect(lan.place == "192.168.1.20:8765")

    let cf = try #require(PartyLink("https://three-odd-words.trycloudflare.com/s1Qh5RtBwMq5-uKPkq5dCA/"))
    #expect(cf.chat.absoluteString == "wss://three-odd-words.trycloudflare.com/s1Qh5RtBwMq5-uKPkq5dCA/ws")

    #expect(PartyLink("192.168.1.20:8765/s1Qh5RtBwMq5-uKPkq5dCA")?.base == lan.base) // no scheme, no slash
    #expect(PartyLink("http://192.168.1.20:8765/s1Qh5RtBwMq5-uKPkq5dCA/status?x=1#y")?.base == lan.base)
    for nope in ["", "hello", "http://192.168.1.20:8765/", "ftp://h/s1Qh5RtBwMq5-uKPkq5dCA/", "http://h/bad key!/", "http:///s1Qh5RtBwMq5"] {
        #expect(PartyLink(nope) == nil, "\(nope)")
    }
}

@Test func whatTheHostSays() {
    let hello = #"{"type":"hello","you":3,"history":[{"type":"system","text":"Sam joined","at":1.5},{"type":"msg","name":"Sam","text":"hi","at":2}],"online":["Sam"],"apps":[],"kinds":[],"appsMax":8,"subs":{"type":"subs","token":"","tracks":[]},"clock":null}"#
    #expect(FromHost.decode(Data(hello.utf8)) == .hello(history: [
        ChatLine(type: .system, name: nil, text: "Sam joined", at: 1.5),
        ChatLine(type: .msg, name: "Sam", text: "hi", at: 2),
    ], online: ["Sam"]))
    #expect(FromHost.decode(Data(#"{"type":"msg","name":"Ann","text":"popcorn","at":9,"doc":"t","page":2}"#.utf8))
        == .line(ChatLine(type: .msg, name: "Ann", text: "popcorn", at: 9)))
    #expect(FromHost.decode(Data(#"{"type":"online","online":["Ann","Sam"]}"#.utf8)) == .online(["Ann", "Sam"]))
    #expect(FromHost.decode(Data(#"{"type":"full"}"#.utf8)) == .full)
    #expect(FromHost.decode(Data(#"{"type":"app","id":1,"kind":"view"}"#.utf8)) == .other)
    #expect(FromHost.decode(Data("not json".utf8)) == .other)
}

@Test func whatThisSays() throws {
    let j = JSONEncoder()
    j.outputFormatting = .sortedKeys
    #expect(String(decoding: try j.encode(ToHost.join(name: "TV")), as: UTF8.self) == #"{"name":"TV","type":"join"}"#)
    #expect(String(decoding: try j.encode(ToHost.say(text: "hi")), as: UTF8.self) == #"{"text":"hi","type":"say"}"#)
    #expect(partyName("  Living room \n") == "Living room")
    #expect(partyName(String(repeating: "x", count: 60)).count == 40)
}

@MainActor @Test func chatKeepsTheLastLines() {
    let c = Chat(link: PartyLink("http://h:1/abcdefgh")!, name: "TV")
    c.take(.hello(history: [ChatLine(type: .msg, name: "A", text: "1", at: 1)], online: ["A"]))
    for i in 0..<(Chat.kept + 5) { c.take(.line(ChatLine(type: .msg, name: "A", text: "\(i)", at: Double(i)))) }
    #expect(c.lines.count == Chat.kept)
    #expect(c.lines.last?.text == "\(Chat.kept + 4)")
    #expect(c.online == ["A"])
    c.take(.full)
    #expect(c.state == .full)
}

/// With MOUSEPARTY_LINK set to a party that's on (a host's link), the chat for real: it joins, hears
/// itself join, says something and hears it back
@MainActor @Test(.enabled(if: ProcessInfo.processInfo.environment["MOUSEPARTY_LINK"] != nil))
func aRealParty() async throws {
    let link = try #require(PartyLink(ProcessInfo.processInfo.environment["MOUSEPARTY_LINK"]!))
    let c = Chat(link: link, name: "PartyKit test")
    c.start()
    defer { c.stop() }
    func until(_ ok: () -> Bool) async -> Bool {
        for _ in 0..<100 { if ok() { return true }; try? await Task.sleep(nanoseconds: 100_000_000) }
        return false
    }
    #expect(await until { c.state == .connected && c.online.contains("PartyKit test") })
    c.say("hello from PartyKit")
    #expect(await until { c.lines.contains { $0.name == "PartyKit test" && $0.text == "hello from PartyKit" } })
}
