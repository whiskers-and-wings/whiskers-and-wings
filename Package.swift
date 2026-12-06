// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "BubblePop",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [
        .library(name: "BubbleCore", targets: ["BubbleCore"]),
        .executable(name: "BubblePop", targets: ["BubblePop"]),
    ],
    targets: [
        .target(
            name: "BubbleAudioDSP",
            publicHeadersPath: "include"
        ),
        .target(name: "BubbleCore"),
        .executableTarget(
            name: "BubblePop",
            dependencies: ["BubbleCore", "BubbleAudioDSP"],
            linkerSettings: [.linkedFramework("AVFoundation")]
        ),
        .testTarget(
            name: "BubbleCoreTests",
            dependencies: ["BubbleCore", "BubbleAudioDSP"]
        ),
    ],
    cLanguageStandard: .c11
)
