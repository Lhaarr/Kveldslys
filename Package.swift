// swift-tools-version: 6.0
import PackageDescription

let package = Package(name: "Kveldslys", platforms: [.macOS(.v14)], targets: [
    .target(name: "Filter"),
    .executableTarget(name: "Kveldslys", dependencies: ["Filter"]),
    .testTarget(name: "FilterTests", dependencies: ["Filter"])
])
