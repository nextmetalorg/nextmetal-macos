//
//  UIConstants.swift
//  NextMetal
//
import SwiftUI

enum UI {
    static let outerPad: CGFloat = 48
    static let rowGap  : CGFloat = 12
    static let honeyGap: CGFloat = 48
    static let consoleW: CGFloat = 220
    static let consoleH: CGFloat = 120
    static let buttonH: CGFloat = 140
    static let minWidth: CGFloat = 700
    static let minHeight: CGFloat = 700

    static let hexGrid: [GridItem] =
        Array(repeating: .init(.fixed(160), spacing: 8), count: 3)

    static let profileGrid: [GridItem] = [
        .init(.fixed(160), spacing: rowGap),
        .init(.flexible(), spacing: rowGap)
    ]
}
