import SwiftUI

/// Board-sized overlay. Coordinates refer to centers of the ten by twenty cells.
struct ShopBombFlight: View {
    let target: [Int]
    let start: Date
    let duration: TimeInterval

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { timeline in
            Canvas { canvas, size in
                let elapsed = timeline.date.timeIntervalSince(start)
                guard target.count >= 2, (0..<10).contains(target[0]), (0..<20).contains(target[1]),
                      duration > 0, elapsed < duration, !reduceMotion else { return }
                let progress = CGFloat(max(0, elapsed) / duration)
                let cell = min(size.width / 10, size.height / 20)
                guard cell > 0 else { return }
                let insetX = (size.width - cell * 10) / 2
                let insetY = (size.height - cell * 20) / 2
                let origin = CGPoint(x: insetX + 5 * cell, y: insetY + 0.6 * cell)
                let end = CGPoint(x: insetX + (CGFloat(target[0]) + 0.5) * cell,
                                  y: insetY + (CGFloat(target[1]) + 0.5) * cell)
                let point = path(from: origin, to: end, progress: progress, cell: cell)
                let unit = max(1, (cell / 14 * displayScale).rounded()) / displayScale
                let turn = (progress * 12).rounded() * .pi / 4
                let spin = (cos(turn), sin(turn))
                if progress > 0.14 {
                    for index in 1...3 {
                        let trail = path(from: origin, to: end,
                                         progress: max(0, progress - CGFloat(index) * 0.09), cell: cell)
                        ShopPixels.fill(canvas, x: trail.x - unit, y: trail.y - unit,
                                        width: unit * 2, height: unit * 2,
                                        color: ArcadeSkin.color(0xfeae61).opacity(0.55 / Double(index)))
                    }
                }
                let sprite = [
                    "......h..",
                    ".....hs..",
                    "....ss...",
                    "..ddd....",
                    ".dlmmd...",
                    "dlmmmbd..",
                    "dmmmmbd..",
                    "dbbbbd...",
                    ".dddd....",
                ]
                let palette: [Character: Color] = [
                    "h": ArcadeSkin.color(0xffec9c), "s": ArcadeSkin.color(0xfd9453),
                    "d": ArcadeSkin.color(0x161521), "l": ArcadeSkin.color(0xd4d6ea),
                    "m": ArcadeSkin.color(0x6f6685), "b": ArcadeSkin.color(0x3b324f),
                ]
                for (y, row) in sprite.enumerated() {
                    for (x, mark) in row.enumerated() {
                        guard let color = palette[mark] else { continue }
                        let dx = CGFloat(x - 4), dy = CGFloat(y - 4)
                        let px = point.x + (dx * spin.0 - dy * spin.1).rounded() * unit
                        let py = point.y + (dx * spin.1 + dy * spin.0).rounded() * unit
                        ShopPixels.fill(canvas, x: (px * displayScale).rounded() / displayScale,
                                        y: (py * displayScale).rounded() / displayScale,
                                        width: unit, height: unit, color: color)
                    }
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func path(from: CGPoint, to: CGPoint, progress: CGFloat, cell: CGFloat) -> CGPoint {
        let curve = sin(.pi * progress)
        let side: CGFloat = to.x < from.x ? 1 : -1
        return CGPoint(x: from.x + (to.x - from.x) * progress + side * 0.6 * cell * curve,
                       y: from.y + (to.y - from.y) * progress - 0.65 * cell * curve)
    }
}

/// Scales with its parent cell without softening the coin's silhouette.
struct CoinTileMark: View {
    var lcd = false

    var body: some View {
        Canvas { context, size in
            let pixel = min(size.width, size.height) / (lcd ? 8.5 : 12)
            guard pixel > 0 else { return }
            var grid = context
            grid.translateBy(x: size.width / 2 - 3.5 * pixel, y: size.height / 2 - 3.5 * pixel)
            grid.scaleBy(x: pixel, y: pixel)
            ShopPixels.draw(grid, rows: [
                "..ddd..",
                ".dhfgd.",
                "dhfgfgd",
                "dhfgfgd",
                "dfgfgsd",
                ".dsssd.",
                "..ddd..",
            ], colors: [
                "d": ArcadeSkin.color(lcd ? 0x172018 : 0x533640), "h": ArcadeSkin.color(lcd ? 0xfff9c6 : 0xfff1ab),
                "f": ArcadeSkin.color(0xffd667), "g": ArcadeSkin.color(0xeaa948),
                "s": ArcadeSkin.color(0xbb703d),
            ])
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

struct ShopCompanion: View {
    let kind: String
    let mood: ChallengeMascotMood
    let tint: Color

    var body: some View {
        if kind == "cat" || kind == "slime" {
            Canvas { context, size in
                let pixel = min(size.width / 22, size.height / 25)
                guard pixel > 0 else { return }
                var grid = context
                grid.translateBy(x: (size.width - 22 * pixel) / 2,
                                 y: (size.height - 25 * pixel) / 2)
                grid.scaleBy(x: pixel, y: pixel)
                ShopPixels.block(grid, 4, 22, 14, 1, ArcadeSkin.color(0x15141f))
                ShopPixels.block(grid, 6, 23, 10, 1, ArcadeSkin.color(0x242031))
                grid.translateBy(x: 2, y: mood == .defeat ? 5 : 4)
                if kind == "cat" {
                    ShopPixels.draw(grid, rows: Self.cat, colors: [
                        "d": ArcadeSkin.color(0x1d1725), "m": ArcadeSkin.color(0xe4a76b),
                        "l": ArcadeSkin.color(0xffd4a4), "p": ArcadeSkin.color(0xe98491),
                        "s": ArcadeSkin.color(0x976079), "t": tint,
                    ])
                    face(grid, left: 6, right: 11, y: 8, ink: ArcadeSkin.color(0x372634))
                } else {
                    ShopPixels.draw(grid, rows: Self.slime, colors: [
                        "d": ArcadeSkin.color(0x162834), "m": ArcadeSkin.color(0x62b994),
                        "l": ArcadeSkin.color(0xa5dac3), "p": ArcadeSkin.color(0xe7fff3),
                        "s": ArcadeSkin.color(0x387b78), "t": tint,
                    ])
                    face(grid, left: 6, right: 11, y: 10, ink: ArcadeSkin.color(0x193743))
                }
                if mood == .clear || mood == .victory {
                    ShopPixels.block(grid, 2, 3, 3, 1, tint)
                    ShopPixels.block(grid, 3, 2, 1, 3, tint)
                    ShopPixels.block(grid, 14, 2, 3, 1, tint)
                    ShopPixels.block(grid, 15, 1, 1, 3, tint)
                } else if mood == .danger {
                    ShopPixels.block(grid, 16, 6, 1, 3, ArcadeSkin.color(0x8bd9f0))
                }
            }
            .aspectRatio(22.0 / 25.0, contentMode: .fit)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        } else {
            ChallengeMascot(mood: mood, tint: tint)
        }
    }

    private func face(_ grid: GraphicsContext, left: Int, right: Int, y: Int, ink: Color) {
        let smile = mood == .clear || mood == .victory
        let sad = mood == .defeat
        let height = mood == .danger ? 3 : 2
        ShopPixels.block(grid, left, y, smile || sad ? 2 : 1, smile || sad ? 1 : height, ink)
        ShopPixels.block(grid, right, y, smile || sad ? 2 : 1, smile || sad ? 1 : height, ink)
        ShopPixels.block(grid, 8, y + 3, 2, smile ? 2 : 1, ink)
    }

    private static let cat = [
        "..................", "..................", "...dd.......dd....", "...dpd.....dpd....",
        "...dpdddddddpd....", "...dlllllllmmd....", "..dllmmmmmmlmmd...", "..dlmmmmmmmmmd....",
        "..dllmmmmmmmmmd...", "..dlmmmmmmmmmd....", "...dlmmmmmmmd.....", "....dddddddd......",
        ".....dttttd...dd..", "....dlmmmmddddmd..", "....dmmmmmmmmmd...", ".....ddddddddd....",
        ".....dd...dd......",
    ]

    private static let slime = [
        "..................", "..................", "..................", "..................",
        "..................", "......dddddd......", "....ddlllllldd....", "...dllpllllmmmd...",
        "..dlplllllmmmmd...", "..dllmmmmmmmmmmd..", ".dllmmmmmmmmmmmd..", ".dlmmmmmmmmmmmmd..",
        ".dmmmmmmmmmmmmsd..", ".dmmmmmmmmmmmssd..", "..dsssssssssssd...", "...ddddddddddd....",
        "..................",
    ]
}

private enum ShopPixels {
    static func fill(_ g: GraphicsContext, x: CGFloat, y: CGFloat,
                     width: CGFloat, height: CGFloat, color: Color) {
        g.fill(Path(CGRect(x: x, y: y, width: width, height: height)), with: .color(color))
    }

    static func block(_ g: GraphicsContext, _ x: Int, _ y: Int, _ width: Int, _ height: Int, _ color: Color) {
        fill(g, x: CGFloat(x), y: CGFloat(y), width: CGFloat(width), height: CGFloat(height), color: color)
    }

    static func draw(_ g: GraphicsContext, rows: [String], colors: [Character: Color]) {
        for (y, row) in rows.enumerated() {
            for (x, mark) in row.enumerated() {
                if let color = colors[mark] { block(g, x, y, 1, 1, color) }
            }
        }
    }
}

struct CoinPickupFlash: Identifiable {
    let id = UUID()
    let cell: Int
    let start: Date
    static let duration: TimeInterval = 0.48
}

struct CoinPickupLayer: View {
    let flashes: [CoinPickupFlash]
    let cell: CGFloat
    let reduceMotion: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60)) { timeline in
            ZStack {
                ForEach(flashes) { flash in
                    let elapsed = timeline.date.timeIntervalSince(flash.start)
                    if elapsed >= 0 && elapsed < CoinPickupFlash.duration {
                        mark(for: flash.cell, phase: CGFloat(elapsed / CoinPickupFlash.duration))
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func mark(for index: Int, phase: CGFloat) -> some View {
        let ease = 1 - pow(1 - phase, 3)
        let x = (CGFloat(index % 10) + 0.5) * cell
        let y = (CGFloat(index / 10) + 0.5) * cell
        let fade = min(1, (1 - phase) * 2.25)
        let thickness = reduceMotion ? 1 : max(0.21, abs(cos(phase * .pi * 2.6)))
        let rise = reduceMotion ? 0 : cell * 1.18 * ease
        return ZStack {
            CoinTileMark()
                .frame(width: cell * 1.40, height: cell * 1.40)
                .scaleEffect(x: thickness, y: 1)
                .rotationEffect(.degrees(reduceMotion ? 0 : Double(sin(phase * .pi * 4) * 12)))
                .shadow(color: ArcadeSkin.amber.opacity(0.68), radius: cell * 0.13)
                .position(x: x, y: y - rise)
            if !reduceMotion {
                ForEach(0..<6) { spark in
                    let angle = CGFloat(spark) * .pi / 3 + 0.36
                    let step = cell * (0.23 + ease * (spark.isMultiple(of: 2) ? 0.77 : 0.54))
                    let size = max(1, cell * (0.09 - 0.06 * phase))
                    Rectangle()
                        .fill(spark.isMultiple(of: 2) ? ArcadeSkin.color(0xffefac) : ArcadeSkin.amber)
                        .frame(width: size, height: size)
                        .position(x: (x + cos(angle) * step).rounded(),
                                  y: (y + sin(angle) * step - rise * 0.56).rounded())
                }
            }
        }
        .opacity(fade)
    }
}
