//
//  CoreAPI.swift
//  NextMetalApp
//

import Foundation
import Security

// MARK: – Debug -------------------------------------------------------------
#if DEBUG
@inline(__always) private func dbg(_ items: Any...) {
    print("[CoreAPI]", items.map { "\($0)" }.joined(separator: " "))
}
#else
@inline(__always) private func dbg(_: Any...) {}
#endif

// MARK: – DTOs --------------------------------------------------------------
private struct LoginReply: Decodable {
    let token: String
    let user : AppUser
}

// MARK: – Keychain ----------------------------------------------------------
private enum KeychainStore {
    private static let service        = "org.nextmetal.app"
    private static let jwtAccount     = "jwt"
    private static let apiKeyAccount  = "apiKey"

    // generic helpers --------------------------------------------------
    private static func read(_ account: String) -> String? {
        var item: CFTypeRef?
        let q: [String:Any] = [
            kSecClass       as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData  as String: true,
            kSecMatchLimit  as String: kSecMatchLimitOne
        ]
        guard SecItemCopyMatching(q as CFDictionary, &item) == errSecSuccess,
              let d = item as? Data
        else { return nil }
        return String(decoding: d, as: UTF8.self)
    }

    private static func save(_ value: String, account: String) {
        let base: [String:Any] = [
            kSecClass       as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(base as CFDictionary)
        var add = base
        add[kSecValueData     as String] = Data(value.utf8)
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(add as CFDictionary, nil)
    }

    private static func clear(_ account: String) {
        let q: [String:Any] = [
            kSecClass       as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(q as CFDictionary)
    }

    // public wrappers --------------------------------------------------
    static var jwt    : String? { read(jwtAccount) }
    static var apiKey : String? { read(apiKeyAccount) }

    static func saveJWT(_ jwt: String)        { save(jwt,   account: jwtAccount) }
    static func saveAPIKey(_ key: String)     { save(key,   account: apiKeyAccount) }

    static func clearJWT()    { clear(jwtAccount) }
    static func clearAPIKey() { clear(apiKeyAccount) }
    static func clearAll()    { clearJWT(); clearAPIKey() }
}

// MARK: – Public facing API -------------------------------------------------
enum CoreAPI {

    private static let api = APIClient.shared

    static var jwt   : String? { KeychainStore.jwt }
    static var apiKey: String? { KeychainStore.apiKey }

    // ------------- Auth -------------
    @discardableResult
    static func login(email: String, password: String) async throws -> AppUser {
        struct Body: Encodable { let email, password: String }
        let reply: LoginReply = try await api.post("/api/auth/login",
                                                   body: Body(email: email,
                                                              password: password))
        KeychainStore.saveJWT(reply.token)
        return reply.user
    }

    static func logout() { KeychainStore.clearAll() }

    // ------------- Profile ----------
    static func profile() async throws -> UserProfile {
        try await api.get("/api/auth/profile")
    }

    // ------------- API Key ----------
    @discardableResult
    static func ensureAPIKey() async throws -> String {
        if let key = KeychainStore.apiKey { return key }

        struct Key: Decodable { let apiKey: String }

        // try existing keys first
        if let list: [Key] = try? await api.get("/api/user/api-keys"),
           let first = list.first?.apiKey {
            KeychainStore.saveAPIKey(first)
            return first
        }

        // create a new key if none present
        struct Empty: Encodable {}
        let reply: Key = try await api.post("/api/auth/profile", body: Empty())
        KeychainStore.saveAPIKey(reply.apiKey)
        return reply.apiKey
    }

    static func submitMiningReport(event: String, image: String) async {
        struct Meta: Encodable {
            let event: String
            let image: String
            let host : HostSnapshot
        }
        struct Body: Encodable { let meta: Meta }
        struct Empty: Decodable {}

        let host = await HostSnapshot.read()
        let body = Body(meta: Meta(event: event, image: image, host: host))
        let _: Empty? = try? await api.post("/api/docker/reports", body: body)
    }

    // CoreAPI.swift
    static func images() async throws -> [DockerImage] {

        // exact JSON keys coming from the server
        struct Row: Decodable {
            let id         : UUID?
            let userId     : UUID?
            let name       : String
            let description: String?
            let hubURL     : String
            let version    : String?
            let tags       : [String]?
            let status     : Int
            let createdAt  : Date?
            
            enum CodingKeys: String, CodingKey {
                case id, userId, name, description
                case hubURL = "hub_url"
                case version, tags, status, createdAt
            }
        }
        struct Wrapper: Decodable { let rows: [Row] }   // { success, rows }

        // ① attempt wrapper – if it fails, assume bare array
        let rows: [Row]
        if let wrapped: Wrapper = try? await api.get("/api/docker/images") {
            rows = wrapped.rows
        } else {
            rows = try await api.get("/api/docker/images") // plain [Row]
        }

        // ② map to our uniform model
        return rows.map {
            DockerImage(
                id:         $0.id ?? UUID(),
                userId:     $0.userId,
                name:       $0.name,
                description:$0.description ?? "",
                hubURL:     $0.hubURL,
                version:    $0.version ?? "",
                tags:       $0.tags ?? [],
                status:     $0.status,
                createdAt:  $0.createdAt
            )
        }
    }
}
