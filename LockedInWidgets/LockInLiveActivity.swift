@preconcurrency import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

/// The Lock Screen banner and Dynamic Island shown during a session. This is what people see
/// every time they glance at their locked phone, so the timer counts up here on its own.
struct LockInLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: LockInActivityAttributes.self) { context in
            LockScreenView(attributes: context.attributes, state: context.state, isStale: context.isStale)
                .activityBackgroundTint(Palette.background.opacity(0.92))
                .activitySystemActionForegroundColor(Palette.accent)
        } dynamicIsland: { context in
            let state = context.state
            let look = PhaseLook(phase: state.phase, isStale: context.isStale)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label(look.title, systemImage: look.icon)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(look.tint)
                        .padding(.leading, 6)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    SessionTimerText(state: state, isStale: context.isStale)
                        .font(.system(size: 26, weight: .semibold))
                        .foregroundStyle(look.tint)
                        .frame(maxWidth: 120, alignment: .trailing)
                        .padding(.trailing, 6)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 8) {
                        if let target = context.attributes.targetSeconds, target > 0 {
                            TargetProgressBar(state: state, target: target, isStale: context.isStale, tint: look.tint)
                        }
                        Text(StatusLine.text(attributes: context.attributes, state: state, isStale: context.isStale))
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.65))
                            .lineLimit(1)
                        SessionButtons(state: state, isStale: context.isStale)
                    }
                    .padding(.horizontal, 6)
                }
            } compactLeading: {
                Image(systemName: look.icon)
                    .foregroundStyle(look.tint)
            } compactTrailing: {
                SessionTimerText(state: state, isStale: context.isStale)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(look.tint)
                    .frame(maxWidth: 64)
            } minimal: {
                Image(systemName: look.icon)
                    .foregroundStyle(look.tint)
            }
            .keylineTint(Palette.accent)
        }
    }
}

// MARK: - Lock Screen

private struct LockScreenView: View {
    let attributes: LockInActivityAttributes
    let state: LockInActivityAttributes.ContentState
    let isStale: Bool

    var body: some View {
        let look = PhaseLook(phase: state.phase, isStale: isStale)
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Image(systemName: look.icon)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(look.tint == .white ? Color.black : Palette.onAccent)
                    .frame(width: 40, height: 40)
                    .background(look.tint, in: Circle())

                VStack(alignment: .leading, spacing: 2) {
                    Text(look.title)
                        .font(.headline)
                        .foregroundStyle(.white)
                    Text(subjectLine)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.65))
                }
                .lineLimit(1)

                Spacer(minLength: 8)

                SessionTimerText(state: state, isStale: isStale)
                    .font(.system(size: 36, weight: .semibold))
                    .foregroundStyle(look.tint)
                    .frame(maxWidth: 160, alignment: .trailing)
                    .layoutPriority(1)
            }

            if let target = attributes.targetSeconds, target > 0 {
                TargetProgressBar(state: state, target: target, isStale: isStale, tint: look.tint)
            }

            Text(StatusLine.text(attributes: attributes, state: state, isStale: isStale))
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.55))
                .lineLimit(1)

            SessionButtons(state: state, isStale: isStale)
        }
        .padding(16)
    }

    private var subjectLine: String {
        guard let name = attributes.subjectName, !name.isEmpty else { return "LockedIn" }
        let emoji = attributes.subjectEmoji.map { $0.isEmpty ? "" : "\($0) " } ?? ""
        return "\(emoji)\(name)"
    }
}

// MARK: - Pieces

/// Change the sound, pause or end the session without opening LockedIn. Each button runs an intent
/// inside the app (see `LockInIntents.swift`).
private struct SessionButtons: View {
    let state: LockInActivityAttributes.ContentState
    let isStale: Bool

    var body: some View {
        if state.phase != .ended && !isStale {
            HStack(spacing: 8) {
                let sound = state.sound ?? .none
                Button(intent: NextFocusSoundIntent()) {
                    pill(sound.isSilent ? "No sound" : sound.name, icon: sound.symbol, tint: .white)
                }
                .accessibilityLabel("Sound: \(sound.name). Switch to \(sound.next.name)")

                // Pause works in every phase, including while locked (it keeps the time so far).
                if state.phase == .onBreak {
                    Button(intent: TogglePauseIntent()) { pill("Resume", icon: "play.fill", tint: Palette.onBreak) }
                } else {
                    Button(intent: TogglePauseIntent()) { pill("Pause", icon: "pause.fill", tint: .white) }
                }

                Button(intent: EndLockInIntent()) { pill("End", icon: "stop.fill", tint: Palette.danger) }
            }
            .buttonStyle(.plain)
        }
    }

    private func pill(_ title: String, icon: String, tint: Color) -> some View {
        Label(title, systemImage: icon)
            .font(.caption.weight(.semibold))
            .lineLimit(1)
            .foregroundStyle(tint)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 34)
            .background(tint.opacity(0.16), in: Capsule())
    }
}

/// Counts up on its own while locked (no app updates needed); shows a fixed value otherwise.
///
/// `Text(timerInterval:)` reserves width for the value shown when the widget first renders, so once
/// the timer passes an hour and grows from `MM:SS` to `H:MM:SS` it would overflow. Staying on one
/// line and scaling down to fit keeps it legible instead of clipping.
private struct SessionTimerText: View {
    let state: LockInActivityAttributes.ContentState
    let isStale: Bool

    var body: some View {
        timer
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .multilineTextAlignment(.trailing)
    }

    @ViewBuilder private var timer: some View {
        if state.phase == .locked, !isStale, let start = state.virtualStart {
            let end = state.stopsAt ?? start.addingTimeInterval(24 * 3600)
            Text(timerInterval: start...max(start, end), countsDown: false)
        } else if state.phase == .onBreak, let since = state.breakSince {
            // While paused, the big number is how long the break has lasted.
            Text(timerInterval: since...since.addingTimeInterval(24 * 3600), countsDown: false)
        } else {
            Text(DurationText.clock(isStale ? (state.secondsAtStop ?? state.banked) : state.banked))
        }
    }
}

private struct TargetProgressBar: View {
    let state: LockInActivityAttributes.ContentState
    let target: TimeInterval
    let isStale: Bool
    let tint: Color

    var body: some View {
        HStack(spacing: 10) {
            Group {
                if state.phase == .locked, !isStale, let start = state.virtualStart {
                    ProgressView(timerInterval: start...start.addingTimeInterval(target), countsDown: false) {
                        EmptyView()
                    } currentValueLabel: {
                        EmptyView()
                    }
                } else {
                    ProgressView(value: min(state.banked, target), total: target)
                }
            }
            .progressViewStyle(.linear)
            .tint(tint)

            Text(state.banked >= target ? "Target hit ✓" : "Target \(DurationText.short(target))")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.white.opacity(0.65))
                .fixedSize()
        }
    }
}

/// Title, icon, and color for each phase.
private struct PhaseLook {
    let title: String
    let icon: String
    let tint: Color

    init(phase: LockInActivityAttributes.ContentState.Phase, isStale: Bool) {
        switch (phase, isStale) {
        case (.locked, true), (.ended, _):
            self.init(title: "Session ended", icon: "checkmark", tint: Palette.accent)
        case (.locked, false):
            self.init(title: "Locked in", icon: "lock.fill", tint: Palette.accent)
        case (.paused, _):
            self.init(title: "Unlocked", icon: "lock.open.fill", tint: Palette.paused)
        case (.onBreak, _):
            self.init(title: "Paused", icon: "pause.fill", tint: Palette.onBreak)
        case (.armed, _):
            self.init(title: "Ready", icon: "timer", tint: .white)
        }
    }

    private init(title: String, icon: String, tint: Color) {
        self.title = title
        self.icon = icon
        self.tint = tint
    }
}

private enum StatusLine {
    static func text(
        attributes: LockInActivityAttributes,
        state: LockInActivityAttributes.ContentState,
        isStale: Bool
    ) -> String {
        switch state.phase {
        case .armed:
            return "Lock your phone to start the timer"
        case .locked where isStale:
            return "Hit the auto-end limit. Open LockedIn to see your session."
        case .locked:
            switch state.unlockCount {
            case 0: return "Timer runs while your phone is locked"
            case 1: return "1 unlock so far"
            default: return "\(state.unlockCount) unlocks so far"
            }
        case .paused:
            return state.tracksAnyApp == true ? "Lock your phone to keep going" : "Open LockedIn and lock your phone to keep going"
        case .onBreak:
            return "\(DurationText.short(state.banked)) locked in so far"
        case .ended:
            return "Nice work. Session saved."
        }
    }
}
