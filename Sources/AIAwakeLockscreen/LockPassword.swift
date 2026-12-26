import CommonCrypto
import Foundation
import Security

/// The app never asks for the user's macOS login password. Only a salted verifier is persisted.
struct LockPassword: Codable, Sendable {
    enum Failure: LocalizedError {
        case invalid, storage(OSStatus)
        var errorDescription: String? {
            switch self {
            case .invalid: return tr("pass.invalid")
            case let .storage(status): return tr("pass.storage", String(status))
            }
        }
    }

    private let salt: [UInt8]
    private let digest: [UInt8]
    private static let iterations: UInt32 = 600_000

    init(_ password: String) throws {
        var salt = [UInt8](repeating: 0, count: 16)
        guard SecRandomCopyBytes(kSecRandomDefault, salt.count, &salt) == errSecSuccess else {
            throw Failure.invalid
        }
        self.salt = salt
        digest = try Self.derive(password, salt: salt)
    }

    private static func derive(_ password: String, salt: [UInt8]) throws -> [UInt8] {
        guard salt.count == 16, !password.isEmpty, password.utf8.count <= 1024 else { throw Failure.invalid }
        var buffer = [UInt8](repeating: 0, count: 32)
        let normalized = password.precomposedStringWithCanonicalMapping
        guard normalized.utf8.count <= 1024 else { throw Failure.invalid }
        let status = normalized.withCString { bytes in
            CCKeyDerivationPBKDF(CCPBKDFAlgorithm(kCCPBKDF2), bytes, normalized.utf8.count,
                                  salt, salt.count, CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256),
                                  iterations, &buffer, 32)
        }
        guard status == kCCSuccess else { throw Failure.invalid }
        return buffer
    }

    func matches(_ password: String) -> Bool {
        guard digest.count == 32, let candidate = try? Self.derive(password, salt: salt) else { return false }
        return timingsafe_bcmp(candidate, digest, 32) == 0
    }

    var isValid: Bool { salt.count == 16 && digest.count == 32 }
}

protocol LockPasswordStoring: Sendable {
    func load() throws -> LockPassword?
    func save(_ password: LockPassword, replacing: Bool) throws
}

struct LockKeychain: LockPasswordStoring {
    let service: String
    // Keep the service name stable so pre-1.5 passwords remain usable.
    init(service: String = "com.local.KeepAwake.application-lock") { self.service = service }

    private var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: "lock-verifier-v1"]
    }

    func load() throws -> LockPassword? {
        var request = query
        request[kSecReturnData as String] = true
        request[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(request as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess else { throw LockPassword.Failure.storage(status) }
        guard let data = result as? Data,
              let password = try? JSONDecoder().decode(LockPassword.self, from: data),
              password.isValid else { throw LockPassword.Failure.invalid }
        return password
    }

    func save(_ password: LockPassword, replacing: Bool) throws {
        let data = try JSONEncoder().encode(password)
        let status: OSStatus
        if replacing {
            status = SecItemUpdate(query as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        } else {
            var item = query
            item[kSecAttrLabel as String] = "AI-Awake Lockscreen · " + tr("lock.name")
            item[kSecValueData as String] = data
            status = SecItemAdd(item as CFDictionary, nil)
        }
        guard status == errSecSuccess else { throw LockPassword.Failure.storage(status) }
    }
}
