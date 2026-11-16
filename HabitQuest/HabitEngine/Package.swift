// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "MotorObiceiuri",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    products: [
        .library(name: "MotorObiceiuri", targets: ["MotorObiceiuri"])
    ],
    targets: [
        .target(name: "MotorObiceiuri"),
        .testTarget(name: "MotorObiceiuriTests", dependencies: ["MotorObiceiuri"])
    ]
)
