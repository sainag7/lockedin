import Foundation
import SwiftData
import WidgetKit

/// Creates the app's long-lived objects and wires them together.
final class AppModel {
    /// The one instance. Intents run from Control Center or the Lock Screen reach the app through it,
    /// sometimes before any view exists.
    static let shared = AppModel()

    let container: ModelContainer
    let settings: AppSettings
    let diagnostics: DiagnosticsLog
    let notifications: NotificationScheduler
    let engine: SessionEngine
    let detector: LockDetector

    private init() {
        do {
            container = try ModelContainer(for: Subject.self, StudySession.self, LockSegment.self)
        } catch {
            fatalError("Couldn't open the LockedIn database: \(error)")
        }

        let settings = AppSettings()
        let diagnostics = DiagnosticsLog()
        let notifications = NotificationScheduler(settings: settings)
        let keepAlive = BackgroundAudio { diagnostics.add(.session, $0) }
        let liveActivities = LiveActivityController { diagnostics.add(.widget, $0) }

        let engine = SessionEngine(
            store: UserDefaultsSessionStore(),
            liveActivity: liveActivities,
            notifier: notifications,
            archive: SessionArchiver(context: container.mainContext),
            keepAlive: keepAlive,
            config: { settings.engineConfig },
            dayInterval: { settings.statsCalendar.interval(containing: $0) },
            bootTime: BootTime.current
        )
        engine.log = { diagnostics.add(.session, $0) }
        engine.onSessionStartOrEnd = { [weak engine] in
            SharedSessionFlag.isRunning = engine?.session != nil
            ControlCenter.shared.reloadControls(ofKind: ControlKind.lockIn)
            // Ending a Live Activity takes iOS a few seconds, and the button reads its state from it.
            Task {
                for delay in [1, 4] {
                    try? await Task.sleep(for: .seconds(delay))
                    ControlCenter.shared.reloadControls(ofKind: ControlKind.lockIn)
                }
            }
        }
        // The flag outlives the app (the keychain survives a reinstall), so set it from the truth.
        SharedSessionFlag.isRunning = engine.session != nil
        ControlCenter.shared.reloadControls(ofKind: ControlKind.lockIn)
        // A launch mid-session means the previous run was stopped (by iOS, a crash, or Xcode).
        diagnostics.add(.lifecycle, engine.session == nil ? "App launched" : "App launched mid-session (the last run was stopped)")

        self.settings = settings
        self.diagnostics = diagnostics
        self.notifications = notifications
        self.engine = engine
        self.detector = LockDetector(engine: engine, log: diagnostics) { settings.detectionMode }

        // The detector checks for a passcode first; background tracking depends on it.
        detector.start()
        engine.restoreAfterLaunch()
        notifications.updateDailyReminder()
        #if DEBUG
        WidgetSelfTest.runIfRequested(engine: engine, liveActivity: liveActivities, log: diagnostics)
        #endif
    }
}
