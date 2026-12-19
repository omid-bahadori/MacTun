import Foundation

enum ConfigImporter {
    static func profile(from raw: String) throws -> (SSHProfile, String?) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let json: Data
        if trimmed.lowercased().hasPrefix("npvt-ssh://") {
            let payload = String(trimmed.dropFirst("npvt-ssh://".count))
            guard let decoded = Data(base64Encoded: payload) else { throw ImportError.invalidBase64 }
            json = decoded
        } else { json = Data(trimmed.utf8) }
        guard let object = try JSONSerialization.jsonObject(with: json) as? [String: Any] else { throw ImportError.invalidJSON }
        guard let host = object["sshHost"] as? String, !host.isEmpty,
              let user = object["sshUsername"] as? String, !user.isEmpty else { throw ImportError.missingFields }
        var profile = SSHProfile()
        profile.host = host
        profile.username = user
        profile.port = object["sshPort"] as? Int ?? Int(object["sshPort"] as? String ?? "") ?? 22
        profile.name = object["remarks"] as? String ?? host
        return (profile, object["sshPassword"] as? String)
    }

    enum ImportError: LocalizedError {
        case invalidBase64, invalidJSON, missingFields
        var errorDescription: String? {
            switch self { case .invalidBase64: "The npvt-ssh payload is not valid Base64."
            case .invalidJSON: "The imported configuration is not valid JSON."
            case .missingFields: "sshHost and sshUsername are required." }
        }
    }
}
