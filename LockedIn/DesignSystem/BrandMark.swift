import SwiftUI

/// The Locked In mark: a padlock whose shackle is a progress ring that fills as you focus.
/// Drawn on a 100×100 grid that matches the app icon (docs/brand/icon.svg), scaled to fit and centred.
struct BrandMark: View {
    /// How much of the shackle is filled, 0...1. The app icon shows 0.64.
    var progress: Double = 0.64
    var track: Color = Palette.textTertiary
    var fill: Color = Palette.accent

    var body: some View {
        GeometryReader { proxy in
            let unit = min(proxy.size.width, proxy.size.height) / 100
            let stroke = StrokeStyle(lineWidth: 8 * unit, lineCap: .round)
            ZStack {
                ShackleShape(progress: 1).stroke(track, style: stroke)
                ShackleShape(progress: progress).stroke(fill, style: stroke)
                GridShape { path in
                    path.addRoundedRect(in: CGRect(x: 26, y: 46, width: 48, height: 34), cornerSize: CGSize(width: 9, height: 9), style: .continuous)
                }
                .fill(Palette.primary)
                GridShape { path in
                    path.addEllipse(in: CGRect(x: 45.8, y: 55.8, width: 8.4, height: 8.4))
                    path.addRoundedRect(in: CGRect(x: 48, y: 61, width: 4, height: 9), cornerSize: CGSize(width: 2, height: 2))
                }
                .fill(Palette.onPrimary)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement()
        .accessibilityLabel("Locked In")
    }
}

/// Maps the mark's 100×100 grid into the largest centred square of `rect`.
nonisolated private func gridTransform(in rect: CGRect) -> CGAffineTransform {
    let side = min(rect.width, rect.height)
    return CGAffineTransform(translationX: rect.midX - side / 2, y: rect.midY - side / 2)
        .scaledBy(x: side / 100, y: side / 100)
}

/// A shape drawn in grid units.
nonisolated private struct GridShape: Shape {
    let draw: @Sendable (inout Path) -> Void

    func path(in rect: CGRect) -> Path {
        var path = Path()
        draw(&path)
        return path.applying(gridTransform(in: rect))
    }
}

/// The shackle: up the left leg, over the top, down the right leg. Trimmed to `progress`.
nonisolated private struct ShackleShape: Shape {
    var progress: Double

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 35, y: 50))
        path.addLine(to: CGPoint(x: 35, y: 40))
        // In SwiftUI's y-down space, clockwise: false sweeps over the top.
        path.addArc(center: CGPoint(x: 50, y: 40), radius: 15, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
        path.addLine(to: CGPoint(x: 65, y: 50))
        return path.trimmedPath(from: 0, to: max(0, min(1, progress))).applying(gridTransform(in: rect))
    }
}

#Preview {
    BrandMark()
        .frame(width: 200, height: 200)
        .padding()
        .background(Palette.background)
}
