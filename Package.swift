// swift-tools-version:5.5
import PackageDescription

let package = Package(
    name: "ActuallyTracking",
    platforms: [
        .iOS(.v13),
        .macOS(.v10_15),
        .tvOS(.v13),
        .watchOS(.v6),
    ],
    products: [
        .library(name: "ActuallyTracking", targets: ["ActuallyTracking"]),
    ],
    targets: [
        .target(name: "ActuallyTracking"),
        .testTarget(name: "ActuallyTrackingTests", dependencies: ["ActuallyTracking"]),
    ]
)
