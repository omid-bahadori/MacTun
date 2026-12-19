import Foundation

enum TunnelMode: String, CaseIterable, Identifiable, Codable {
    case proxy = "Proxy"
    case systemProxy = "System proxy"
    case tun = "TUN"
    var id: String { rawValue }
}

struct SSHProfile: Codable, Equatable {
    var name = "My server"
    var host = ""
    var port = 22
    var username = ""
    var identityFile = ""
    var socksPort = 10805
    var mode: TunnelMode = .proxy
    var networkService = "Wi-Fi"
    var dns = "1.1.1.1"
}

enum ConnectionState: Equatable {
    case disconnected, connecting, connected, failed(String)

    var label: String {
        switch self {
        case .disconnected: "Disconnected"
        case .connecting: "Connecting…"
        case .connected: "Connected"
        case .failed(let message): message
        }
    }
}
