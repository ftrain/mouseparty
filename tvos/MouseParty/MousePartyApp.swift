import PartyKit
import SwiftUI

/// Mouse Party on an Apple TV: a friend's party on the big screen. Paste the link they sent (a text field
/// on an Apple TV offers the iPhone's keyboard, and its Paste), and the party plays, with its chat beside it.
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
