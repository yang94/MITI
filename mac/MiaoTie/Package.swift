// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "MiaoTie",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "MiaoTie",
            path: "Sources/MiaoTie",
            resources: [
                .process("Resources")
            ]
        )
    ]
)
