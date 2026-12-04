import SwiftUI

// MARK: - Card

extension View {
    /// The rounded dark surface used for every card in the app.
    func card(padding: CGFloat = 16) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.surface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Palette.stroke))
    }
}

struct SectionHeader: View {
    let title: String
    var trailing: String?

    var body: some View {
        HStack {
            Text(title.uppercased())
                .font(.caption.weight(.bold))
                .tracking(1.2)
                .foregroundStyle(Palette.textSecondary)
            Spacer()
            if let trailing {
                Text(trailing)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Palette.textTertiary)
            }
        }
    }
}

// MARK: - Progress ring

struct ProgressRing: View {
    var progress: Double
    var lineWidth: CGFloat = 16
    var tint: Color = Palette.accent

    var body: some View {
        ZStack {
            Circle()
                .stroke(Palette.track, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: min(max(progress, 0), 1))
                .stroke(tint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .animation(.spring(duration: 0.9), value: progress)
    }
}

// MARK: - Buttons

struct PrimaryButtonStyle: ButtonStyle {
    var tint: Color = Palette.primary
    var foreground: Color = Palette.onPrimary

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.title3.weight(.semibold))
            .foregroundStyle(foreground)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 18)
            .background(tint.opacity(configuration.isPressed ? 0.85 : 1), in: Capsule())
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(duration: 0.25), value: configuration.isPressed)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    var tint: Color = Palette.textPrimary

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(tint)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(Palette.surfaceRaised, in: Capsule())
            .overlay(Capsule().stroke(Palette.stroke))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(duration: 0.25), value: configuration.isPressed)
    }
}

// MARK: - Chips

struct Chip: View {
    let title: String
    var isSelected: Bool
    var tint: Color = Palette.primary
    /// A subject color shown as a dot before the title.
    var dot: Color?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                if let dot {
                    Circle().fill(dot).frame(width: 8, height: 8)
                }
                Text(title)
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(isSelected ? Palette.textPrimary : Palette.textSecondary)
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(isSelected ? tint.opacity(0.16) : Palette.surface, in: Capsule())
            .overlay(Capsule().stroke(isSelected ? tint : Palette.stroke, lineWidth: isSelected ? 1.5 : 1))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Stat tile

struct StatTile: View {
    let title: String
    let value: String
    let systemImage: String
    var tint: Color = Palette.accent

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label {
                Text(title)
            } icon: {
                Image(systemName: systemImage).foregroundStyle(tint)
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(Palette.textSecondary)
            .lineLimit(1)

            Text(value)
                .font(.title3.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(Palette.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .card(padding: 14)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Streak badge

struct StreakBadge: View {
    let days: Int

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "flame.fill")
                .foregroundStyle(days > 0 ? Palette.streak : Palette.textTertiary)
            Text("\(days)")
                .monospacedDigit()
        }
        .font(.subheadline.weight(.bold))
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(Palette.surface, in: Capsule())
        .overlay(Capsule().stroke(Palette.stroke))
        .accessibilityLabel("\(days) day streak")
    }
}

// MARK: - Timeline bar

/// A session drawn as a bar, start to end: green while locked in, amber while on the phone, blue on
/// a break. Each piece is labelled with its length when there's room, and the totals sit underneath.
struct TimelineBar: View {
    let timeline: SessionTimeline
    /// Off for small previews in lists: a thinner bar with no labels, times or totals.
    var showsDetails = true

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            bar
            if showsDetails {
                calloutRow
                HStack {
                    Text(timeline.start.formatted(date: .omitted, time: .shortened))
                    Spacer()
                    Text(timeline.end.formatted(date: .omitted, time: .shortened))
                }
                .font(.caption2.weight(.medium))
                .foregroundStyle(Palette.textTertiary)
                totals
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Session timeline")
        .accessibilityValue(spokenTotals)
    }

    private var bar: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: corner, style: .continuous).fill(Palette.track)
                ForEach(Array(timeline.pieces.enumerated()), id: \.offset) { _, piece in
                    let x = width * fraction(piece.start)
                    // A hairline gap between pieces keeps neighbours apart.
                    let w = max(2, width * (fraction(piece.end) - fraction(piece.start)) - 1.5)
                    ZStack {
                        Rectangle().fill(Self.color(piece.kind))
                        if showsDetails && fitsInside(piece, width: w) {
                            ViewThatFits(in: .horizontal) {
                                Text(DurationText.short(piece.duration))
                                    .font(.caption2.weight(.bold))
                                    .monospacedDigit()
                                    .foregroundStyle(Palette.onAccent)
                                    .lineLimit(1)
                                    .padding(.horizontal, 3)
                                Color.clear
                            }
                        }
                    }
                    .frame(width: w)
                    .offset(x: x)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
        }
        .frame(height: showsDetails ? 30 : 8)
    }

    private var corner: CGFloat { showsDetails ? 8 : 4 }

    // Pieces too narrow for their length get it written just under the bar instead, in their colour.

    private static let charWidth: CGFloat = 6.5

    private func labelWidth(_ piece: SessionTimeline.Piece) -> CGFloat {
        CGFloat(DurationText.short(piece.duration).count) * Self.charWidth + 6
    }

    private func pieceWidth(_ piece: SessionTimeline.Piece, in width: CGFloat) -> CGFloat {
        max(2, width * (fraction(piece.end) - fraction(piece.start)) - 1.5)
    }

    private func fitsInside(_ piece: SessionTimeline.Piece, width: CGFloat) -> Bool {
        width >= labelWidth(piece)
    }

    /// Labels for pieces of a minute or more that don't fit inside the bar, spaced so none overlap.
    private func callouts(width: CGFloat) -> [(piece: SessionTimeline.Piece, x: CGFloat)] {
        var result: [(SessionTimeline.Piece, CGFloat)] = []
        var lastEnd: CGFloat = -.infinity
        for piece in timeline.pieces where piece.duration >= 60 && !fitsInside(piece, width: pieceWidth(piece, in: width)) {
            let label = labelWidth(piece)
            let center = width * (fraction(piece.start) + fraction(piece.end)) / 2
            let x = min(max(center - label / 2, 0), max(0, width - label))
            guard x >= lastEnd + 4 else { continue }
            result.append((piece, x))
            lastEnd = x + label
        }
        return result
    }

    private var calloutRow: some View {
        GeometryReader { proxy in
            ZStack(alignment: .topLeading) {
                ForEach(Array(callouts(width: proxy.size.width).enumerated()), id: \.offset) { _, item in
                    Text(DurationText.short(item.piece.duration))
                        .font(.caption2.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(Self.color(item.piece.kind))
                        .fixedSize()
                        .frame(width: labelWidth(item.piece))
                        .offset(x: item.x)
                }
            }
        }
        .frame(height: 13)
        .padding(.top, -3)
    }

    private var totals: some View {
        HStack(spacing: 14) {
            total(.locked, "Locked in", timeline.lockedSeconds)
            total(.phone, "On phone", timeline.phoneSeconds)
            if timeline.breakSeconds >= 1 {
                total(.onBreak, "Break", timeline.breakSeconds)
            }
            Spacer(minLength: 0)
        }
    }

    private func total(_ kind: SessionTimeline.Kind, _ title: String, _ seconds: TimeInterval) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 5) {
                RoundedRectangle(cornerRadius: 2).fill(Self.color(kind)).frame(width: 9, height: 9)
                Text(title)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Palette.textSecondary)
            }
            Text(DurationText.short(seconds))
                .font(.subheadline.weight(.bold))
                .monospacedDigit()
        }
    }

    private var spokenTotals: String {
        var parts = ["Locked in \(DurationText.spoken(timeline.lockedSeconds))", "on your phone \(DurationText.spoken(timeline.phoneSeconds))"]
        if timeline.breakSeconds >= 1 { parts.append("on a break \(DurationText.spoken(timeline.breakSeconds))") }
        return parts.joined(separator: ", ")
    }

    static func color(_ kind: SessionTimeline.Kind) -> Color {
        switch kind {
        case .locked: Palette.accent
        case .phone: Palette.paused
        case .onBreak: Palette.onBreak
        }
    }

    private func fraction(_ date: Date) -> CGFloat {
        let total = timeline.duration
        guard total > 0 else { return 0 }
        return CGFloat(min(max(date.timeIntervalSince(timeline.start) / total, 0), 1))
    }
}

// MARK: - Haptics

extension View {
    /// Plays a haptic when `trigger` changes, if haptics are on in Settings.
    func haptic<T: Equatable>(_ feedback: SensoryFeedback, trigger: T, enabled: Bool) -> some View {
        sensoryFeedback(feedback, trigger: trigger) { _, _ in enabled }
    }
}
