# Mouse Party for Apple TV and iPhone

A friend's party on the big screen, without AirPlay, or in your hand. A first cut of each.

## Apple TV

Paste the link the host sent. An Apple TV's text field offers the iPhone's keyboard, and its Paste, so the
link comes from Messages on the phone. Add a name for the chat and join. The party plays full screen.
Nobody pauses or scrubs a party, since it plays on at the host's, so there are no transport controls. The
chat sits in a column at the right: Play/Pause hides or shows it, and a name lets you write in it. Menu
leaves. Both the link and the name are kept for next time.

## iPhone (and iPad)

Paste the link (the paste button beside the field) and a name, and join. The layout follows the screen's
shape, so it suits an iPhone Duo in each pose:

- **Tall** (a Duo closed, a phone upright): the picture across the top, the chat under it.
- **Wide and near square** (a Duo open or half open, an iPad): the screen split down its middle, where a
  book-style fold is, with the picture on one half and the chat on the other. Held half open, the fold
  never runs through the picture. This goes by the screen's shape, not the hinge: Apple's guidance on
  reading the Duo's hinge (Xcode's app-resizability skill) wasn't used, and the fold is taken to be in
  the middle.
- **Much wider** (a phone on its side): the picture gets all but a column for the chat.

The button at the picture's top right gives it the whole screen (the chat button brings the chat back),
and ✕ leaves. Sound plays with the ringer switch off.

## How it reaches the party

The same way a viewer's page does, through what the host serves under `/<key>/` (`web.go`):

- **The picture and sound** come from `hls/index.m3u8`: MediaMTX's low-latency HLS (fMP4, H.264 and Opus)
  through the host's proxy, which keeps its session in a cookie. AVPlayer plays it about 1.5 s from live.
  That's a little behind the viewers watching over WebRTC. Between movies the host hands the stream to a
  new ffmpeg, and MediaMTX starts its HLS over. A player that fails or waits for more than a few seconds
  is given the stream again (`PartyStream.swift`).
- **The chat** comes from `ws`, with the page's messages (`chat.go`, `web/viewer/types.ts`). It sends
  `join` with the name, and `say`. It reads `hello`, `msg`, `system`, `online` and `full`, and leaves the
  rest (apps, documents, subtitles) to the page. A close with 1001 (Going Away) means the host quit. Any
  other drop reconnects after 1 s, doubling to 10 s, as the page does.

Apple's player won't open MediaMTX's playlist as MediaMTX writes it, because its `CODECS` says `opus`
where RFC 6381 says `Opus`. The host's proxy puts that right (`opusCodec` in `web.go`), so this app needs
a host with that change.

## Layout

- `PartyKit/` is a Swift package with the link (`PartyLink`), the chat (`Chat`, `FromHost`, `ToHost`)
  and the player (`PartyStream`, and `PlayerLayer` to show it), shared by both apps. Its link and chat
  are tested on the Mac:

  ```bash
  cd tvos/PartyKit && swift test
  ```

  With `MOUSEPARTY_LINK=<a party's link>` it also joins that party's chat, says something and hears it
  back.
- `MouseParty.xcodeproj` holds both apps over the package: `MouseParty/` the Apple TV one (scheme
  `MouseParty`, tvOS 17 and later), `MousePartyPhone/` the iPhone and iPad one (scheme `MousePartyPhone`,
  iOS 17 and later), each with its own `JoinView` and `PartyView`. Each folder is a synced group, so a new
  Swift file there is in its app without touching the project.
- `make_icons.swift` makes both apps' `Assets.xcassets` from `packaging/appicon.png`: the TV's layered App
  Icon and Top Shelf images, the iPhone's App Icon, and the mouse on each first screen.

  ```bash
  swift tvos/make_icons.swift
  ```

Build for the simulators (running them needs the tvOS and iOS simulator runtimes, from
`xcodebuild -downloadPlatform tvOS` and `xcodebuild -downloadPlatform iOS`; an iPhone Duo needs iOS 27):

```bash
xcodebuild -project tvos/MouseParty.xcodeproj -scheme MouseParty -sdk appletvsimulator -destination 'generic/platform=tvOS Simulator' -derivedDataPath tvos/build/dd CODE_SIGNING_ALLOWED=NO build
```

```bash
xcodebuild -project tvos/MouseParty.xcodeproj -scheme MousePartyPhone -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' -derivedDataPath tvos/build/dd CODE_SIGNING_ALLOWED=NO build
```

The bundle ids are `io.github.ftrain.mouseparty.tv` and `io.github.ftrain.mouseparty.phone`. Plain http is allowed (`Info.plist`), because a
party on the same Wi-Fi, or through a router's port forward, is plain http to an address. Only
Cloudflare's link is https.

## Not yet

- Signing, TestFlight, the App Store.
- Subtitles. The page draws them from the host's cues; HLS could carry them as a WebVTT rendition.
- Documents and databases up, and the apps (games, Stickies, Call). Both show only the stream's own card
  for them.
- On the iPhone: picture in picture, and AirPlay from the phone.
- Finding a party on the same Wi-Fi without a link (Bonjour from the host).
