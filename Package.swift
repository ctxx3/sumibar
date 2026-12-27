// swift-tools-version:6.0
import PackageDescription

let package = Package(
  name: "sumibar",
  platforms: [.macOS(.v15)],
  products: [
    .executable(name: "sumibar", targets: ["sumibar"]),
    .library(name: "SumibarMedia", type: .dynamic, targets: ["SumibarMedia"]),
  ],
  targets: [
    .executableTarget(name: "sumibar"),
    .target(name: "SumibarMedia"),
  ],
  // strict concurrency would only add ceremony
  swiftLanguageModes: [.v5]
)
