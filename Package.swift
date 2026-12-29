// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "WhiskersAndWings",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [
        .library(name: "WhiskersCore", targets: ["WhiskersCore"]),
        .executable(name: "WhiskersAndWings", targets: ["WhiskersAndWings"]),
    ],
    targets: [
        .target(
            name: "WhiskersAudioDSP",
            publicHeadersPath: "include"
        ),
        .target(
            name: "WhiskersCore",
            resources: [.copy("Resources/curated_campaign.json")]
        ),
        .executableTarget(
            name: "WhiskersAndWings",
            dependencies: ["WhiskersCore", "WhiskersAudioDSP"],
            linkerSettings: [.linkedFramework("AVFoundation")]
        ),
        .testTarget(
            name: "WhiskersCoreTests",
            dependencies: ["WhiskersCore", "WhiskersAudioDSP"]
        ),
    ],
    cLanguageStandard: .c11
)
