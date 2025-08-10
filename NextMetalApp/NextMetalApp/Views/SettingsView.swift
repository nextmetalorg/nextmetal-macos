//
//  SettingsView.swift
//  NextMetalApp
//
import SwiftUI

private enum Layout {
    /// Base padding for the settings screen. Bumped up to ensure
    /// neon shadows have enough room to render without clipping.
    static let pad: CGFloat = 48
    static let gap: CGFloat = 32
    static let grid: [GridItem] = [
        .init(.fixed(160), spacing: gap),
        .init(.flexible(), spacing: gap)
    ]
}

struct SettingsView: View {
    
    var body: some View {
        VStack(alignment: .leading, spacing: Layout.gap) {
            header

        }
        .padding(Layout.pad)
        .foregroundStyle(.white.opacity(0.9))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

private var header: some View {
    HStack {
        Text("SETTINGS")
            .font(Orbitron.mono(size: 16, weight: .semibold))
            .foregroundColor(.cyberYellow)
            .neon()
        Spacer()
        Button("LOGOUT") { Task { } }
            .buttonStyle(.borderedProminent)
    }
}
