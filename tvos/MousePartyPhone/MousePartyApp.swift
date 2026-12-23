import PartyKit
import SwiftUI

/// Mouse Party on an iPhone (or an iPad): a friend's party in your hand. Paste the link they sent, and the
/// party plays, with its chat under it on a tall screen and beside it on a wide one: an iPhone Duo closed
/// or open, a phone upright or on its side.
@main
struct MousePartyApp: App {
    var body: some Scene {
        WindowGroup { Root() }
    }
}

struct Root: View {
    @AppStorage("link") private var savedLink = ""
    @AppStorage("name") private var savedName = ""
    @State private var party: PartyLink?

    var body: some View {
        if let party {
            PartyView(link: party, name: savedName) { self.party = nil }
        } else {
            JoinView(link: $savedLink, name: $savedName) { party = $0 }
        }
    }
}
