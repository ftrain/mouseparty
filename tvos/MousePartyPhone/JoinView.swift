import PartyKit
import SwiftUI

/// The first screen: the party's link (pasted, mostly) and a name for the chat, both kept for next time
struct JoinView: View {
    @Binding var link: String
    @Binding var name: String
    let join: (PartyLink) -> Void
    @State private var wrong = false
    @FocusState private var focus: Field?
    enum Field { case link, name }

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                Image("Mouse")
                    .resizable()
                    .frame(width: 120, height: 120)
                    .accessibilityHidden(true)
                Text("Mouse Party")
                    .font(.largeTitle.bold())
                Text("Paste the link your host sent you.")
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                HStack(spacing: 10) {
                    TextField("Party link", text: $link)
                        .textContentType(.URL)
                        .keyboardType(.URL)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .submitLabel(.next)
                        .focused($focus, equals: .link)
                        .onSubmit { focus = .name }
                        .field()
                    PasteButton(payloadType: String.self) { pasted in
                        let text = pasted.first ?? ""
                        Task { @MainActor in link = text.trimmingCharacters(in: .whitespacesAndNewlines) }
                    }
                    .labelStyle(.iconOnly)
                    .buttonBorderShape(.capsule)
                }
                TextField("Your name, for the chat", text: $name)
                    .textContentType(.nickname)
                    .autocorrectionDisabled()
                    .submitLabel(.join)
                    .focused($focus, equals: .name)
                    .onSubmit(go)
                    .field()
                if wrong {
                    Text("That doesn't look like a party's link. It ends with a long code, like …:8765/s1Qh5RtB…/")
                        .font(.callout)
                        .foregroundStyle(.orange)
                        .multilineTextAlignment(.center)
                }
                Button("Join the Party", action: go)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(link.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding(28)
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Color(white: 0.07).ignoresSafeArea())
    }

    private func go() {
        if let party = PartyLink(link) {
            wrong = false
            link = party.base.absoluteString + "/"
            focus = nil
            join(party)
        } else {
            wrong = true
        }
    }
}

extension View {
    /// a text field as the join screen draws them: a rounded dark well
    func field() -> some View {
        padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(Color(white: 0.16), in: RoundedRectangle(cornerRadius: 12))
    }
}
