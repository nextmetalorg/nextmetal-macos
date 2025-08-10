//
//  ProfileViewModel.swift
//  NextMetalApp
//
import SwiftUI

@MainActor
final class ProfileViewModel: ObservableObject {

    // public‑facing state -------------------------------
    @Published private(set) var profile: UserProfile?
    @Published var errorMessage: String?
    @Published var isLoading = false

    // refresh ------------------------------------------
    func refresh() async {
        guard CoreAPI.jwt != nil else {
            errorMessage = "Login required"; return
        }

        isLoading = true
        defer { isLoading = false }

        do {
            profile = try await CoreAPI.profile()
            errorMessage = nil
        } catch {
            errorMessage = "Offline – showing cached data"
        }
    }

    func logout() {
        profile = nil
        errorMessage = nil
    }
    
    // computed helpers ---------------------------------
    var nickname   : String { profile?.user.nickname ?? "Anonymous" }
    var email      : String { profile?.user.email    ?? "unknown"   }
    var totalPoints: Int    { profile?.totalPoints   ?? 0           }
}
