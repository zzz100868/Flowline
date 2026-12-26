// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Flowline",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "Flowline", targets: ["Flowline"])
    ],
    targets: [
        .target(name: "FlowCore"),
        .executableTarget(name: "Flowline", dependencies: ["FlowCore"]),
        .executableTarget(name: "TimerLogicVerification", dependencies: ["FlowCore"])
    ]
)
