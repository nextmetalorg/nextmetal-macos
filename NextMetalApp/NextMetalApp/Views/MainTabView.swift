//
//  MainTabView.swift
//  NextMetalApp
//
import SwiftUI

// ───────────────────────── Layout constants ─────────────────────────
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

struct MainTabView: View {
    var body: some View {
        TabView {
            DockerView()
                .tabItem { Label("NextMetal", systemImage: "shippingbox") }
        }
        .frame(width: Layout.minWidth, height: Layout.minHeight)
    }
}
