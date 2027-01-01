import SwiftUI
import AutoSortCore

/// Layout constants. A four-point rhythm, one accent, no decoration.
enum Layout {
    static let unit: CGFloat = 4
    static let tight: CGFloat = 8
    static let standard: CGFloat = 12
    static let loose: CGFloat = 16
    static let section: CGFloat = 24

    static let menuWidth: CGFloat = 320
    static let settingsWidth: CGFloat = 640
    static let settingsHeight: CGFloat = 580
    static let onboardingWidth: CGFloat = 520
}

extension View {
    func settingsPane() -> some View {
        padding(Layout.loose)
    }
}
