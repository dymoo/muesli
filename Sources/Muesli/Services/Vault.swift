import Foundation
import Security

enum Vault {
  static let service = "com.github.dymoo.muesli"

  static func query(_ account: String) -> [String: Any] {
    [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service,
      kSecAttrAccount as String: account,
    ]
  }

  static func read(_ account: String) -> String? {
    var lookup = query(account)
    lookup[kSecReturnData as String] = true
    var value: CFTypeRef?
    guard SecItemCopyMatching(lookup as CFDictionary, &value) == errSecSuccess,
      let data = value as? Data
    else { return nil }
    return String(data: data, encoding: .utf8)
  }

  static func save(_ account: String, _ token: String) throws {
    let lookup = query(account)
    let update = [kSecValueData as String: Data(token.utf8)]
    var status = SecItemUpdate(lookup as CFDictionary, update as CFDictionary)
    if status == errSecItemNotFound {
      status = SecItemAdd(lookup.merging(update) { _, new in new } as CFDictionary, nil)
    }
    if status != errSecSuccess {
      throw Problem("Keychain error \(status)")
    }
  }
}
