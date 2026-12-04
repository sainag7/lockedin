@preconcurrency import ActivityKit
import AppIntents
import Foundation
import WidgetKit

/// What the intents in `LockInIntents.swift` do once iOS runs them inside LockedIn. iOS may launch
/// the app in the background just for this, so everything goes through `AppModel.shared`.
enum OutsideAppActions {
    /// Starts a session with `sound`, or switches to `sound` if one is already running.
    /// `targetMinutes`: nil uses the default target from Settings, 0 means no target.
    static func start(sound: BackgroundSound, targetMinutes: Int?, source: String) async {
        let model = AppModel.shared
        model.settings.backgroundSound = sound
        if model.engine.session != nil {
            model.engine.soundSettingChanged()
            model.diagnostics.add(.session, "\(source): switched the sound to \(sound.name)")
            // The button may have shown "off" because its state lagged; show it on again.
            ControlCenter.shared.reloadControls(ofKind: ControlKind.lockIn)
            return
        }
        let minutes = targetMinutes ?? model.settings.defaultTargetMinutes
        model.engine.start(
            subjectID: model.settings.lastSubjectID,
            targetSeconds: minutes > 0 ? TimeInterval(minutes * 60) : nil
        )
        model.diagnostics.add(.session, "Started from \(source) with \(sound.name)")
        model.detector.checkForLockAfterOutsideAction("Started")
    }

    static func end(source: String) async {
        let model = AppModel.shared
        if model.engine.session == nil {
            // Nothing to end, but the button or Lock Screen showed a session: bring them up to date.
            model.diagnostics.add(.session, "End tapped in \(source) with no session running")
        } else {
            model.diagnostics.add(.session, "Ended from \(source)")
            model.engine.end()
        }
        // The Live Activity ends asynchronously, which can take iOS a few seconds. Control Center reads
        // the button's state from it, so wait for it to go, or the button would flip straight back on.
        for _ in 0..<50 where hasRunningActivity {
            try? await Task.sleep(for: .milliseconds(100))
        }
        ControlCenter.shared.reloadControls(ofKind: ControlKind.lockIn)
    }

    static func togglePause(source: String) async {
        let model = AppModel.shared
        let engine = model.engine
        guard let session = engine.session else {
            model.diagnostics.add(.session, "Pause tapped in \(source) with no session running")
            return
        }
        if session.isOnBreak {
            engine.resume()
            model.diagnostics.add(.session, "Resumed from \(source)")
            // Resumed with the phone still locked: count from now, not from the next lock.
            model.detector.checkForLockAfterOutsideAction("Resumed")
        } else if engine.canPause {
            engine.pause()
            model.diagnostics.add(.session, "Paused from \(source)")
        }
    }

    static func nextSound(source: String) async {
        let model = AppModel.shared
        let sound = model.settings.backgroundSound.next
        model.settings.backgroundSound = sound
        model.engine.soundSettingChanged()
        model.diagnostics.add(.session, "\(source): switched the sound to \(sound.name)")
    }

    /// True while a session's Live Activity is on screen. The Control Center button uses the same
    /// test, since the widget extension can't read the app's own storage.
    static var hasRunningActivity: Bool {
        Activity<LockInActivityAttributes>.activities.contains {
            $0.activityState == .active && $0.content.state.phase != .ended
        }
    }
}

/// "Hey Siri, lock in with LockedIn", and the same actions in the Shortcuts app and Action button.
struct LockedInShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: StartLockInIntent(),
            phrases: ["Lock in with \(.applicationName)", "Start a \(.applicationName) session"],
            shortTitle: "Lock In",
            systemImageName: "lock.fill"
        )
        AppShortcut(
            intent: EndLockInIntent(),
            phrases: ["End my \(.applicationName) session"],
            shortTitle: "End Session",
            systemImageName: "stop.fill"
        )
    }
}
