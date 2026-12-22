import AVFoundation
import PartyKit
import SwiftUI
import UIKit

/// The party: its picture filling the screen, its chat in a column at the right. Play/Pause hides or shows
/// the chat (nobody pauses a party: it plays on at the host's); Menu leaves.
struct PartyView: View {
    let link: PartyLink
    let name: String
    let leave: () -> Void

    @State private var stream: Stream
    @State private var chat: Chat
    @State private var chatShown = true
    @State private var typing = ""
    @FocusState private var sayFocused: Bool
    @FocusState private var anchorFocused: Bool

    init(link: PartyLink, name: String, leave: @escaping () -> Void) {
        self.link = link
        self.name = name
        self.leave = leave
        _stream = State(initialValue: Stream(link: link))
        _chat = State(initialValue: Chat(link: link, name: name))
    }

    var body: some View {
        ZStack(alignment: .trailing) {
            Color.black.ignoresSafeArea()
            PlayerLayer(player: stream.player).ignoresSafeArea()
            if overShown {
                over
            } else {
                if stream.state != .playing {
                    note(stream.state == .connecting ? "Joining the party at \(link.place)…" : "Waiting for the host…")
                }
                if chatShown { column.transition(.move(edge: .trailing).combined(with: .opacity)) }
                if needsAnchor {
                    // the remote's Play/Pause and Menu go to whatever has focus: with the chat hidden
                    // (or no name to say things as) nothing else could hold it, and they'd go nowhere
                    Color.clear.frame(width: 2, height: 2).focusable().focused($anchorFocused)
                }
            }
        }
        .animation(.easeInOut(duration: 0.25), value: chatShown)
        .onAppear {
            stream.start()
            chat.start()
            refocus()
        }
        .onChange(of: chatShown) { refocus() }
        .onDisappear {
            stream.stop()
            chat.stop()
        }
        .onPlayPauseCommand { chatShown.toggle() }
        .onExitCommand(perform: leave)
        .onChange(of: chat.state) { _, s in
            if s == .ended || s == .full { stream.stop() }
        }
    }

    private var overShown: Bool { chat.state == .ended || chat.state == .full }

    private var needsAnchor: Bool { !overShown && (!chatShown || name.isEmpty) }

    /// Focus on the chat's field while it shows, else on the anchor, once the view it goes to is there
    private func refocus() {
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(300))
            if needsAnchor { anchorFocused = true } else { sayFocused = true }
        }
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(.title3)
            .padding(.horizontal, 36)
            .padding(.vertical, 18)
            .background(.black.opacity(0.65), in: Capsule())
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var over: some View {
        VStack(spacing: 30) {
            Text(chat.state == .full ? "This party is full" : "The party's over")
                .font(.largeTitle.bold())
            Text(chat.state == .full ? "As many friends as the host lets in are watching already." : "The host has stopped hosting.")
                .foregroundStyle(.secondary)
            Button("Back", action: leave)
        }
        .padding(60)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 30))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var column: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(chat.online.isEmpty ? "Chat" : chat.online.joined(separator: ", "))
                    .font(.caption.bold())
                    .lineLimit(2)
                Spacer()
                if chat.state == .reconnecting || chat.state == .connecting {
                    ProgressView().scaleEffect(0.6)
                }
            }
            ScrollViewReader { scroll in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 10) {
                        ForEach(chat.lines) { line in
                            Group {
                                if line.type == .msg {
                                    (Text(line.name ?? "").bold() + Text("  ") + Text(line.text))
                                } else {
                                    Text(line.text).italic().foregroundStyle(.secondary)
                                }
                            }
                            .font(.callout)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .id(line.id)
                        }
                    }
                }
                .scrollIndicators(.hidden)
                .focusable(false)
                .onChange(of: chat.lines.last?.id) { _, last in
                    if let last { withAnimation { scroll.scrollTo(last, anchor: .bottom) } }
                }
                .onAppear { if let last = chat.lines.last?.id { scroll.scrollTo(last, anchor: .bottom) } }
            }
            if !name.isEmpty {
                TextField("Say something", text: $typing)
                    .focused($sayFocused)
                    .onSubmit {
                        chat.say(typing)
                        typing = ""
                    }
            }
            Text("Play/Pause hides the chat · Menu leaves")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .padding(30)
        .frame(width: 560)
        .frame(maxHeight: .infinity)
        .background(alignment: .trailing) {
            // a shade darkening toward the edge, so the picture under the chat fades rather than
            // stopping at a box
            LinearGradient(stops: [.init(color: .black.opacity(0), location: 0),
                                   .init(color: .black.opacity(0.7), location: 0.35),
                                   .init(color: .black.opacity(0.85), location: 1)],
                           startPoint: .leading, endPoint: .trailing)
                .frame(width: 760)
                .ignoresSafeArea()
        }
    }
}

/// AVPlayerLayer in a view: the picture alone, with no transport controls (nothing to seek in a party)
struct PlayerLayer: UIViewRepresentable {
    let player: AVPlayer

    final class View: UIView {
        override static var layerClass: AnyClass { AVPlayerLayer.self }
        var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    }

    func makeUIView(context: Context) -> View {
        let v = View()
        v.playerLayer.player = player
        v.playerLayer.videoGravity = .resizeAspect
        v.backgroundColor = .black
        return v
    }

    func updateUIView(_ v: View, context: Context) {
        v.playerLayer.player = player
    }
}
