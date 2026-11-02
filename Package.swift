// swift-tools-version: 5.9
import PackageDescription

// Foundation-only core (scenarios, wake judging, collection, alarm times) so it can be tested with `swift test`.
let package = Package(
    name: "MezameCore",
    platforms: [.iOS(.v17), .macOS(.v13)],
    products: [.library(name: "MezameCore", targets: ["MezameCore"])],
    targets: [
        .target(name: "MezameCore", path: "Mezame/Core"),
        .testTarget(name: "MezameCoreTests", dependencies: ["MezameCore"], path: "Tests/MezameCoreTests",
                    resources: [.copy("scenarios.json")])
    ]
)
