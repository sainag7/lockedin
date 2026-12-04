import AppIntents
import OSLog
import SwiftUI
import WidgetKit

private let controlLog = Logger(subsystem: "com.sainagamalla.lockedin.widgets", category: "Control")

/// The Lock In button in Control Center (also usable on the Lock Screen and the Action button).
/// Tap it to start a session with your chosen focus sound (Dark noise unless changed); tap again
/// to end it. Hold it while editing Control Center to pick the sound and target.
struct LockInControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        AppIntentControlConfiguration(kind: ControlKind.lockIn, provider: Provider()) { value in
            // People can size this as a small circle (icon only) or a wide oval (icon and text) when
            // editing Control Center. The icon is the lock in both, so the circle still reads as
            // LockedIn; the sound and target go in the oval's text.
            ControlWidgetToggle(isOn: value.isOn, action: ToggleLockInIntent(sound: value.sound, target: value.target)) {
                Label(value.isOn ? "Locked In" : "Lock In", systemImage: value.isOn ? "lock.fill" : "lock.open.fill")
            } valueLabel: { isOn in
                Label(isOn ? "On · \(value.sound.controlName)" : value.subtitle, systemImage: isOn ? "lock.fill" : "lock.open.fill")
            }
            .tint(Palette.accent)
        }
        .displayName("Lock In")
        // No `.promptsForUserConfiguration()`: with it, iOS leaves the tile blank and ignores taps
        // until the sound and target are picked, and on a real iPhone that prompt didn't appear.
        // Both have defaults, and holding the tile while editing Control Center still changes them.
        .description("Start a LockedIn session with your focus sound.")
    }
}

extension LockInControl {
    struct Value {
        var isOn: Bool
        var sound: BackgroundSound
        var target: TargetLength

        /// "Dark noise" when off, or "Dark · 50m" with a target (the tile only fits about 15 letters).
        var subtitle: String {
            guard let length = target.shortLabel else { return sound.controlName }
            return "\(sound.isSilent ? "Silent" : sound.name) · \(length)"
        }
    }

    struct Provider: AppIntentControlValueProvider {
        func previewValue(configuration: LockInControlConfiguration) -> Value {
            Value(isOn: false, sound: configuration.sound, target: configuration.target)
        }

        func currentValue(configuration: LockInControlConfiguration) async throws -> Value {
            // The app shares whether a session is running through the keychain (see
            // `SharedSessionFlag`); the extension can't read the app's storage or its Live Activities.
            let running = SharedSessionFlag.isRunning
            controlLog.notice("currentValue: session \(running ? "running" : "not running", privacy: .public)")
            return Value(isOn: running, sound: configuration.sound, target: configuration.target)
        }
    }
}

extension BackgroundSound {
    /// The name shown on the button: "Dark noise", "Ocean", "No sound".
    var controlName: String {
        switch self {
        case .none: "No sound"
        case .brown: "Dark noise"
        default: name
        }
    }
}
