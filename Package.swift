// swift-tools-version: 6.0
import PackageDescription
let package = Package(
    name: "StrideCore",
    platforms: [.macOS(.v13), .iOS("26.0")],
    products: [.library(name: "StrideCore", targets: ["StrideCore"])],
    targets: [
        .systemLibrary(name: "CZlib", path: "Support/CZlib"),
        .target(name: "StrideCore", dependencies: ["CZlib"], path: "Stride/Core"),
        .testTarget(name: "StrideCoreTests", dependencies: ["StrideCore"], path: "Tests", resources: [.copy("Fixtures")])
    ],
    swiftLanguageModes: [.v5]
)
