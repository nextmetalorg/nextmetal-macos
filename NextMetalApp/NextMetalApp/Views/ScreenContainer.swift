import SwiftUI

/// A wrapper view that applies consistent outer padding and margins
/// so multiple screens share identical layout structure.
struct ScreenContainer<Content: View>: View {
    let alignment: HorizontalAlignment
    let spacing: CGFloat
    @ViewBuilder let content: Content

    init(alignment: HorizontalAlignment = .leading,
         spacing: CGFloat = UI.rowGap,
         @ViewBuilder content: () -> Content) {
        self.alignment = alignment
        self.spacing = spacing
        self.content = content()
    }

    var body: some View {
        VStack(alignment: alignment, spacing: spacing) {
            content
        }
        .padding(UI.outerPad)
        .foregroundStyle(.white.opacity(0.9))
        .frame(maxWidth: .infinity,
               maxHeight: .infinity,
               alignment: .topLeading)
    }
}
