// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "LayerReview",
    products: [.library(name: "LayerReview", targets: ["LayerReview"])],
    targets: [
        .target(name: "LayerReview"),
        .testTarget(name: "LayerReviewTests", dependencies: ["LayerReview"])
    ]
)
