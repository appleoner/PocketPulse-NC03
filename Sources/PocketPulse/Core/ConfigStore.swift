import Foundation
import Security

public enum ConfigStore {
    private static let service = "com.pocketpulse.nc03"
    private static let account = "admin_password"

    private static var secretFileURL: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = appSupport.appendingPathComponent("PocketPulse", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent(".nc03_auth_token")
    }

    public static func savePassword(_ password: String) {
        guard let data = password.data(using: .utf8) else { return }
        let encoded = data.base64EncodedData()
        try? encoded.write(to: secretFileURL, options: .atomic)
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: secretFileURL.path)
    }

    public static func loadPassword() -> String? {
        if let encoded = try? Data(contentsOf: secretFileURL),
           let decoded = Data(base64Encoded: encoded),
           let str = String(data: decoded, encoding: .utf8),
           !str.isEmpty {
            return str
        }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
            kSecUseAuthenticationUI as String: kSecUseAuthenticationUISkip
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecSuccess,
           let data = result as? Data,
           let str = String(data: data, encoding: .utf8),
           !str.isEmpty {
            savePassword(str)
            return str
        }
        return nil
    }
}
