// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "bloom_native_ui",
    platforms: [.iOS("15.0")],
    products: [.library(name: "bloom-native-ui", targets: ["bloom_native_ui"])],
    dependencies: [.package(name: "FlutterFramework", path: "../FlutterFramework")],
    targets: [
        .target(
            name: "bloom_native_ui",
            dependencies: [.product(name: "FlutterFramework", package: "FlutterFramework")],
            resources: [.process("PrivacyInfo.xcprivacy")]
        )
    ]
)
