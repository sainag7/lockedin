import SwiftUI

/// The app's colors (the "Graphite" look). Shared with the widget extension so the Live Activity matches the app.
///
/// The interface itself stays neutral graphite. Color carries meaning: subject colors label time,
/// green means locked in or goal met, amber means unlocked, blue means on a break.
nonisolated enum Palette {
    static let background = Color(hex: 0x111113)
    static let surface = Color(hex: 0x1A1A1D)
    static let surfaceRaised = Color(hex: 0x242428)
    static let stroke = Color(hex: 0x2A2A2F)
    /// Empty bars, ring tracks and other "nothing here yet" shapes.
    static let track = Color(hex: 0x242428)

    /// Off-white: the main action (Lock In) and selected neutral chips.
    static let primary = Color(hex: 0xEDEDEF)
    static let onPrimary = Color(hex: 0x111113)

    /// Muted green: locked in, goal met.
    static let accent = Color(hex: 0x8CCBA6)
    /// Amber: unlocked (timer stopped until the next lock).
    static let paused = Color(hex: 0xE2B97A)
    /// Muted blue: paused with the Pause button.
    static let onBreak = Color(hex: 0x8AAFD6)
    /// Warm orange: streak flame.
    static let streak = Color(hex: 0xD9A05A)
    static let danger = Color(hex: 0xE07A70)

    static let textPrimary = Color(hex: 0xEDEDEF)
    static let textSecondary = Color(hex: 0x9A9AA3)
    static let textTertiary = Color(hex: 0x6B6B74)
    static let onAccent = Color(hex: 0x111113)

    /// Color for time with no subject ("Anything").
    static let noSubject = Color(hex: 0x7C7C85)

    /// Colors offered for subjects, stored on `Subject` as hex strings.
    /// Desaturated so they sit back on the dark background instead of glowing.
    static let subjectHexes = ["7F8BD6", "C99A63", "62A99B", "C47A8F", "8FAF7A", "6E9CC2", "D2B25C", "A58FCB"]

    /// The bright colors from the earlier look, mapped to their Graphite versions so
    /// subjects people already made pick up the new palette without a data migration.
    private static let legacyHexes: [String: String] = [
        "BEF264": "8FAF7A",
        "7DD3FC": "6E9CC2",
        "C4B5FD": "A58FCB",
        "F9A8D4": "C47A8F",
        "FCD34D": "D2B25C",
        "6EE7B7": "62A99B",
        "FDBA74": "C99A63",
        "FDA4AF": "C47A8F",
    ]

    static func subjectColor(_ hex: String?) -> Color {
        guard let hex else { return noSubject }
        let mapped = legacyHexes[hex.uppercased()] ?? hex
        guard let value = UInt32(mapped, radix: 16) else { return noSubject }
        return Color(hex: value)
    }
}

extension Color {
    nonisolated init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}
