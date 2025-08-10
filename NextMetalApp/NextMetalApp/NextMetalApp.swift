//
//  NextMetalAppApp.swift
//  NextMetalApp
//
import SwiftUI

private enum Layout {
    static let pad   = UI.outerPad
    static let gap   = UI.rowGap
    static let grid  = UI.hexGrid
    static let honeycombSpacing = UI.honeyGap
    static let consoleWidth = UI.consoleW
    static let consoleHeight = UI.consoleH
    static let minWidth = UI.minWidth
    static let minHeight = UI.minHeight
}

@main
struct NextMetalApp: App {
    @StateObject private var authVM = AuthViewModel()

    var body: some Scene {
        WindowGroup {
            if authVM.user == nil {
                LoginView(vm: authVM)
                    .frame(minWidth: Layout.minWidth, maxWidth: .infinity, minHeight: Layout.minHeight, maxHeight: .infinity)
                    .background(Color.cyberBg)
                    .environmentObject(authVM)
            } else {
                MainTabView()
                    .frame(minWidth: Layout.minWidth, maxWidth: .infinity, minHeight: Layout.minHeight, maxHeight: .infinity)
                    .background(Color.cyberBg)
                    .environmentObject(authVM)
            }
        }
    }
}
