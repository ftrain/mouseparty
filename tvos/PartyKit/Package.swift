// swift-tools-version: 6.0
// PartyKit: what the Apple TV app knows of a party, apart from drawing it: its link, and its chat socket.
// A package so it's tested on the Mac with `swift test`; the app (../MouseParty.xcodeproj) uses it.
import PackageDescription

let package = Package(
    name: "PartyKit",
    platforms: [.tvOS(.v17), .macOS(.v14)],
    products: [.library(name: "PartyKit", targets: ["PartyKit"])],
    targets: [
        .target(name: "PartyKit"),
        .testTarget(name: "PartyKitTests", dependencies: ["PartyKit"]),
    ]
)
