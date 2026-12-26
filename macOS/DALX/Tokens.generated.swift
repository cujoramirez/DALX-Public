// GENERATED — DO NOT EDIT
// Public design token snapshot.

import SwiftUI

public enum Tokens {

    public enum Palette {
        /// light #1C1C1E · dark #F2F2F7
        public static let onSurface = Color(
            light: Color(red: 0.1098, green: 0.1098, blue: 0.1176),
            dark: Color(red: 0.949, green: 0.949, blue: 0.9686)
        )
        /// light #8E4B00 · dark #FFB340
        public static let researchBanner = Color(
            light: Color(red: 0.5569, green: 0.2941, blue: 0.0),
            dark: Color(red: 1.0, green: 0.702, blue: 0.251)
        )
        /// light #5E5CE6 · dark #7D7AFF
        public static let statusError = Color(
            light: Color(red: 0.3686, green: 0.3608, blue: 0.902),
            dark: Color(red: 0.4902, green: 0.4784, blue: 1.0)
        )
        /// light #C9302C · dark #FF453A
        public static let statusInvalid = Color(
            light: Color(red: 0.7882, green: 0.1882, blue: 0.1725),
            dark: Color(red: 1.0, green: 0.2706, blue: 0.2275)
        )
        /// light #248A3D · dark #30D158
        public static let statusOk = Color(
            light: Color(red: 0.1412, green: 0.5412, blue: 0.2392),
            dark: Color(red: 0.1882, green: 0.8196, blue: 0.3451)
        )
        /// light #B25000 · dark #FF9F0A
        public static let statusUnavailable = Color(
            light: Color(red: 0.698, green: 0.3137, blue: 0.0),
            dark: Color(red: 1.0, green: 0.6235, blue: 0.0392)
        )
        /// light #FFFFFF · dark #1C1C1E
        public static let surface = Color(
            light: Color(red: 1.0, green: 1.0, blue: 1.0),
            dark: Color(red: 0.1098, green: 0.1098, blue: 0.1176)
        )
    }

    public enum Spacing {
        public static let lg: CGFloat = 24
        public static let md: CGFloat = 16
        public static let sm: CGFloat = 8
        public static let xl: CGFloat = 40
        public static let xs: CGFloat = 4
    }

    public enum Radius {
        public static let lg: CGFloat = 16
        public static let md: CGFloat = 10
        public static let sm: CGFloat = 6
    }

    public enum Typography {
        public static let body = Font.system(size: 13, weight: .regular)
        public static let measurementValue = Font.system(size: 15, weight: .medium)
        public static let sectionTitle = Font.system(size: 11, weight: .semibold)
    }
}

private extension Color {
    /// Resolves per appearance so a single token serves light and dark.
    init(light: Color, dark: Color) {
        self.init(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                ? NSColor(dark) : NSColor(light)
        })
    }
}
