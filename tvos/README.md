# Mouse Party for Apple TV

A friend's party on the big screen, without AirPlay. A first cut.

Paste the link the host sent. An Apple TV's text field offers the iPhone's keyboard, and its Paste, so the
link comes from Messages on the phone. Add a name for the chat and join. The party plays full screen.
Nobody pauses or scrubs a party, since it plays on at the host's, so there are no transport controls. The
chat sits in a column at the right: Play/Pause hides or shows it, and a name lets you write in it. Menu
leaves. Both the link and the name are kept for next time.

## How it reaches the party

The same way a viewer's page does, through what the host serves under `/<key>/` (`web.go`):

- **The picture and sound** come from `hls/index.m3u8`: MediaMTX's low-latency HLS (fMP4, H.264 and Opus)
  through the host's proxy, which keeps its session in a cookie. AVPlayer plays it about 1.5 s from live.
  That's a little behind the viewers watching over WebRTC. Between movies the host hands the stream to a
  new ffmpeg, and MediaMTX starts its HLS over. A player that fails or waits for more than a few seconds
  is given the stream again (`Stream.swift`).
- **The chat** comes from `ws`, with the page's messages (`chat.go`, `web/viewer/types.ts`). It sends
  `join` with the name, and `say`. It reads `hello`, `msg`, `system`, `online` and `full`, and leaves the
  rest (apps, documents, subtitles) to the page. A close with 1001 (Going Away) means the host quit. Any
  other drop reconnects after 1 s, doubling to 10 s, as the page does.

Apple's player won't open MediaMTX's playlist as MediaMTX writes it, because its `CODECS` says `opus`
where RFC 6381 says `Opus`. The host's proxy puts that right (`opusCodec` in `web.go`), so this app needs
a host with that change.

## Layout

- `PartyKit/` is a Swift package with the link (`PartyLink`) and the chat (`Chat`, `FromHost`,
  `ToHost`). It has no UI, so it's tested on the Mac:

  ```bash
  cd tvos/PartyKit && swift test
  ```

  With `MOUSEPARTY_LINK=<a party's link>` it also joins that party's chat, says something and hears it
  back.
- `MouseParty.xcodeproj` and `MouseParty/` are the SwiftUI app over the package (tvOS 17 and later):
  `JoinView`, `PartyView`, and `Stream` for the player. The folder is a synced group, so a new Swift file
  there is in the app without touching the project.
- `make_icons.swift` makes `MouseParty/Assets.xcassets` from `packaging/appicon.png`: the layered App
  Icon, the Top Shelf images and the mouse on the first screen.

  ```bash
  swift tvos/make_icons.swift
  ```

Build for the simulator (it needs the tvOS simulator runtime, from `xcodebuild -downloadPlatform tvOS`):

```bash
xcodebuild -project tvos/MouseParty.xcodeproj -scheme MouseParty -sdk appletvsimulator -destination 'generic/platform=tvOS Simulator' -derivedDataPath tvos/build/dd CODE_SIGNING_ALLOWED=NO build
```

The bundle id is `io.github.ftrain.mouseparty.tv`. Plain http is allowed (`Info.plist`), because a
party on the same Wi-Fi, or through a router's port forward, is plain http to an address. Only
Cloudflare's link is https.

## Not yet

- Signing, TestFlight, the App Store.
- Subtitles. The page draws them from the host's cues; HLS could carry them as a WebVTT rendition.
- Documents and databases up, and the apps (games, Stickies, Call). The TV shows only the stream's own
  card for them.
- Finding a party on the same Wi-Fi without a link (Bonjour from the host).
