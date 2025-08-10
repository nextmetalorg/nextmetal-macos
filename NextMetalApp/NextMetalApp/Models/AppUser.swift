//
//  AppUser.swift
//  NextMetalApp
//

import Foundation

struct AppUser: Decodable, Identifiable {
    let id          : UUID
    let email       : String
    let nickname    : String?
    let totalPoints : Int

    enum CodingKeys: String, CodingKey {
        case id, email, nickname
        case totalPoints = "total_points"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id       = try c.decode(UUID.self,   forKey: .id)
        email    = try c.decode(String.self, forKey: .email)
        nickname = try? c.decodeIfPresent(String.self, forKey: .nickname)

        totalPoints =
              (try? c.decodeIfPresent(Int.self, forKey: .totalPoints))
          ??  0
    }
}

extension AppUser {
    init(id: UUID, email: String, nickname: String?, totalPoints: Int) {
        self.id = id
        self.email = email
        self.nickname = nickname
        self.totalPoints = totalPoints
    }
}
