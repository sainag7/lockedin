import AppIntents
import Foundation

// Actions that start, change and end a session from outside the app: the Control Center button,
// the buttons on the Lock Screen and Dynamic Island, Siri and Shortcuts.
//
// This file is built into both the app and the widget extension, because the widgets need the
// intent types to make their buttons. The work itself only happens in the app: every intent here
// is an `AudioPlaybackIntent` or `LiveActivityIntent`, so iOS runs `perform()` inside LockedIn
// (launching it in the background if needed), never in the extension.

/// The Control Center button's id, shared so the app can ask iOS to refresh it.
nonisolated enum ControlKind {
    static let lockIn = "com.sainagamalla.lockedin.LockInControl"
}

extension BackgroundSound: AppEnum {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Focus sound"
    static let caseDisplayRepresentations: [BackgroundSound: DisplayRepresentation] = [
        .brown: DisplayRepresentation(title: "Dark", subtitle: "Deep, rumbly brown noise", image: .init(systemName: "moon.fill")),
        .pink: DisplayRepresentation(title: "Balanced", subtitle: "Soft, natural pink noise", image: .init(systemName: "waveform")),
        .white: DisplayRepresentation(title: "Bright", subtitle: "Full white noise", image: .init(systemName: "sun.max.fill")),
        .deep: DisplayRepresentation(title: "Deep", subtitle: "Even lower and calmer than Dark", image: .init(systemName: "water.waves.and.arrow.down")),
        .ocean: DisplayRepresentation(title: "Ocean", subtitle: "Brown noise that swells like surf", image: .init(systemName: "water.waves")),
        .none: DisplayRepresentation(title: "No sound", subtitle: "Silent session", image: .init(systemName: "speaker.slash.fill")),
    ]
}

/// The session target a Control Center button starts with.
nonisolated enum TargetLength: String, AppEnum, CaseIterable, Sendable {
    case appDefault, none, min25, min50, min90, min120

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Target"
    static let caseDisplayRepresentations: [TargetLength: DisplayRepresentation] = [
        .appDefault: "Your default",
        .none: "No target",
        .min25: "25 min",
        .min50: "50 min",
        .min90: "90 min",
        .min120: "2 hours",
    ]

    /// Minutes for a fixed length, nil for "your default", 0 for no target.
    var minutes: Int? {
        switch self {
        case .appDefault: nil
        case .none: 0
        case .min25: 25
        case .min50: 50
        case .min90: 90
        case .min120: 120
        }
    }

    /// Short text for the Control Center button, e.g. "50m".
    var shortLabel: String? {
        switch self {
        case .appDefault, .none: nil
        case .min25: "25m"
        case .min50: "50m"
        case .min90: "90m"
        case .min120: "2h"
        }
    }
}

// MARK: - Control Center

/// What you pick when you add or edit the Lock In button in Control Center.
struct LockInControlConfiguration: ControlConfigurationIntent {
    static let title: LocalizedStringResource = "Lock In"
    static let description = IntentDescription("Choose the sound and target this button starts with.")

    @Parameter(title: "Sound", default: .brown)
    var sound: BackgroundSound

    @Parameter(title: "Target", default: .appDefault)
    var target: TargetLength

    init() {}
}

/// The Control Center button: on starts a session with the chosen sound, off ends it.
struct ToggleLockInIntent: SetValueIntent, AudioPlaybackIntent, LiveActivityIntent {
    static let title: LocalizedStringResource = "Lock In"
    static let isDiscoverable = false

    @Parameter(title: "Locked in")
    var value: Bool

    @Parameter(title: "Sound", default: .brown)
    var sound: BackgroundSound

    @Parameter(title: "Target", default: .appDefault)
    var target: TargetLength

    init() {}

    init(sound: BackgroundSound, target: TargetLength) {
        self.sound = sound
        self.target = target
    }

    func perform() async throws -> some IntentResult {
        #if !WIDGET_EXTENSION
        if value {
            await OutsideAppActions.start(sound: sound, targetMinutes: target.minutes, source: "Control Center")
        } else {
            await OutsideAppActions.end(source: "Control Center")
        }
        #endif
        return .result()
    }
}

// MARK: - Siri and Shortcuts

struct StartLockInIntent: AudioPlaybackIntent, LiveActivityIntent {
    static let title: LocalizedStringResource = "Start a LockedIn Session"
    static let description = IntentDescription("Starts a session and plays your focus sound. The timer runs while your phone is locked.")

    @Parameter(title: "Sound", default: .brown)
    var sound: BackgroundSound

    @Parameter(title: "Target", default: .appDefault)
    var target: TargetLength

    init() {}

    func perform() async throws -> some IntentResult {
        #if !WIDGET_EXTENSION
        await OutsideAppActions.start(sound: sound, targetMinutes: target.minutes, source: "Shortcuts")
        #endif
        return .result()
    }
}

// MARK: - Lock Screen and Dynamic Island buttons

struct EndLockInIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "End LockedIn Session"
    static let description = IntentDescription("Ends and saves the current session.")

    init() {}

    func perform() async throws -> some IntentResult {
        #if !WIDGET_EXTENSION
        await OutsideAppActions.end(source: "the Lock Screen")
        #endif
        return .result()
    }
}

// Pause and Sound also conform to `AudioPlaybackIntent`: resuming restarts the focus sound (and the
// background tracking that rides on it), and iOS only lets an app start audio from the background
// when the intent that woke it is an audio one.

struct TogglePauseIntent: AudioPlaybackIntent, LiveActivityIntent {
    static let title: LocalizedStringResource = "Pause or Resume"
    static let isDiscoverable = false

    init() {}

    func perform() async throws -> some IntentResult {
        #if !WIDGET_EXTENSION
        await OutsideAppActions.togglePause(source: "the Lock Screen")
        #endif
        return .result()
    }
}

struct NextFocusSoundIntent: AudioPlaybackIntent, LiveActivityIntent {
    static let title: LocalizedStringResource = "Next Focus Sound"
    static let isDiscoverable = false

    init() {}

    func perform() async throws -> some IntentResult {
        #if !WIDGET_EXTENSION
        await OutsideAppActions.nextSound(source: "the Lock Screen")
        #endif
        return .result()
    }
}
