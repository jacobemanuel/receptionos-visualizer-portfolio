// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ToothReturn",
    platforms: [.macOS(.v13), .iOS(.v17), .visionOS(.v1)],
    products: [.library(name: "ToothReturn", targets: ["ToothReturn"])],
    targets: [
        .target(name: "ToothReturn"),
        .testTarget(name: "ToothReturnTests", dependencies: ["ToothReturn"])
    ]
)
