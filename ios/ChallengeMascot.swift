import SwiftUI

enum ChallengeMascotMood: Equatable {
    case idle, placing, clear, danger, victory, defeat
}

/// A tiny CRT-headed cabinet attendant. All marks snap to a 22×25 pixel grid.
struct ChallengeMascot: View {
    let mood: ChallengeMascotMood
    let tint: Color

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var moodStart: Date = .now

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 16, paused: reduceMotion)) { timeline in
            Canvas { context, size in
                let t = max(0, timeline.date.timeIntervalSince(moodStart))
                let pitch = min(size.width / 22, size.height / 25)
                guard pitch > 0 else { return }
                let ox = ((size.width - pitch * 22) / 2).rounded(.down)
                let oy = ((size.height - pitch * 25) / 2).rounded(.down)
                var sprite = context
                sprite.translateBy(x: ox, y: oy)
                sprite.scaleBy(x: pitch, y: pitch)
                paint(sprite, time: t, animated: !reduceMotion)
            }
        }
        .aspectRatio(22.0 / 25.0, contentMode: .fit)
        .onChange(of: mood) { _, _ in moodStart = .now }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func paint(_ canvas: GraphicsContext, time: Double, animated: Bool) {
        let dark = Color(red: 0.08, green: 0.08, blue: 0.12)
        let slate = Color(red: 0.20, green: 0.22, blue: 0.28)
        let ash = Color(red: 0.38, green: 0.39, blue: 0.44)
        let cream = Color(red: 0.78, green: 0.77, blue: 0.70)
        let white = Color(red: 0.95, green: 0.89, blue: 0.74)
        let red = Color(red: 1, green: 0.47, blue: 0.36)
        let ink = mood == .danger ? red : tint
        let t = animated ? time : 0
        let bounce: Int
        switch mood {
        case .idle: bounce = animated && Int(t * 2).isMultiple(of: 4) ? -1 : 0
        case .placing: bounce = animated && t > 0.045 && t < 0.20 ? -1 : 0
        case .clear: bounce = animated && t > 0.06 && t < 0.27 ? -2 : 0
        case .victory: bounce = animated && Int(min(t, 2.4) * 5).isMultiple(of: 2) && t < 2.4 ? -2 : 0
        case .danger: bounce = 0
        case .defeat: bounce = 1
        }
        let shake = mood == .danger && animated && Int(t * 5) % 5 == 1 ? 1 : 0
        dot(canvas, 4, 22, 14, 1, dark.opacity(0.70))
        dot(canvas, 6, 23, 10, 1, dark.opacity(0.42))

        var g = canvas
        g.translateBy(x: CGFloat(shake), y: CGFloat(bounce))

        // Base and legs.
        dot(g, 7, 16, 8, 5, dark)
        dot(g, 8, 16, 6, 4, slate)
        dot(g, 9, 17, 4, 1, ash)
        dot(g, 10, 18, 2, 1, tint)
        dot(g, 7, 20, 3, 2, dark)
        dot(g, 12, 20, 3, 2, dark)
        dot(g, 8, 20, 2, 1, cream)
        dot(g, 12, 20, 2, 1, cream)

        // Boxy arms change poses without changing the footprint of the HUD.
        switch mood {
        case .clear, .victory:
            dot(g, 4, 14, 2, 4, dark)
            dot(g, 4, 13, 2, 2, white)
            dot(g, 16, 14, 2, 4, dark)
            dot(g, 16, 13, 2, 2, white)
            dot(g, 5, 15, 2, 1, ash)
            dot(g, 15, 15, 2, 1, ash)
        default:
            dot(g, 5, 16, 2, 3, dark)
            dot(g, 15, 16, 2, 3, dark)
            dot(g, 5, 17, 2, 1, ash)
            dot(g, 15, 17, 2, 1, ash)
        }

        // Antenna, silhouette, and handheld-console bevel.
        if mood == .defeat {
            dot(g, 11, 4, 1, 2, ash)
            dot(g, 12, 4, 2, 1, ash)
        } else {
            dot(g, 10, 3, 1, 3, cream)
            dot(g, 9, 2, 2, 1, ink)
        }
        dot(g, 6, 6, 10, 11, dark)
        dot(g, 5, 7, 12, 8, dark)
        dot(g, 7, 6, 8, 9, cream)
        dot(g, 6, 7, 10, 8, cream)
        dot(g, 7, 7, 8, 1, white)
        dot(g, 7, 15, 8, 1, ash)
        dot(g, 4, 10, 2, 3, slate)
        dot(g, 16, 10, 2, 3, slate)
        dot(g, 4, 10, 1, 1, ink)
        dot(g, 17, 10, 1, 1, ink)
        dot(g, 7, 8, 8, 6, dark)
        dot(g, 8, 9, 6, 4, ink.opacity(0.12))
        dot(g, 8, 9, 6, 1, ink.opacity(0.18))

        // A five-pixel LED expression reads even at the smallest width.
        switch mood {
        case .idle, .placing:
            let blink = animated && t.truncatingRemainder(dividingBy: 3.7) > 3.5
            dot(g, 8, 10, 1, blink ? 1 : 2, ink)
            dot(g, 13, 10, 1, blink ? 1 : 2, ink)
            dot(g, 10, 12, 2, 1, ink.opacity(0.75))
        case .clear, .victory:
            dot(g, 8, 10, 1, 1, ink)
            dot(g, 9, 9, 1, 1, ink)
            dot(g, 12, 9, 1, 1, ink)
            dot(g, 13, 10, 1, 1, ink)
            dot(g, 10, 11, 2, 2, white)
        case .danger:
            dot(g, 8, 9, 1, 3, ink)
            dot(g, 13, 9, 1, 3, ink)
            dot(g, 10, 12, 2, 1, ink)
        case .defeat:
            dot(g, 8, 11, 2, 1, ink.opacity(0.65))
            dot(g, 12, 11, 2, 1, ink.opacity(0.65))
            dot(g, 10, 12, 2, 1, ash)
        }

        if mood == .clear || mood == .victory {
            let offset = animated ? Int(t * 4) % 3 : 0
            spark(canvas, 3, 8 - offset, ink)
            spark(canvas, 18, 6 + offset, white)
            if mood == .victory { dot(canvas, 18, 16 - offset, 2, 1, ink) }
        } else if mood == .danger {
            let offset = animated ? Int(t * 5) % 4 : 0
            dot(canvas, 19, 10 + offset, 1, 2, Color.cyan.opacity(0.9))
            dot(canvas, 18, 11 + offset, 1, 1, Color.cyan.opacity(0.66))
        }
    }

    private func spark(_ g: GraphicsContext, _ x: Int, _ y: Int, _ color: Color) {
        dot(g, x - 1, y, 3, 1, color)
        dot(g, x, y - 1, 1, 3, color)
    }

    private func dot(_ g: GraphicsContext, _ x: Int, _ y: Int, _ w: Int, _ h: Int, _ color: Color) {
        g.fill(Path(CGRect(x: x, y: y, width: w, height: h)), with: .color(color))
    }
}
