//
//  UserProfile.swift
//  NextMetalApp
//

import Foundation


struct ProfileUserRow: Decodable {
    let id: UUID
    let email: String
    let nickname: String?
}

// MARK: – Main DTO
struct UserProfile: Decodable {

    // raw payload ----------------------------------------------------------
    let user: ProfileUserRow
    let points: Int

    enum CodingKeys: String, CodingKey {
        case user, points

    }
    // convenience helpers --------------------------------------------------
    var appUser: AppUser {
        AppUser(id: user.id,
                email: user.email,
                nickname: user.nickname,
                totalPoints: points)
    }

    var totalPoints: Int { points }
}
