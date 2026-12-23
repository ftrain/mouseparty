import PartyKit
import SwiftUI

/// The party: its picture, and its chat under it on a tall screen (an iPhone Duo closed, a phone upright)
/// or beside it on a wide one (a Duo open or half open, each on its own half; a phone on its side). The chat button by the picture hides the
/// chat for the picture alone; ✕ leaves.
struct PartyView: View {
    let link: PartyLink
    let name: String
    let leave: () -> Void

    @State private var stream: PartyStream
    @State private var chat: Chat
    @State private var chatShown = true
    @State private var typing = ""
    @FocusState private var sayFocused: Bool

    init(link: PartyLink, name: String, leave: @escaping () -> Void) {
        self.link = link
        self.name = name
        self.leave = leave
        _stream = State(initialValue: PartyStream(link: link))
        _chat = State(initialValue: Chat(link: link, name: name))
    }

    var body: some View {
        GeometryReader { geo in
            let wide = geo.size.width > geo.size.height * 1.15
            Group {
                if !chatShown || overShown {
                    picture
                } else if wide {
                    // a wide screen near square (a foldable's inner one) is split down its middle, where a
                    // book-style fold is, the picture on one half and the chat on the other, so the fold
                    // never runs through the picture held half open; a phone on its side, far wider, gives
                    // the picture all but a column
                    let inset = geo.safeAreaInsets
                    let full = geo.size.width + inset.leading + inset.trailing
                    let folds = full / (geo.size.height + inset.top + inset.bottom) < 1.7
                    HStack(spacing: 0) {
                        if folds {
                            picture.frame(width: full / 2 - inset.leading)
                            column
                        } else {
                            picture
                            column.frame(width: min(max(geo.size.width * 0.3, 300), 380))
                        }
                    }
                } else {
                    VStack(spacing: 0) {
                        picture.aspectRatio(16 / 9, contentMode: .fit)
                        column
                    }
                }
            }
            .animation(.easeInOut(duration: 0.25), value: chatShown)
        }
        .background(Color.black.ignoresSafeArea())
        .overlay { if overShown { over } }
        .persistentSystemOverlays(chatShown ? .automatic : .hidden)
        .onAppear {
            stream.start()
            chat.start()
        }
        .onDisappear {
            stream.stop()
            chat.stop()
        }
        .onChange(of: chat.state) { _, s in
            if s == .ended || s == .full { stream.stop() }
        }
    }

    private var overShown: Bool { chat.state == .ended || chat.state == .full }

    private var picture: some View {
        ZStack {
            // the picture alone goes under the status strip and the corners when it has the screen to
            // itself; its buttons stay where they can be reached
            Group {
                Color.black
                PlayerLayer(player: stream.player)
            }
            .ignoresSafeArea(edges: chatShown ? [] : .all)
            if stream.state != .playing && !overShown {
                Text(stream.state == .connecting ? "Joining the party at \(link.place)…" : "Waiting for the host…")
                    .font(.callout)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(.black.opacity(0.65), in: Capsule())
            }
        }
        .overlay(alignment: .topLeading) {
            corner("xmark", label: "Leave the party", action: leave)
        }
        .overlay(alignment: .topTrailing) {
            if !overShown {
                corner(chatShown ? "arrow.up.left.and.arrow.down.right" : "bubble.left.and.bubble.right",
                       label: chatShown ? "Hide the chat" : "Show the chat") { chatShown.toggle() }
            }
        }
    }

    private func corner(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.callout.weight(.semibold))
                .frame(width: 36, height: 36)
                .background(.black.opacity(0.5), in: Circle())
        }
        .foregroundStyle(.white)
        .accessibilityLabel(label)
        .padding(10)
    }

    private var over: some View {
        VStack(spacing: 18) {
            Text(chat.state == .full ? "This party is full" : "The party's over")
                .font(.title.bold())
            Text(chat.state == .full ? "As many friends as the host lets in are watching already." : "The host has stopped hosting.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button("Back", action: leave)
                .buttonStyle(.borderedProminent)
        }
        .padding(32)
        .background(Color(white: 0.12), in: RoundedRectangle(cornerRadius: 22))
        .padding(24)
    }

    private var column: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(chat.online.isEmpty ? "Chat" : chat.online.joined(separator: ", "))
                    .font(.footnote.bold())
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                Spacer()
                if chat.state == .reconnecting || chat.state == .connecting {
                    ProgressView().controlSize(.small)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            Divider()
            ScrollViewReader { scroll in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 8) {
                        ForEach(chat.lines) { line in
                            Group {
                                if line.type == .msg {
                                    (Text(line.name ?? "").bold() + Text("  ") + Text(line.text))
                                } else {
                                    Text(line.text).italic().foregroundStyle(.secondary)
                                }
                            }
                            .font(.subheadline)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .id(line.id)
                        }
                    }
                    .padding(16)
                }
                .scrollDismissesKeyboard(.interactively)
                .defaultScrollAnchor(.bottom)
                .onChange(of: chat.lines.last?.id) { _, last in
                    if let last { withAnimation { scroll.scrollTo(last, anchor: .bottom) } }
                }
            }
            if !name.isEmpty {
                HStack(spacing: 8) {
                    TextField("Say something", text: $typing)
                        .submitLabel(.send)
                        .focused($sayFocused)
                        .onSubmit(say)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(Color(white: 0.16), in: Capsule())
                    Button(action: say) {
                        Image(systemName: "arrow.up.circle.fill").font(.title2)
                    }
                    .accessibilityLabel("Send")
                    .disabled(typing.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(white: 0.07))
    }

    private func say() {
        chat.say(typing)
        typing = ""
        sayFocused = true
    }
}
