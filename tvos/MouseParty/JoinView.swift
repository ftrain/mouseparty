import PartyKit
import SwiftUI

/// The first screen: the party's link and a name for the chat, both kept for next time
struct JoinView: View {
    @Binding var link: String
    @Binding var name: String
    let join: (PartyLink) -> Void
    @State private var wrong = false
    @FocusState private var focus: Field?
    enum Field { case link, name, join }

    var body: some View {
        VStack(spacing: 40) {
            Image("Mouse")
                .resizable()
                .frame(width: 220, height: 220)
                .accessibilityHidden(true)
            Text("Mouse Party")
                .font(.largeTitle.bold())
            Text("Paste the link your host sent. Your iPhone can type it in for you.")
                .font(.headline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            VStack(spacing: 24) {
                TextField("Party link", text: $link)
                    .textContentType(.URL)
                    .keyboardType(.URL)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .focused($focus, equals: .link)
                    .onSubmit { move(to: name.isEmpty ? .name : .join) }
                TextField("Your name, for the chat", text: $name)
                    .textContentType(.name)
                    .autocorrectionDisabled()
                    .focused($focus, equals: .name)
                    .onSubmit { move(to: .join) }
            }
            .frame(maxWidth: 1100)
            if wrong {
                Text("That doesn't look like a party's link. It ends with a long code, like …:8765/s1Qh5RtB…/")
                    .foregroundStyle(.orange)
            }
            Button("Join the Party") {
                if let party = PartyLink(link) {
                    wrong = false
                    link = party.base.absoluteString + "/"
                    join(party)
                } else {
                    wrong = true
                }
            }
            .focused($focus, equals: .join)
            .disabled(link.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        .padding(80)
        .onAppear { focus = link.isEmpty ? .link : .join }
    }

    /// Focus moved on from a field once its keyboard has gone: set at once, tvOS puts it back on the
    /// field the keyboard came from as the keyboard closes
    private func move(to field: Field) {
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(350))
            focus = field
        }
    }
}
