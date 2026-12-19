// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MacTun",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "MacTun", targets: ["SaffronTunnel"])],
    targets: [.executableTarget(name: "SaffronTunnel")]
)
