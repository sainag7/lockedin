import Foundation
import SwiftData

/// A saved session's times while they're being edited by hand. Nothing changes until `apply(to:)`.
nonisolated struct SessionDraft: Equatable, Sendable {
    nonisolated struct Stretch: Identifiable, Equatable, Sendable {
        var id = UUID()
        var start: Date
        var end: Date
        /// Whether the lock was confirmed by iOS. New stretches added by hand count as confirmed.
        var verified = true
        var duration: TimeInterval { max(0, end.timeIntervalSince(start)) }
    }

    var startedAt: Date
    var endedAt: Date
    var stretches: [Stretch]
    var breaks: [DateInterval]
    /// Break time from before break times were recorded (nil when they are).
    var untrackedBreakSeconds: TimeInterval?

    /// Locked stretches cut to the session and joined where they overlap.
    var lockedRanges: [DateInterval] {
        guard endedAt > startedAt else { return [] }
        return SessionTimeline.merge(stretches.compactMap { stretch in
            let start = max(stretch.start, startedAt)
            let end = min(stretch.end, endedAt)
            return end > start ? DateInterval(start: start, end: end) : nil
        })
    }

    var timeline: SessionTimeline {
        let locked = lockedRanges
        return SessionTimeline(
            start: locked.first?.start ?? startedAt,
            end: max(startedAt, endedAt),
            locked: locked,
            breaks: breaks,
            untrackedBreakSeconds: untrackedBreakSeconds ?? 0
        )
    }

    /// Why the draft can't be saved, if it can't.
    var problem: String? {
        if endedAt <= startedAt { return "The session has to end after it starts." }
        if stretches.contains(where: { $0.end <= $0.start }) { return "Each locked stretch has to end after it starts." }
        if lockedRanges.isEmpty { return "Add some locked time, or delete the session instead." }
        return nil
    }

    /// True when some locked time falls outside the session and will be cut off on save.
    var hasLockedTimeOutsideSession: Bool {
        stretches.contains { $0.end > $0.start && ($0.start < startedAt || $0.end > endedAt) }
    }

    // MARK: Edits

    /// Adds a locked stretch in the longest stretch of phone time, or at the end of the session.
    mutating func addStretch() {
        let timeline = timeline
        let gap = timeline.pieces.filter { $0.kind == .phone }.max { $0.duration < $1.duration }
        if let gap, gap.duration >= 60 {
            stretches.append(Stretch(start: gap.start, end: gap.end))
        } else {
            // No room: add 15 minutes at the end and stretch the session to fit.
            let start = endedAt
            endedAt = start.addingTimeInterval(15 * 60)
            stretches.append(Stretch(start: start, end: endedAt))
        }
        stretches.sort { $0.start < $1.start }
    }

    /// Counts the whole session as locked in, except breaks.
    mutating func lockWholeSession() {
        guard endedAt > startedAt else { return }
        let whole = [DateInterval(start: startedAt, end: endedAt)]
        let clippedBreaks = breaks.compactMap { range -> DateInterval? in
            let s = max(range.start, startedAt), e = min(range.end, endedAt)
            return e > s ? DateInterval(start: s, end: e) : nil
        }
        stretches = SessionTimeline.subtract(whole, SessionTimeline.merge(clippedBreaks))
            .map { Stretch(start: $0.start, end: $0.end) }
        untrackedBreakSeconds = untrackedBreakSeconds.map { _ in 0 }
    }
}

@MainActor
extension SessionDraft {
    init(session: StudySession) {
        startedAt = session.startedAt
        endedAt = session.endedAt
        stretches = session.orderedSegments.map { Stretch(start: $0.start, end: max($0.start, $0.end), verified: $0.verified) }
        breaks = session.breaks
        untrackedBreakSeconds = session.breaksData == nil && session.breakSeconds > 0 ? session.breakSeconds : nil
    }

    /// Writes the draft into `session`. Call only when `problem` is nil.
    func apply(to session: StudySession, in context: ModelContext, now: Date = .now) {
        guard problem == nil else { return }
        let locked = lockedRanges
        let timeline = timeline
        let stretchesChanged = locked != session.orderedSegments.map { DateInterval(start: $0.start, end: max($0.start, $0.end)) }

        session.startedAt = startedAt
        session.endedAt = endedAt

        if stretchesChanged {
            let verifiedByStart = Dictionary(stretches.map { ($0.start, $0.verified) }, uniquingKeysWith: { a, b in a && b })
            for segment in session.segments { context.delete(segment) }
            session.segments = locked.map { LockSegment(start: $0.start, end: $0.end, verified: verifiedByStart[$0.start] ?? true) }
            // Each switch from locked straight to phone time is an unlock.
            let kinds: [SessionTimeline.Kind] = timeline.pieces.map(\.kind)
            var unlocks = 0
            for index in kinds.indices.dropLast() where kinds[index] == .locked && kinds[index + 1] == .phone {
                unlocks += 1
            }
            session.unlockCount = unlocks
        }
        session.lockedSeconds = timeline.lockedSeconds

        // Breaks are kept where they still fall inside the session; only time after the first lock counts against focus.
        let kept = breaks.compactMap { range -> DateInterval? in
            let s = max(range.start, startedAt), e = min(range.end, endedAt)
            return e > s ? DateInterval(start: s, end: e) : nil
        }
        session.breaks = kept
        if untrackedBreakSeconds == nil {
            let first = locked.first?.start ?? startedAt
            session.breakSeconds = kept.reduce(0) { $0 + max(0, $1.end.timeIntervalSince(max($1.start, first))) }
        } else {
            session.breaksData = nil
            session.breakSeconds = timeline.breakSeconds
        }
        if untrackedBreakSeconds == nil {
            session.breakCount = kept.count
        } else if session.breakSeconds == 0 {
            session.breakCount = 0
        }
        session.editedAt = now
    }
}
