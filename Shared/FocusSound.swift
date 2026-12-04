import Foundation

/// The focus sounds LockedIn can play during a session. All are generated in code (no audio files),
/// so they loop seamlessly and add nothing to the app's size. `none` is silence — the session still
/// needs *some* audio to stay awake in the background.
///
/// Dark, Balanced and Bright match Apple's Background Sounds of the same colors (brown, pink, white).
nonisolated enum BackgroundSound: String, CaseIterable, Codable, Sendable {
    case none, brown, pink, white, deep, ocean

    /// Stable integer handed to the sound generator.
    var code: Int {
        switch self {
        case .none: 0
        case .brown: 1
        case .pink: 2
        case .white: 3
        case .deep: 4
        case .ocean: 5
        }
    }

    var isSilent: Bool { self == .none }

    var name: String {
        switch self {
        case .none: "None"
        case .brown: "Dark"
        case .pink: "Balanced"
        case .white: "Bright"
        case .deep: "Deep"
        case .ocean: "Ocean"
        }
    }

    var blurb: String {
        switch self {
        case .none: "No sound"
        case .brown: "Deep, rumbly brown noise"
        case .pink: "Soft, natural pink noise"
        case .white: "Full white noise, masks sudden sounds"
        case .deep: "Even lower and calmer than Dark"
        case .ocean: "Brown noise that swells like surf"
        }
    }

    var symbol: String {
        switch self {
        case .none: "speaker.slash.fill"
        case .brown: "moon.fill"
        case .pink: "waveform"
        case .white: "sun.max.fill"
        case .deep: "water.waves.and.arrow.down"
        case .ocean: "water.waves"
        }
    }

    /// The sound after this one, for the "next sound" button on the Lock Screen. Wraps around.
    var next: BackgroundSound {
        let all = Self.allCases
        return all[(all.firstIndex(of: self)! + 1) % all.count]
    }
}
