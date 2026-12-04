import Foundation
import SwiftData
import Testing
@testable import LockedIn

/// The session timeline (locked in vs phone vs break), editing a session's times, and the Day range.
struct DayAndEditingTests {
    private func range(_ from: TimeInterval, _ to: TimeInterval) -> DateInterval {
        DateInterval(start: t0 + from, end: t0 + to)
    }

    // MARK: Timeline

    @Test func timelineSplitsLockedPhoneAndBreakTime() {
        // Locked 0–20, phone 20–25, break 25–35, locked 35–50, phone 50–60.
        let timeline = SessionTimeline(
            start: t0,
            end: t0 + 60 * minute,
            locked: [range(0, 20 * minute), range(35 * minute, 50 * minute)],
            breaks: [range(25 * minute, 35 * minute)]
        )
        #expect(timeline.pieces.map(\.kind) == [.locked, .phone, .onBreak, .locked, .phone])
        #expect(timeline.lockedSeconds == 35 * minute)
        #expect(timeline.phoneSeconds == 15 * minute)
        #expect(timeline.breakSeconds == 10 * minute)
    }

    @Test func timelineClipsAndMergesStretches() {
        let timeline = SessionTimeline(
            start: t0,
            end: t0 + 30 * minute,
            locked: [range(-10 * minute, 10 * minute), range(5 * minute, 15 * minute), range(25 * minute, 50 * minute)]
        )
        #expect(timeline.lockedSeconds == 20 * minute)
        #expect(timeline.phoneSeconds == 10 * minute)
        #expect(timeline.pieces.count == 3)
    }

    @Test func oldSessionsTakeUnplacedBreakTimeOffThePhoneTotal() {
        let timeline = SessionTimeline(
            start: t0,
            end: t0 + 60 * minute,
            locked: [range(0, 30 * minute)],
            untrackedBreakSeconds: 20 * minute
        )
        #expect(timeline.phoneSeconds == 10 * minute)
        #expect(timeline.breakSeconds == 20 * minute)
    }

    @Test func engineRecordsWhenBreaksHappen() {
        let harness = Harness()
        let engine = harness.makeEngine()
        engine.start(subjectID: nil, targetSeconds: nil, at: t0)
        engine.appDidEnterBackground(at: t0, lockLikeTransition: true)
        engine.lockConfirmed(verified: true, lockedAt: t0)
        engine.appDidBecomeActive(at: t0 + 10 * minute)
        engine.pause(at: t0 + 12 * minute)
        engine.resume(at: t0 + 20 * minute)
        engine.end(at: t0 + 25 * minute)

        let saved = try! #require(harness.archive.archived.first)
        #expect(saved.breaks == [range(12 * minute, 20 * minute)])
        let timeline = saved.timeline
        #expect(timeline.lockedSeconds == 10 * minute)
        #expect(timeline.breakSeconds == 8 * minute)
        #expect(timeline.phoneSeconds == 7 * minute, "2 minutes before the break, 5 after")
    }

    // MARK: Editing

    @MainActor
    private func savedSession(in context: ModelContext) -> StudySession {
        let session = StudySession(
            id: UUID(), startedAt: t0, endedAt: t0 + 60 * minute, lockedSeconds: 40 * minute,
            unlockCount: 1, leftAppCount: 0, targetSeconds: nil, endReason: .manual
        )
        context.insert(session)
        session.segments = [
            LockSegment(start: t0 + 5 * minute, end: t0 + 25 * minute, verified: true),
            LockSegment(start: t0 + 35 * minute, end: t0 + 55 * minute, verified: true),
        ]
        session.breaks = []
        return session
    }

    @MainActor
    private func context() throws -> ModelContext {
        let container = try ModelContainer(
            for: Subject.self, StudySession.self, LockSegment.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        return ModelContext(container)
    }

    @MainActor @Test func editingStretchesUpdatesTheSavedSession() throws {
        let context = try context()
        let session = savedSession(in: context)
        var draft = SessionDraft(session: session)
        #expect(draft.problem == nil)

        // Was actually locked 25–35 too (the phone was face down), and stopped at 50.
        draft.stretches[0].end = t0 + 35 * minute
        draft.endedAt = t0 + 50 * minute
        #expect(draft.hasLockedTimeOutsideSession)
        draft.apply(to: session, in: context, now: t0 + 2 * hour)

        #expect(session.endedAt == t0 + 50 * minute)
        #expect(session.lockedSeconds == 45 * minute, "Joined into one stretch and cut at the new end")
        #expect(session.segments.count == 1)
        #expect(session.unlockCount == 0)
        #expect(session.timeline.phoneSeconds == 0)
        #expect(session.editedAt == t0 + 2 * hour)
    }

    @MainActor @Test func draftRejectsImpossibleTimes() throws {
        let context = try context()
        var draft = SessionDraft(session: savedSession(in: context))
        draft.endedAt = t0 - minute
        #expect(draft.problem != nil)

        draft.endedAt = t0 + hour
        draft.stretches[0].end = draft.stretches[0].start - minute
        #expect(draft.problem != nil)

        draft.stretches = []
        #expect(draft.problem == "Add some locked time, or delete the session instead.")
    }

    @MainActor @Test func addAndLockWholeSession() throws {
        let context = try context()
        var draft = SessionDraft(session: savedSession(in: context))
        draft.addStretch()
        // The longest phone gap is 25–35.
        #expect(draft.stretches.contains { $0.start == t0 + 25 * minute && $0.end == t0 + 35 * minute })

        draft.breaks = [range(50 * minute, 55 * minute)]
        draft.lockWholeSession()
        #expect(draft.timeline.lockedSeconds == 55 * minute)
        #expect(draft.timeline.breakSeconds == 5 * minute)
        #expect(draft.timeline.phoneSeconds == 0)
    }

    // MARK: Day range

    @Test func dayStatsBucketByHourAndCompareWithThisTimeYesterday() {
        let cal = StatsCalendar(calendar: utc, dayStartHour: 0)
        let today = utc.startOfDay(for: t0)
        let yesterday = today - 24 * hour
        let data = StudyData(
            segments: [
                // Yesterday: 1h in the morning, 2h in the evening (after "this time").
                SegmentSample(start: yesterday + 9 * hour, end: yesterday + 10 * hour, subjectID: nil),
                SegmentSample(start: yesterday + 18 * hour, end: yesterday + 20 * hour, subjectID: nil),
                // Today: 9:30–11:00.
                SegmentSample(start: today + 9.5 * hour, end: today + 11 * hour, subjectID: nil),
            ],
            sessions: [SessionSample(id: UUID(), start: today + 9 * hour, end: today + 11 * hour, lockedSeconds: 90 * minute, focus: 0.75, subjectID: nil, phoneSeconds: 30 * minute)],
            calendar: cal,
            now: t0
        )
        let stats = PeriodStats(data: data, range: .day, offset: 0, goal: 2 * hour, subjects: [:])
        #expect(stats.buckets.count == 24)
        #expect(stats.buckets[9].seconds == 30 * minute)
        #expect(stats.buckets[10].seconds == hour)
        #expect(stats.total == 90 * minute)
        #expect(stats.previousTotal == hour, "Only yesterday up to noon")
        #expect(stats.phoneSeconds == 30 * minute)
        #expect(stats.subtitle == "Today")
        #expect(stats.insights.first == "Up 50% from this time yesterday. 📈")

        let previous = PeriodStats(data: data, range: .day, offset: -1, goal: 2 * hour, subjects: [:])
        #expect(previous.total == 3 * hour)
        #expect(previous.subtitle == "Yesterday")
    }
}
