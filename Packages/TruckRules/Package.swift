// swift-tools-version:5.9
import PackageDescription

// TruckRules is the safety core of TruckNav. It has no iOS dependencies so it
// builds and tests on free Linux CI runners as well as on the iPhone.
let package = Package(
    name: "TruckRules",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "TruckRules", targets: ["TruckRules"]),
    ],
    targets: [
        .target(name: "TruckRules"),
        .testTarget(name: "TruckRulesTests", dependencies: ["TruckRules"]),
    ]
)
