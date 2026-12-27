// swift-tools-version:6.0
import PackageDescription

let package = Package(
  name: "inkbar",
  platforms: [.macOS(.v15)],
  products: [
    .executable(name: "inkbar", targets: ["inkbar"]),
    .library(name: "InkbarMedia", type: .dynamic, targets: ["InkbarMedia"]),
  ],
  targets: [
    .executableTarget(name: "inkbar"),
    .target(name: "InkbarMedia"),
    .testTarget(name: "inkbarTests", dependencies: ["inkbar"]),
  ],
  // strict concurrency would only add ceremony
  swiftLanguageModes: [.v5]
)
