import Foundation

/// OpenSSH intentionally reads passwords from a terminal. This short-lived helper
/// enables its standard SSH_ASKPASS mechanism for a GUI application.
enum AskPass {
    static func make() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("mactun-askpass-\(UUID().uuidString)")
        let script = "#!/bin/sh\nprintf '%s\\n' \"$MACTUN_SSH_PASSWORD\"\n"
        try script.write(to: url, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: url.path)
        return url
    }
}
