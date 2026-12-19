import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var controller: TunnelController
    @State private var showingImport = false
    @State private var showingSettings = false
    @State private var importText = ""

    var body: some View {
        VStack(spacing: 0) {
            header
            Form {
                Section("SSH server") {
                    TextField("Name", text: $controller.profile.name)
                    TextField("Host", text: $controller.profile.host)
                    HStack { TextField("Username", text: $controller.profile.username); TextField("Port", value: $controller.profile.port, format: .number).frame(width: 100) }
                    SecureField("Password", text: $controller.password)
                    HStack {
                        TextField("Private key (optional)", text: $controller.profile.identityFile)
                        Button("Choose…") { chooseKey() }
                    }
                }
                Section("Routing") {
                    Picker("Mode", selection: $controller.profile.mode) { ForEach(TunnelMode.allCases) { Text($0.rawValue).tag($0) } }
                    TextField("SOCKS port", value: $controller.profile.socksPort, format: .number)
                    if controller.profile.mode == .systemProxy {
                        TextField("Network service", text: $controller.profile.networkService)
                        Text("Disconnect restores the previous SOCKS setting.").font(.caption).foregroundStyle(.secondary)
                    }
                    if controller.profile.mode == .tun {
                        TextField("DNS", text: $controller.profile.dns)
                        Text("Routes are managed by the configured TUN helper.").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            .formStyle(.grouped)
            Divider()
            HStack {
                Text(controller.state.label).foregroundStyle(statusColor).lineLimit(1)
                Spacer()
                Button("Import") { showingImport = true }
                Button("Settings") { showingSettings = true }
                Button(controller.state == .connected || controller.state == .connecting ? "Disconnect" : "Connect") {
                    if controller.state == .connected || controller.state == .connecting { controller.disconnect() } else { controller.connect() }
                }
                .keyboardShortcut(.defaultAction)
                .buttonStyle(.borderedProminent)
            }
            .padding()
            VStack(alignment: .leading, spacing: 4) {
                Text("Activity").font(.caption).foregroundStyle(.secondary)
                ScrollView { LazyVStack(alignment: .leading, spacing: 2) { ForEach(Array(controller.logs.enumerated()), id: \.offset) { _, line in Text(line).font(.caption.monospaced()).textSelection(.enabled) } } }
                    .frame(height: 85).padding(8).background(Color.black.opacity(0.06), in: RoundedRectangle(cornerRadius: 7))
            }.padding([.horizontal, .bottom])
        }
        .sheet(isPresented: $showingImport) { importSheet }
        .sheet(isPresented: $showingSettings) { settingsSheet }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Image(systemName: "point.3.connected.trianglepath.dotted").font(.title2).foregroundStyle(.tint)
            VStack(alignment: .leading) { Text("MacTun").font(.headline); Text("Native SSH proxy & VPN bridge").font(.caption).foregroundStyle(.secondary) }
            Spacer()
            Circle().fill(statusColor).frame(width: 10, height: 10)
        }.padding()
    }

    private var statusColor: Color { switch controller.state { case .connected: .green; case .connecting: .orange; case .failed: .red; case .disconnected: .secondary } }

    private var importSheet: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Import SSH configuration").font(.headline)
            Text("Paste an npvt-ssh URI or its JSON configuration.").foregroundStyle(.secondary)
            TextEditor(text: $importText).font(.body.monospaced()).frame(minHeight: 190).overlay(RoundedRectangle(cornerRadius: 6).stroke(.quaternary))
            HStack { Spacer(); Button("Cancel") { showingImport = false }; Button("Import") { controller.importConfig(importText); showingImport = false }.buttonStyle(.borderedProminent) }
        }.padding().frame(width: 510)
    }

    private var settingsSheet: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("TUN helper").font(.headline)
            Text("Use a signed, trusted helper that provides a real virtual interface and accepts the arguments documented in README.").font(.caption).foregroundStyle(.secondary)
            HStack { TextField("Executable path", text: $controller.tunHelperPath); Button("Choose…") { chooseTunHelper() } }
            HStack { Spacer(); Button("Done") { controller.saveTunHelperPath(); showingSettings = false }.buttonStyle(.borderedProminent) }
        }.padding().frame(width: 560)
    }

    private func chooseKey() { let panel = NSOpenPanel(); panel.allowsMultipleSelection = false; panel.canChooseDirectories = false; if panel.runModal() == .OK { controller.profile.identityFile = panel.url?.path ?? "" } }
    private func chooseTunHelper() { let panel = NSOpenPanel(); panel.allowsMultipleSelection = false; panel.canChooseDirectories = false; if panel.runModal() == .OK { controller.tunHelperPath = panel.url?.path ?? "" } }
}
