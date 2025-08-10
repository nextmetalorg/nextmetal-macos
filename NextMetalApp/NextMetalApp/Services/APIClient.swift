//
// APIClient.swift
//  NextMetalApp
//

import Foundation

#if DEBUG
@inline(__always) private func dbg(_ items: Any...) {
    print("[API]", items.map { "\($0)" }.joined(separator: " "))
}
#else
@inline(__always) private func dbg(_: Any...) {}
#endif

struct APIClient {
    static let shared = APIClient()

    let baseURL = URL(string: "https://www.nextmetal.org")!

    let session : URLSession  = .shared
    let decoder : JSONDecoder = {
        let d = JSONDecoder()
        let f = ISO8601DateFormatter()
        f.formatOptions.insert(.withFractionalSeconds)
        d.dateDecodingStrategy = .custom { decoder in
            let v = try decoder.singleValueContainer().decode(String.self)
            return f.date(from: v)!
        }
        return d
    }()

    // ------------- GET -----------------
    func get<T: Decodable>(_ path: String,
                           headers extra: [String: String] = [:]) async throws -> T {
        var rq = URLRequest(url: baseURL.appendingPathComponent(path))
        rq.httpMethod = "GET"
        rq.setValue("application/json", forHTTPHeaderField: "Accept")
        attachAuthHeader(&rq)
        extra.forEach { rq.setValue($1, forHTTPHeaderField: $0) }
        return try await fetch(rq)
    }

    // ------------- POST ----------------
    func post<T: Decodable, Body: Encodable>(_ path: String,
                                             body: Body,
                                             headers extra: [String: String] = [:]) async throws -> T {
        var rq = URLRequest(url: baseURL.appendingPathComponent(path))
        rq.httpMethod = "POST"
        rq.httpBody   = try JSONEncoder().encode(body)
        rq.setValue("application/json", forHTTPHeaderField: "Content-Type")
        rq.setValue("application/json", forHTTPHeaderField: "Accept")
        attachAuthHeader(&rq)
        extra.forEach { rq.setValue($1, forHTTPHeaderField: $0) }
        return try await fetch(rq)
    }

    // ------------- DELETE --------------
    func delete<T: Decodable>(_ path: String,
                              headers extra: [String: String] = [:]) async throws -> T {
        var rq = URLRequest(url: baseURL.appendingPathComponent(path))
        rq.httpMethod = "DELETE"
        rq.setValue("application/json", forHTTPHeaderField: "Accept")
        attachAuthHeader(&rq)
        extra.forEach { rq.setValue($1, forHTTPHeaderField: $0) }
        return try await fetch(rq)
    }

    // MARK: internal plumbing -----------
    private func fetch<T: Decodable>(_ rq: URLRequest) async throws -> T {
        dbg(rq.httpMethod ?? "GET DOCKER IMAGES", rq.url?.absoluteString ?? "")
        
        let (data, resp) = try await session.data(for: rq)
        try validate(resp, data)
        return try decoder.decode(T.self, from: data)
    }

    private func attachAuthHeader(_ rq: inout URLRequest) {
        if let jwt = CoreAPI.jwt, rq.value(forHTTPHeaderField: "Authorization") == nil {
            rq.setValue("Bearer \(jwt)", forHTTPHeaderField: "Authorization")
        }
        if let key = CoreAPI.apiKey, rq.value(forHTTPHeaderField: "X-API-Key") == nil {
            rq.setValue(key, forHTTPHeaderField: "X-API-Key")
        }
        rq.setValue("desktop", forHTTPHeaderField: "X-Client")
    }

    private func validate(_ resp: URLResponse, _ data: Data) throws {
        guard let http = resp as? HTTPURLResponse else { return }
        dbg("STATUS", http.statusCode)
        if let txt = String(data: data, encoding: .utf8) { dbg("BODY", txt) }

        if http.statusCode == 401 {
            CoreAPI.logout()
            throw URLError(.userAuthenticationRequired)
        }
        guard 200..<300 ~= http.statusCode else {
            throw URLError(.badServerResponse)
        }
        if let mime = http.value(forHTTPHeaderField: "Content-Type"),
           !mime.contains("application/json") {
            throw URLError(.cannotParseResponse)
        }
    }
}
