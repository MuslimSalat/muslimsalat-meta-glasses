// swift-tools-version: 6.0
import PackageDescription

// The Meta adapter: turns GlassesCore's lens cards into Meta Wearables Device Access Toolkit calls.
// Kept apart from GlassesCore so the rules stay free of the toolkit and testable on a Mac.
// Only the Beta (testers) build links this package; store builds leave it out (design decision 3).
let package = Package(
    name: "MuslimSalatGlassesDAT",
    platforms: [.iOS(.v17)],
    products: [.library(name: "GlassesDAT", targets: ["GlassesDAT"])],
    dependencies: [
        .package(path: "../MuslimSalatGlasses"),
        .package(url: "https://github.com/meta/meta-wearables-dat-ios", exact: "1.1.0"),
    ],
    targets: [
        .target(
            name: "GlassesDAT",
            dependencies: [
                .product(name: "GlassesCore", package: "MuslimSalatGlasses"),
                .product(name: "MWDATCore", package: "meta-wearables-dat-ios"),
                .product(name: "MWDATDisplay", package: "meta-wearables-dat-ios"),
            ]),
        .testTarget(
            name: "GlassesDATTests",
            dependencies: [
                "GlassesDAT",
                .product(name: "MWDATMockDevice", package: "meta-wearables-dat-ios"),
            ]),
    ]
)
