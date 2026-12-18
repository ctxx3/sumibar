// swift-tools-version:6.0
import PackageDescription

let package = Package(
  name: "inkbar",
  platforms: [.macOS(.v15)],
  targets: [
    .executableTarget(name: "inkbar"),
    .testTarget(name: "inkbarTests", dependencies: ["inkbar"]),
  ],
  // strict concurrency would only add ceremony
  swiftLanguageModes: [.v5]
)
