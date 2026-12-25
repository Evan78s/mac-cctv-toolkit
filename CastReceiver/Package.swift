// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "CastReceiver",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "CastReceiver", targets: ["CastReceiver"])
    ],
    targets: [
        .executableTarget(
            name: "CastReceiver",
            path: "Sources/CastReceiver"
        )
    ]
)
