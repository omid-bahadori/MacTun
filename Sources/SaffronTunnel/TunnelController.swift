import AppKit
import Foundation

@MainActor
final class TunnelController: ObservableObject {
    @Published var profile = SSHProfile()
    @Published var password = ""
    @Published var state: ConnectionState = .disconnected
    @Published var logs: [String] = []
    @Published var tunHelperPath = "/usr/local/bin/tun2socks"

    private var ssh: Process?
    private var tunHelper: Process?
    private var proxySnapshot: SystemProxySnapshot?
    private var monitor: DispatchSourceProcess?
    private var askPassURL: URL?

    init() {
        password = KeychainStore.read(account: "password")
        tunHelperPath = UserDefaults.standard.string(forKey: "tunHelperPath") ?? tunHelperPath
    }

    func connect() {
        guard state != .connecting && state != .connected else { return }
        guard validate() else { return }
        state = .connecting
        log("Opening SSH SOCKS tunnel to \(profile.host):\(profile.port)")
        do {
            try KeychainStore.save(password, account: "password")
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/ssh")
            var args = ["-N", "-D", "127.0.0.1:\(profile.socksPort)", "-p", "\(profile.port)",
                        "-o", "ExitOnForwardFailure=yes", "-o", "ServerAliveInterval=20",
                        "-o", "ServerAliveCountMax=3", "-o", "StrictHostKeyChecking=accept-new"]
            if !profile.identityFile.isEmpty { args += ["-i", profile.identityFile] }
            args.append("\(profile.username)@\(profile.host)")
            process.arguments = args
            if !password.isEmpty {
                let askPass = try AskPass.make()
                askPassURL = askPass
                process.environment = ProcessInfo.processInfo.environment.merging([
                    "SSH_ASKPASS": askPass.path,
                    "SSH_ASKPASS_REQUIRE": "force",
                    "MACTUN_SSH_PASSWORD": password,
                    "DISPLAY": ":0"
                ]) { _, new in new }
            }
            let errors = Pipe()
            process.standardError = errors
            process.standardOutput = Pipe()
            try process.run()
            ssh = process
            observeSSH(process, errors: errors)
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(1))
                guard self.ssh?.isRunning == true else { return }
                do {
                    switch self.profile.mode {
                    case .proxy: break
                    case .systemProxy: try self.enableSystemProxy()
                    case .tun: try self.startTunHelper()
                    }
                    self.state = .connected
                    self.log("Connected — SOCKS5 is listening on 127.0.0.1:\(self.profile.socksPort)")
                } catch {
                    self.log("Setup failed: \(error.localizedDescription)")
                    self.disconnect()
                    self.state = .failed(error.localizedDescription)
                }
            }
        } catch { state = .failed(error.localizedDescription); log("SSH could not start: \(error.localizedDescription)") }
    }

    func disconnect() {
        monitor?.cancel(); monitor = nil
        if tunHelper?.isRunning == true { tunHelper?.terminate() }
        tunHelper = nil
        if let snapshot = proxySnapshot { snapshot.restore(); proxySnapshot = nil }
        if ssh?.isRunning == true { ssh?.terminate() }
        ssh = nil
        if let askPassURL { try? FileManager.default.removeItem(at: askPassURL); self.askPassURL = nil }
        if case .failed = state {} else { state = .disconnected }
        log("Disconnected")
    }

    func importConfig(_ raw: String) {
        do {
            let (imported, importedPassword) = try ConfigImporter.profile(from: raw)
            profile = imported
            if let importedPassword { password = importedPassword }
            log("Imported \(imported.name)")
        } catch { state = .failed(error.localizedDescription) }
    }

    func saveTunHelperPath() { UserDefaults.standard.set(tunHelperPath, forKey: "tunHelperPath") }

    private func validate() -> Bool {
        guard !profile.host.isEmpty, !profile.username.isEmpty, (1...65535).contains(profile.port), (1...65535).contains(profile.socksPort) else {
            state = .failed("Enter a host, username, and valid ports."); return false
        }
        guard !password.isEmpty || !profile.identityFile.isEmpty else {
            state = .failed("Provide a password or an SSH private-key file."); return false
        }
        return true
    }

    private func observeSSH(_ process: Process, errors: Pipe) {
        monitor = DispatchSource.makeProcessSource(identifier: process.processIdentifier, eventMask: .exit, queue: .main)
        monitor?.setEventHandler { [weak self] in
            let message = String(data: errors.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "SSH exited"
            Task { @MainActor in
                guard self?.ssh === process else { return }
                self?.ssh = nil
                if let askPassURL = self?.askPassURL { try? FileManager.default.removeItem(at: askPassURL); self?.askPassURL = nil }
                self?.state = .failed(message.isEmpty ? "SSH connection closed." : message)
                self?.log("SSH stopped: \(message)")
                if let snapshot = self?.proxySnapshot { snapshot.restore(); self?.proxySnapshot = nil }
            }
        }
        monitor?.resume()
    }

    private func enableSystemProxy() throws {
        let snapshot = try SystemProxySnapshot.capture(service: profile.networkService)
        try Shell.run("/usr/sbin/networksetup", ["-setsocksfirewallproxy", profile.networkService, "127.0.0.1", "\(profile.socksPort)"])
        try Shell.run("/usr/sbin/networksetup", ["-setsocksfirewallproxystate", profile.networkService, "on"])
        proxySnapshot = snapshot
        log("Enabled system SOCKS proxy on \(profile.networkService)")
    }

    private func startTunHelper() throws {
        guard FileManager.default.isExecutableFile(atPath: tunHelperPath) else {
            throw TunnelError.helperMissing(tunHelperPath)
        }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: tunHelperPath)
        process.arguments = ["--socks5", "127.0.0.1:\(profile.socksPort)", "--tun-name", "mactun0", "--dns", profile.dns]
        try process.run()
        tunHelper = process
        log("TUN helper started; it owns the virtual interface and routes.")
    }

    private func log(_ value: String) { logs.append("\(Date.now.formatted(date: .omitted, time: .standard)): \(value)") }
}

enum TunnelError: LocalizedError {
    case helperMissing(String)
    var errorDescription: String? { "TUN helper is not executable: \(path). Configure a compatible helper in Settings." }
    private var path: String { if case let .helperMissing(value) = self { value } else { "" } }
}

private enum Shell {
    static func run(_ executable: String, _ arguments: [String]) throws {
        let process = Process(); process.executableURL = URL(fileURLWithPath: executable); process.arguments = arguments
        let errors = Pipe(); process.standardError = errors
        try process.run(); process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            throw NSError(domain: "MacTun.Shell", code: Int(process.terminationStatus), userInfo: [NSLocalizedDescriptionKey: String(data: errors.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? "System proxy command failed."])
        }
    }
}

private struct SystemProxySnapshot {
    let service: String
    let enabled: Bool
    let host: String
    let port: String

    static func capture(service: String) throws -> Self {
        let process = Process(); process.executableURL = URL(fileURLWithPath: "/usr/sbin/networksetup")
        process.arguments = ["-getsocksfirewallproxy", service]
        let output = Pipe(); process.standardOutput = output; try process.run(); process.waitUntilExit()
        let text = String(data: output.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        let enabled = text.localizedCaseInsensitiveContains("Enabled: Yes")
        let host = text.split(separator: "\n").first(where: { $0.hasPrefix("Server:") })?.split(separator: ":", maxSplits: 1).last?.trimmingCharacters(in: .whitespaces) ?? ""
        let port = text.split(separator: "\n").first(where: { $0.hasPrefix("Port:") })?.split(separator: ":", maxSplits: 1).last?.trimmingCharacters(in: .whitespaces) ?? "0"
        return .init(service: service, enabled: enabled, host: host, port: port)
    }

    func restore() {
        if enabled, !host.isEmpty { try? Shell.run("/usr/sbin/networksetup", ["-setsocksfirewallproxy", service, host, port]); try? Shell.run("/usr/sbin/networksetup", ["-setsocksfirewallproxystate", service, "on"]) }
        else { try? Shell.run("/usr/sbin/networksetup", ["-setsocksfirewallproxystate", service, "off"]) }
    }
}
