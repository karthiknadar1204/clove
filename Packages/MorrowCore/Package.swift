// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MorrowCore",
    platforms: [.macOS(.v14)],
    products: [.library(name: "MorrowCore", targets: ["MorrowCore"])],
    targets: [
        .systemLibrary(name: "CSQLite"),
        .target(name: "MorrowCore", dependencies: ["CSQLite"]),
        .testTarget(name: "MorrowCoreTests", dependencies: ["MorrowCore"])
    ],
    swiftLanguageModes: [.v6]
)
