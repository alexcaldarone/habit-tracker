// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Propositi", platforms: [.macOS(.v14)],
    products: [.executable(name: "Propositi", targets: ["Propositi"])],
    targets: [
        .target(name: "PropositiCore", linkerSettings: [.linkedLibrary("sqlite3")]),
        .executableTarget(name: "Propositi", dependencies: ["PropositiCore"]),
        .testTarget(name: "PropositiTests", dependencies: ["PropositiCore"])
    ]
)
