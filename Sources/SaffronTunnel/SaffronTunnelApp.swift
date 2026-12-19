import SwiftUI
import AppKit

@main
struct MacTunApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(appDelegate.controller)
                .frame(minWidth: 560, minHeight: 570)
        }
        .windowResizability(.contentSize)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let controller = TunnelController()

    func applicationWillTerminate(_ notification: Notification) {
        controller.disconnect()
    }
}
