// swift-tools-version: 5.10
import PackageDescription

// GlassesCore: the rules for the glasses (which sound, what to say, what each lens card shows), with no dependencies.
// The adapters to Meta's Wearables Device Access Toolkit will be separate targets, so store builds can leave them out.
let package = Package(
    name: "MuslimSalatGlasses",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "GlassesCore", targets: ["GlassesCore"])],
    targets: [
        .target(name: "GlassesCore"),
        .testTarget(name: "GlassesCoreTests", dependencies: ["GlassesCore"]),
    ]
)
