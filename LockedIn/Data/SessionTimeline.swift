import Foundation

/// A session cut into back-to-back pieces: locked in, on the phone (unlocked), or on a break.
/// Used by the timeline bar and the "locked in vs phone" totals.
nonisolated struct SessionTimeline: Equatable, Sendable {
    nonisolated enum Kind: Equatable, Sendable {
        case locked, phone, onBreak
    }

    nonisolated struct Piece: Equatable, Sendable {
        var kind: Kind
        var start: Date
        var end: Date
        var duration: TimeInterval { end.timeIntervalSince(start) }
    }

    let start: Date
    let end: Date
    let pieces: [Piece]
    /// Break time with no recorded times (sessions saved before break times were kept). It's
    /// somewhere in the phone pieces, so it's taken off the phone total rather than drawn.
    let untrackedBreakSeconds: TimeInterval

    /// - Parameters:
    ///   - start: Where the bar starts, normally the first lock.
    ///   - locked: Locked stretches. Anything outside `start...end` is cut off.
    ///   - breaks: Breaks taken with the Pause button. Locked time wins where they overlap.
    init(start: Date, end: Date, locked: [DateInterval], breaks: [DateInterval] = [], untrackedBreakSeconds: TimeInterval = 0) {
        let end = max(start, end)
        self.start = start
        self.end = end

        let clip: ([DateInterval]) -> [DateInterval] = { ranges in
            Self.merge(ranges.compactMap { range in
                let s = max(range.start, start)
                let e = min(range.end, end)
                return e > s ? DateInterval(start: s, end: e) : nil
            })
        }
        let lockedRanges = clip(locked)
        let breakRanges = Self.subtract(clip(breaks), lockedRanges)

        var marks: [(DateInterval, Kind)] = lockedRanges.map { ($0, .locked) } + breakRanges.map { ($0, .onBreak) }
        marks.sort { $0.0.start < $1.0.start }

        var pieces: [Piece] = []
        var cursor = start
        for (range, kind) in marks {
            if range.start > cursor { pieces.append(Piece(kind: .phone, start: cursor, end: range.start)) }
            pieces.append(Piece(kind: kind, start: range.start, end: range.end))
            cursor = range.end
        }
        if end > cursor { pieces.append(Piece(kind: .phone, start: cursor, end: end)) }
        self.pieces = pieces

        let phone = pieces.filter { $0.kind == .phone }.reduce(0) { $0 + $1.duration }
        self.untrackedBreakSeconds = min(max(0, untrackedBreakSeconds), phone)
    }

    var lockedSeconds: TimeInterval { total(.locked) }
    var phoneSeconds: TimeInterval { max(0, total(.phone) - untrackedBreakSeconds) }
    var breakSeconds: TimeInterval { total(.onBreak) + untrackedBreakSeconds }
    var duration: TimeInterval { end.timeIntervalSince(start) }

    private func total(_ kind: Kind) -> TimeInterval {
        pieces.filter { $0.kind == kind }.reduce(0) { $0 + $1.duration }
    }

    /// Sorts and joins ranges that overlap or touch.
    static func merge(_ ranges: [DateInterval]) -> [DateInterval] {
        var merged: [DateInterval] = []
        for range in ranges.sorted(by: { $0.start < $1.start }) {
            if let last = merged.last, range.start <= last.end {
                merged[merged.count - 1] = DateInterval(start: last.start, end: max(last.end, range.end))
            } else {
                merged.append(range)
            }
        }
        return merged
    }

    /// `ranges` with every part covered by `holes` taken out.
    static func subtract(_ ranges: [DateInterval], _ holes: [DateInterval]) -> [DateInterval] {
        ranges.flatMap { range -> [DateInterval] in
            var pieces = [range]
            for hole in holes {
                pieces = pieces.flatMap { piece -> [DateInterval] in
                    guard hole.end > piece.start, hole.start < piece.end else { return [piece] }
                    var left: [DateInterval] = []
                    if hole.start > piece.start { left.append(DateInterval(start: piece.start, end: hole.start)) }
                    if hole.end < piece.end { left.append(DateInterval(start: hole.end, end: piece.end)) }
                    return left
                }
            }
            return pieces
        }
    }
}

extension FinishedSession {
    var timeline: SessionTimeline {
        SessionTimeline(
            start: firstLockAt ?? startedAt,
            end: endedAt,
            locked: stretches.map { DateInterval(start: $0.start, end: max($0.start, $0.end)) },
            breaks: breaks
        )
    }
}
