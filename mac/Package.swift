// swift-tools-version: 5.9
import PackageDescription

let package = Package(
  name: "TingMo",
  platforms: [
    .macOS(.v14),
  ],
  targets: [
    .executableTarget(
      name: "TingMo",
      path: "Sources/TingMo",
      resources: [
        .copy("../../Scripts/sherpa_tts.py"),
      ]
    ),
  ]
)
