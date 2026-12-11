import SwiftUI

/// A silent, deterministic menu vignette; it never opens the real game or save data.
struct HomeModePreview: View {
    let mode: HomeMode
    let isActive: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.displayScale) private var displayScale
    @Environment(\.scenePhase) private var scenePhase
    @State private var started = Date.now

    private static let loopDuration: Double = 24

    private var isPlaying: Bool { isActive && !reduceMotion && scenePhase == .active }

    var body: some View {
        Group {
            if isPlaying {
                TimelineView(.animation(minimumInterval: 1 / 24)) { timeline in
                    let elapsed = max(0, timeline.date.timeIntervalSince(started))
                    preview(at: elapsed.truncatingRemainder(dividingBy: Self.loopDuration), playing: true)
                }
            } else {
                preview(at: 4.2, playing: false)
            }
        }
        .onChange(of: isPlaying, initial: true) { _, running in
            if running { started = .now }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func preview(at phase: Double, playing: Bool) -> some View {
        Canvas { context, size in
            render(context, size: size, time: phase, playing: playing)
        }
    }

    private struct Tile {
        var x: Int
        var y: Int
        var color: Int
    }

    private enum Tint {
        static let classic = ArcadeSkin.color(0x26c6da)
        static let arcade = ArcadeSkin.color(0xffbd58)
        static let challenge = ArcadeSkin.color(0xf25354)
        static let versus = ArcadeSkin.color(0xb88cff)
    }

    private static let fill = [0x26c6da, 0x6486ff, 0xffa44b, 0xffd553, 0x63d98b, 0xcc7cf4, 0xff6786, 0x637582, 0xdf5b49, 0x845367, 0xc66a49, 0x674570].map(ArcadeSkin.color)
    private static let shine = [0xa0f2ff, 0xb4c6ff, 0xffd39b, 0xffefae, 0xb8f9bf, 0xedd0ff, 0xffbdc9, 0xc1d3df, 0xffd090, 0xd3a092, 0xffad68, 0x9c719c].map(ArcadeSkin.color)
    private static let bombMark: [UInt8] = [0b0000100, 0b0000010, 0b0011100, 0b0111110, 0b0111110, 0b0111110, 0b0011100]

    private static let classicPile: [Tile] = [
        .init(x: 0, y: 16, color: 5), .init(x: 0, y: 17, color: 5), .init(x: 1, y: 17, color: 5),
        .init(x: 0, y: 18, color: 5), .init(x: 1, y: 18, color: 3), .init(x: 2, y: 18, color: 2),
        .init(x: 7, y: 18, color: 1), .init(x: 8, y: 18, color: 1), .init(x: 9, y: 18, color: 4),
        .init(x: 9, y: 17, color: 4), .init(x: 8, y: 17, color: 4)
    ]
    private static let arcadePile: [Tile] = [
        .init(x: 0, y: 18, color: 2), .init(x: 1, y: 18, color: 2), .init(x: 2, y: 18, color: 4),
        .init(x: 3, y: 18, color: 4), .init(x: 0, y: 17, color: 2), .init(x: 1, y: 17, color: 2),
        .init(x: 6, y: 18, color: 6), .init(x: 7, y: 18, color: 6), .init(x: 8, y: 18, color: 1),
        .init(x: 9, y: 18, color: 1), .init(x: 6, y: 17, color: 6), .init(x: 8, y: 17, color: 1),
        .init(x: 9, y: 17, color: 1), .init(x: 9, y: 16, color: 5), .init(x: 8, y: 16, color: 5)
    ]
    private static let challengePile: [Tile] = (0..<10).flatMap { column in
        let heights = [9, 11, 7, 8, 0, 0, 0, 8, 11, 9]
        let colors = [11, 9, 11, 9, 0, 0, 0, 9, 11, 9]
        return (0..<heights[column]).compactMap { layer -> Tile? in
            if (column == 2 && layer == 3) || (column == 7 && layer == 4) { return nil }
            let isHot = (column == 1 && layer >= 8) || (column == 8 && layer >= 8)
                || (column == 3 && layer == 5) || (column == 7 && layer == 3)
            return Tile(x: column, y: 18 - layer, color: isHot ? 10 : colors[column])
        }
    }
    private static let opposingPile: [Tile] = (0..<10).flatMap { column in
        let heights = [1, 1, 2, 2, 3, 1, 2, 3, 2, 4]
        return (0..<heights[column]).map { layer in
            Tile(x: column, y: 19 - layer, color: (column + layer / 2 + 2) % 7)
        }
    }

    private func render(_ context: GraphicsContext, size: CGSize, time phase: Double, playing: Bool) {
        guard size.width > 0, size.height > 0 else { return }

        let time: Double
        // Start in motion, let the first clear play, then follow a second
        // placement and the next piece instead of holding a static end card.
        switch phase {
        case ..<6.1: time = 0.83 + phase * (1.69 / 6.1)
        case ..<7.7: time = 2.52 + (phase - 6.1)
        case ..<16.9: time = 4.12 + (phase - 7.7) * (3.5 / 9.2)
        default: time = 7.62 + (phase - 16.9) * (3.16 / 7.1)
        }

        let accent: Color = switch mode {
        case .classic: Tint.classic
        case .arcade: Tint.arcade
        case .challenge: Tint.challenge
        case .versus: Tint.versus
        }
        let backdrop = ArcadeSkin.color(0x161024)
        let bounds = CGRect(origin: .zero, size: size)
        context.fill(Path(bounds), with: .linearGradient(
            Gradient(colors: [ArcadeSkin.color(0x100c1a), backdrop, accent.opacity(0.18)]),
            startPoint: .zero, endPoint: CGPoint(x: size.width, y: size.height)))
        var backdropGrid = Path()
        let offset = (size.width.truncatingRemainder(dividingBy: 14)) / 2
        if size.height > 12 && size.width > 12 {
            for y in stride(from: CGFloat(10), to: size.height, by: 14) {
                for x in stride(from: offset + 7, to: size.width, by: 14) {
                    backdropGrid.addRect(CGRect(x: x, y: y, width: 1, height: 1))
                }
            }
        }
        context.fill(backdropGrid, with: .color(accent.opacity(0.14)))

        let paired = mode == .versus
        // Fill the card instead of floating a miniature board in the upper half.
        // Keep the pile and line clears in view by cropping a solo board from its top.
        let fit = paired ? min(size.width * 0.0435, size.height * 0.043) : size.width * 0.096
        let cell = max(1, (fit * displayScale).rounded(.down) / displayScale)
        let gap = cell * 1.5
        let total = cell * (paired ? 20 : 10) + (paired ? gap : 0)
        // Keep both 10×20 boards square, centered behind the card's action.
        // In a tall carousel card, bottom alignment left its entire upper half blank.
        let top = paired ? (size.height - cell * 20) * 0.36 : size.height * 0.99 - cell * 20
        let left = (size.width - total) / 2
        let fade = playing ? 0.35 + 0.65 * smooth(clamped((Self.loopDuration - phase) / 0.6)) : 1
        var drawing = context
        drawing.opacity = fade
        let board = CGRect(x: left, y: top, width: cell * 10, height: cell * 20)
        well(drawing, board: board, cell: cell, tint: accent)
        let gapStart = mode == .arcade ? 4 : mode == .challenge ? 5 : 3
        let pieceWidth = (mode == .arcade || mode == .challenge) ? 2 : 4
        drawLeft(drawing, board: board, cell: cell, tint: accent, time: time,
                 gapStart: gapStart, pieceWidth: pieceWidth)
        if paired {
            let rightBoard = board.offsetBy(dx: cell * 10 + gap, dy: 0)
            well(drawing, board: rightBoard, cell: cell, tint: Tint.classic)
            drawOpponent(drawing, board: rightBoard, cell: cell, time: time)
            drawAttack(drawing, left: board, right: rightBoard, cell: cell, time: time)
        } else if mode == .challenge {
            heat(drawing, board: board, cell: cell, phase: phase, playing: playing)
            objective(drawing, board: board, cell: cell, tint: accent, time: time)
        }
    }

    private func well(_ context: GraphicsContext, board: CGRect, cell: CGFloat, tint: Color) {
        let shadow = board.insetBy(dx: -cell * 0.65, dy: -cell * 0.65)
        context.fill(Path(roundedRect: shadow, cornerRadius: cell * 0.38),
                     with: .color(ArcadeSkin.color(0x0c0915).opacity(0.6)))
        context.fill(Path(board), with: .color(ArcadeSkin.color(0x110d20)))
        context.stroke(Path(board.insetBy(dx: -1, dy: -1)), with: .color(tint.opacity(0.32)), lineWidth: 1)
        var dots = Path()
        for y in 0..<20 {
            for x in 0..<10 {
                dots.addRect(CGRect(x: board.minX + (CGFloat(x) + 0.5) * cell,
                                    y: board.minY + (CGFloat(y) + 0.5) * cell,
                                    width: 1 / displayScale, height: 1 / displayScale))
            }
        }
        context.fill(dots, with: .color(tint.opacity(0.26)))

        let edge = min(cell * 0.76, 10)
        var marks = Path()
        for (x, y, dx, dy) in [(board.minX, board.minY, 1.0, 1.0),
                               (board.maxX, board.minY, -1.0, 1.0),
                               (board.minX, board.maxY, 1.0, -1.0),
                               (board.maxX, board.maxY, -1.0, -1.0)] {
            marks.move(to: CGPoint(x: x + edge * dx, y: y))
            marks.addLine(to: CGPoint(x: x, y: y))
            marks.addLine(to: CGPoint(x: x, y: y + edge * dy))
        }
        context.stroke(marks, with: .color(tint.opacity(0.75)), lineWidth: 1.25)
    }

    private func drawLeft(_ context: GraphicsContext, board: CGRect, cell: CGFloat,
                          tint: Color, time: Double, gapStart: Int, pieceWidth: Int) {
        var draw = context
        draw.clip(to: Path(board))
        let isLock = time >= 3.08
        let isCleared = time >= 3.67
        let drop = smooth(clamped((time - 3.67) / 0.28))
        let pile = switch mode {
        case .arcade: Self.arcadePile
        case .challenge: Self.challengePile
        default: Self.classicPile
        }
        let settledTint = mode == .challenge ? 0.82 : 0.86
        for tile in pile {
            if mode == .arcade && time >= 3.48 && tile.x <= 4 && tile.y >= 17 { continue }
            self.tile(draw, board: board, cell: cell, x: CGFloat(tile.x), y: CGFloat(tile.y) + drop,
                      color: tile.color, opacity: settledTint)
        }
        if !isCleared {
            for x in 0..<10 {
                let inGap = (gapStart..<(gapStart + pieceWidth)).contains(x)
                guard !inGap || isLock else { continue }
                let color = mode == .arcade && x == 2 ? 8
                    : inGap ? (pieceWidth == 2 ? 3 : 0)
                    : mode == .challenge ? (x.isMultiple(of: 3) ? 10 : 9) : (x / 2 + 2) % 7
                let wipe = clamped((time - 3.24) / 0.43) * 5.2
                if wipe > abs(CGFloat(x) - 4.5) { continue }
                self.tile(draw, board: board, cell: cell, x: CGFloat(x), y: 19, color: color,
                          opacity: time >= 3.24 ? 0.98 : inGap ? 1 : 0.84)
            }
        }
        if !isLock {
            drawPiece(draw, board: board, cell: cell, time: time, goal: gapStart, width: pieceWidth)
        } else if pieceWidth == 2 {
            let surviving = mode == .arcade && time >= 3.48 ? Array((gapStart..<(gapStart + pieceWidth)).dropFirst()) : Array(gapStart..<(gapStart + pieceWidth))
            for x in surviving {
                tile(draw, board: board, cell: cell, x: CGFloat(x), y: 18 + drop, color: 3, opacity: 0.96)
            }
        }
        if time >= 3.2 && time <= 3.92 {
            lineClear(draw, board: board, cell: cell, time: time, tint: tint)
            if mode == .arcade && time >= 3.42 {
                blast(draw, board: board, cell: cell, progress: (time - 3.42) / 0.5)
            }
        }
        if time > 4.06 {
            let targetX: CGFloat = mode == .arcade ? 3 : 4
            let travel = clamped((time - 4.32) / 1.16)
            let x = 5 + ((targetX - 5) * travel).rounded(.awayFromZero)
            let approach = min(12, max(0, floor((time - 4.06) * 4.0)))
            let drop = smooth(clamped((time - 7.06) / 0.48))
            let targetY: CGFloat = mode == .classic || mode == .versus ? 18 : 17
            let y = drop >= 1 ? targetY : approach + drop * (targetY - approach)
            let shape = time < 5.12 ? [(0, 0), (0, 1), (1, 1), (0, 2)] : [(1, 0), (0, 1), (1, 1), (2, 1)]
            piece(draw, board: board, cell: cell, x: x, y: y, shape: shape, color: mode == .challenge ? 0 : 5)
        }
        if time >= 8.12 {
            let y = min(13, floor((time - 8.12) * 4.45))
            let x: CGFloat = mode == .challenge ? 4 : time >= 9.9 ? 6 : time >= 9.32 ? 5 : 4
            let shape = time < 9.08 ? [(0, 0), (0, 1), (1, 1), (1, 2)] : [(1, 0), (2, 0), (0, 1), (1, 1)]
            piece(draw, board: board, cell: cell, x: x, y: y, shape: shape, color: mode == .arcade ? 2 : 4)
        }
    }

    private func drawPiece(_ context: GraphicsContext, board: CGRect, cell: CGFloat,
                           time: Double, goal: Int, width: Int) {
        let square = width == 2
        let turned = square || time >= 0.95
        let startX = mode == .challenge ? 4 : square ? 2 : 5
        let slide = clamped((time - 0.49) / 0.99)
        let x = CGFloat(startX) + ((CGFloat(goal - startX) * slide).rounded(.towardZero))
        let destination: CGFloat = square ? 18 : 19
        let approach = min(9, 1 + floor(time * 3.85))
        let hardDrop = clamped((time - 2.52) / 0.56)
        let y = hardDrop <= 0 ? approach : approach + (destination - approach) * hardDrop * hardDrop
        let blocks: [(Int, Int)] = square ? [(0, 0), (1, 0), (0, 1), (1, 1)] :
            turned ? [(0, 0), (1, 0), (2, 0), (3, 0)] : [(0, 0), (0, 1), (0, 2), (0, 3)]
        let tint = square ? Self.shine[3] : Self.shine[0]
        if hardDrop >= 0.12 && hardDrop < 1 {
            for (column, _) in blocks where square || column > 0 {
                let streakX = board.minX + (x + CGFloat(column) + 0.5) * cell
                let streakY = board.minY + y * cell
                let tail = cell * (0.7 + hardDrop * 1.7)
                context.fill(Path(CGRect(x: streakX, y: streakY - tail, width: max(1, cell * 0.06), height: tail)),
                             with: .color(tint.opacity(0.33)))
                if square { break }
            }
        }
        piece(context, board: board, cell: cell, x: x, y: y, shape: blocks, color: square ? 3 : 0)
    }

    private func drawOpponent(_ context: GraphicsContext, board: CGRect, cell: CGFloat, time: Double) {
        var draw = context
        draw.clip(to: Path(board))
        let arrival = smooth(clamped((time - 3.79) / 0.27))
        for t in Self.opposingPile {
            tile(draw, board: board, cell: cell, x: CGFloat(t.x), y: CGFloat(t.y) - arrival,
                 color: t.color, opacity: 0.78)
        }
        if arrival > 0 {
            for x in 0..<10 {
                tile(draw, board: board, cell: cell, x: CGFloat(x), y: 20 - arrival, color: 7, opacity: 0.96)
            }
        }
        let y = min(14, 1 + floor(time * 2.55))
        let x: CGFloat = time > 1.4 ? 2 : time > 0.66 ? 3 : 4
        let shape = time > 1.76 ? [(0, 0), (0, 1), (1, 1), (0, 2)] : [(1, 0), (0, 1), (1, 1), (2, 1)]
        piece(draw, board: board, cell: cell, x: x, y: y, shape: shape, color: 5)
        if time > 5.85 {
            let nextY = min(13, floor((time - 5.85) * 3.1))
            let nextX: CGFloat = time > 8.9 ? 6 : 5
            piece(draw, board: board, cell: cell, x: nextX, y: nextY,
                  shape: [(0, 0), (1, 0), (0, 1), (1, 1)], color: 3)
        }
    }

    private func heat(_ context: GraphicsContext, board: CGRect, cell: CGFloat, phase: Double, playing: Bool) {
        let clusters: [(CGFloat, CGFloat)] = [(1.4, 8), (8.65, 8), (7.25, 13.5)]
        let gold = ArcadeSkin.color(0xffb366)
        for (i, cluster) in clusters.enumerated() {
            let ox = board.minX + cluster.0 * cell
            let oy = board.minY + cluster.1 * cell
            let haze = CGRect(x: ox - cell * 1.1, y: oy - cell * 1.25,
                              width: cell * 2.2, height: cell * 2.4)
            context.fill(Path(ellipseIn: haze), with: .radialGradient(
                Gradient(colors: [Tint.challenge.opacity(i == 2 ? 0.13 : 0.20), .clear]),
                center: CGPoint(x: ox, y: oy), startRadius: cell * 0.1, endRadius: cell * 1.12))
            for n in 0..<(i == 2 ? 3 : 5) {
                let offset = 0.18 + Double(n) * 0.19
                let advance = playing ? phase * (0.24 + Double(i) * 0.021) : 0
                let drift = CGFloat((offset + advance).truncatingRemainder(dividingBy: 1))
                let lane = CGFloat((n * 7) % 8) * 0.28 - 0.85
                let sway = (n.isMultiple(of: 2) ? drift : -drift) * 0.36
                let x = ox + (lane + sway) * cell
                let y = oy - (0.10 + 1.85 * drift) * cell
                let size = cell * (n == 0 ? 0.22 : 0.12)
                let glow = Double(sin(drift * .pi))
                context.fill(Path(snappedRect(x, y, size)), with: .color(
                    (n.isMultiple(of: 3) ? gold : Tint.challenge).opacity(0.67 * glow)))
            }
        }
    }

    private func objective(_ context: GraphicsContext, board: CGRect, cell: CGFloat, tint: Color, time: Double) {
        let width = cell * 1.6
        for index in 0..<3 {
            let x = board.midX + (CGFloat(index) - 1) * width - width * 0.35
            let y = board.minY - cell * 0.53
            let rect = CGRect(x: x, y: y, width: width * 0.7, height: max(1.5, cell * 0.12))
            context.fill(Path(rect), with: .color(tint.opacity((time >= 3.67 && index == 0) ? 0.95 : 0.24)))
        }
    }

    private func lineClear(_ context: GraphicsContext, board: CGRect, cell: CGFloat, time: Double, tint: Color) {
        let f = clamped((time - 3.22) / 0.66)
        let rect = CGRect(x: board.midX - cell * 5 * f, y: board.maxY - cell * 0.56,
                          width: cell * 10 * f, height: max(1, cell * 0.47 * (1 - f)))
        context.fill(Path(rect), with: .color(tint.opacity(0.52 * (1 - f))))
        var bits = Path()
        for n in 0..<24 {
            let sign: CGFloat = n.isMultiple(of: 2) ? 1 : -1
            let x = board.midX + sign * cell * f * (1 + CGFloat((n * 7) % 13) * 0.39)
            let y = board.maxY - cell * (0.56 + f * CGFloat((n * 9) % 8) * 0.28)
            let d = max(1, cell * CGFloat(n.isMultiple(of: 5) ? 0.20 : 0.09) * (1 - f * 0.54))
            bits.addRect(snappedRect(x, y, d))
        }
        context.fill(bits, with: .color(tint.opacity(0.86 * (1 - f))))
    }

    private func blast(_ context: GraphicsContext, board: CGRect, cell: CGFloat, progress: Double) {
        let f = clamped(progress)
        let ox = board.minX + cell * 2.52
        let oy = board.maxY - cell * 0.46
        var sparks = Path()
        var embers = Path()
        for n in 0..<28 {
            let x = ox + (CGFloat((n * 19) % 29) / 14 - 1) * cell * f * 4.8
            let y = oy - (0.19 + CGFloat((n * 11) % 31) / 13) * cell * f * 2.3 + cell * f * f * 0.91
            let d = max(1, cell * (n.isMultiple(of: 4) ? 0.29 : 0.13) * (1 - f * 0.63))
            if n.isMultiple(of: 2) { sparks.addRect(snappedRect(x, y, d)) }
            else { embers.addRect(snappedRect(x, y, d)) }
        }
        context.fill(embers, with: .color(ArcadeSkin.color(0xff792d).opacity(0.82 * (1 - f))))
        context.fill(sparks, with: .color(ArcadeSkin.color(0xffdb75).opacity(0.95 * (1 - f))))
    }

    private func drawAttack(_ context: GraphicsContext, left: CGRect, right: CGRect, cell: CGFloat, time: Double) {
        guard time >= 3.43 && time <= 4.05 else { return }
        let f = smooth(clamped((time - 3.43) / 0.57))
        let cx = left.maxX - cell * 0.4 + (right.minX - left.maxX + cell * 0.8) * f
        let cy = left.maxY - cell * (1.45 + 2.2 * sin(f * .pi))
        let opacity = max(0, 1 - abs(2 * f - 1) * 0.72)
        var squares = Path()
        for n in 0..<4 {
            let d = cell * (n == 0 ? 0.29 : 0.12)
            squares.addRect(snappedRect(cx - CGFloat(n) * cell * 0.27, cy + CGFloat(n % 2) * cell * 0.17, d))
        }
        context.fill(squares, with: .color(Tint.versus.opacity(opacity)))
    }

    private func piece(_ context: GraphicsContext, board: CGRect, cell: CGFloat,
                       x: CGFloat, y: CGFloat, shape: [(Int, Int)], color: Int) {
        for (dx, dy) in shape {
            tile(context, board: board, cell: cell, x: x + CGFloat(dx), y: y + CGFloat(dy), color: color, opacity: 1)
        }
    }

    private func tile(_ context: GraphicsContext, board: CGRect, cell: CGFloat,
                      x: CGFloat, y: CGFloat, color: Int, opacity: Double) {
        var draw = context
        draw.opacity *= opacity
        let rect = CGRect(x: board.minX + x * cell, y: board.minY + y * cell, width: cell, height: cell)
        PixelBlockSprite.draw(draw, in: rect, fill: Self.fill[color], shine: Self.shine[color],
                              mark: color == 8 ? Self.bombMark : nil, scale: displayScale)
    }

    private func clamped(_ x: Double) -> CGFloat { CGFloat(min(1, max(0, x))) }
    private func smooth(_ x: CGFloat) -> CGFloat { x * x * (3 - 2 * x) }

    private func snappedRect(_ x: CGFloat, _ y: CGFloat, _ size: CGFloat) -> CGRect {
        let scale = displayScale
        let pixel = max(1, (size * scale).rounded()) / scale
        return CGRect(x: (x * scale).rounded() / scale, y: (y * scale).rounded() / scale,
                      width: pixel, height: pixel)
    }
}
