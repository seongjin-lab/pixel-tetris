import SwiftUI

/// A three-beat sprite effect: ignition, broken shock ring, then falling chips.
/// Every visible mark is a solid pixel; no blur, antialiasing or full-board flash.
enum PixelBlast {
    static let duration: TimeInterval = 0.44

    // Radius two tiles reaches 2.5 cells from the bomb cell's center.
    private static let outerRadius: CGFloat = 2.5
    private static let cornerBevel: CGFloat = 0.18
    private static let ringStart: CGFloat = 0.022
    private static let ringTravel: CGFloat = 0.227
    private static let initialReach: CGFloat = 0.24

    private static let cream = 0xfff2b0
    private static let gold = 0xffcb68
    private static let orange = 0xf08a49
    private static let copper = 0xb74c47
    private static let soot = 0x614050
    private static let darkSoot = 0x453146

    private static let tileColors = [
        0x26c6da, 0x6486ff, 0xffa44b, 0xffd553, 0x63d98b, 0xcc7cf4, 0xff6786,
        0xd0dff0, 0xde7760, 0x95b351, 0xdf5b49, 0xab6c34, 0x69758d, 0x424a61
    ]

    static func draw(_ context: GraphicsContext, cell: CGFloat, cells: [[Int]],
                     center: [Int]?, debris: [[Int]], elapsed: TimeInterval, displayScale: CGFloat) {
        guard cell > 0, elapsed >= 0, elapsed < duration else { return }
        guard let origin = center.flatMap({ coord($0) }) ?? average(cells.compactMap({ coord($0) })) else { return }
        // A scene pixel is about 1/16 of a board cell, always an integral device pixel.
        let scale = max(1, displayScale)
        let pixel = max(1, (cell / 16 * scale).rounded()) / scale
        let scene = Scene(context: context, unit: pixel, scale: scale)
        let ox = (origin.x + 0.5) * cell
        let oy = (origin.y + 0.5) * cell
        let time = CGFloat(elapsed)
        let seed = (Int(origin.x) &* 3919) ^ (Int(origin.y) &* 9473)

        drawDust(scene, seed: seed, x: ox, y: oy, cell: cell, time: time)
        drawRing(scene, seed: seed, x: ox, y: oy, cell: cell, time: time)
        drawCore(scene, x: ox, y: oy, cell: cell, time: time)
        drawChips(scene, debris: debris, origin: origin, cell: cell, time: time)
        drawEmbers(scene, seed: seed, x: ox, y: oy, cell: cell, time: time)
    }

    private static func drawCore(_ scene: Scene, x: CGFloat, y: CGFloat, cell: CGFloat, time: CGFloat) {
        guard time < 0.119 else { return }
        // Brief white-hot core, with an uneven cross and orange tips rather than a round gradient.
        let stage = min(3, Int(time / 0.029))
        let radius = [7, 9, 8, 5][stage]
        let mask = [
            ".....o.....",
            ".....g.....",
            ".....g...o.",
            "...o.gg.g..",
            "..ggggggo..",
            "ogggwgggggo",
            "..ogwwggo..",
            "...ggggg...",
            "..o.ggg....",
            "....og.....",
            ".....o.....",
        ]
        let step = max(1, Int((cell / scene.unit / 16).rounded())) * (stage == 1 ? 3 : 2)
        let tones = [orange, gold, cream]
        for (row, pattern) in mask.enumerated() {
            for (col, shade) in pattern.enumerated() where shade != "." {
                let dx = col - 5, dy = row - 5
                if abs(dx) + abs(dy) > radius { continue }
                if stage == 3 && ((col &+ 2 &* row) % 4 == 0) { continue }
                let base = shade == "w" ? 2 : (shade == "g" ? 1 : 0)
                scene.dot(x + CGFloat(dx * step) * scene.unit, y + CGFloat(dy * step) * scene.unit,
                          step, step, tones[max(0, base - (stage == 3 ? 1 : 0))])
            }
        }
        if stage < 2 {
            scene.dot(x, y, step * 2, step * 2, cream)
        }
    }

    private static func drawRing(_ scene: Scene, seed: Int, x: CGFloat, y: CGFloat,
                                 cell: CGFloat, time: CGFloat) {
        guard (ringStart..<(ringStart + ringTravel)).contains(time) else { return }
        let t = (time - ringStart) / ringTravel
        let radius = cell * (initialReach + (outerRadius - initialReach) * (1 - pow(1 - t, 2.8)))
        for i in 0..<48 {
            let mark = noise(seed &+ i &* 271)
            // Tear the ring into growing gaps, so it reads as a shock front but not as a UI outline.
            let axis = i % 12 == 0
            if i % 12 >= 9 || (!axis && mark < t * 0.76) { continue }
            let a = CGFloat(i) * .pi / 24
            let dx = cos(a), dy = sin(a)
            let stepped = radius / beveledDistance(dx, dy)
            let px = x + dx * stepped
            let py = y + dy * stepped
            let tone = t > 0.63 ? copper : (t > 0.32 ? orange : gold)
            scene.dot(px, py, abs(dx) > abs(dy) ? 1 : 3, abs(dx) > abs(dy) ? 3 : 1, tone)
            if t < 0.38 && mark > 0.52 {
                scene.dot(px - dx * scene.unit * 2, py - dy * scene.unit * 2, 1, 1, cream)
            }
        }
    }

    private static func drawChips(_ scene: Scene, debris: [[Int]], origin: CGPoint,
                                  cell: CGFloat, time: CGFloat) {
        // All destroyed cells get fragments; a dense 5×5 still gets at most 50 chips.
        let piecesPerTile = min(5, max(2, 50 / max(1, debris.count)))
        for tile in debris.prefix(25) {
            guard tile.count >= 3, let point = coord(tile) else { continue }
            let tileColor = color(of: tile[2])
            let shadow = blend(tileColor, darkSoot, 0.55)
            let lit = blend(tileColor, cream, 0.56)
            let dx = point.x - origin.x, dy = point.y - origin.y
            // The shock arrives at outer tiles after the center, rather than filling the square at once.
            let reach = max(0, min(1, (beveledDistance(dx, dy) - initialReach) / (outerRadius - initialReach)))
            let shockArrival = (1 - pow(1 - reach, 1 / 2.8)) * ringTravel
            for j in 0..<piecesPerTile {
                let seed = (Int(point.x) &* 73856093) ^ (Int(point.y) &* 19349663) ^ (j &* 83492791)
                let birth = 0.015 + shockArrival + noise(seed &+ 6) * 0.026
                let age = time - birth
                let lifetime = 0.20 + noise(seed &+ 2) * 0.14 - shockArrival * 0.76
                guard age >= 0, age <= lifetime else { continue }
                let radial = point.x == origin.x && point.y == origin.y
                    ? noise(seed &+ 11) * 2 * .pi
                    : atan2(point.y - origin.y, point.x - origin.x)
                let angle = radial + (noise(seed &+ 8) - 0.5) * 1.40
                let speed = 1.65 + noise(seed &+ 3) * 2.35
                // Fast kick, drag, and then gravity. Integrating drag prevents an abrupt linear slowdown.
                let kick = speed * (1 - exp(-age * 4.8)) / 4.8
                let gravity = age * age * 4.15
                let fx = cell * (point.x + 0.5 + (noise(seed &+ 4)-0.5) * 0.59 + cos(angle) * kick)
                let fy = cell * (point.y + 0.5 + (noise(seed &+ 9)-0.5) * 0.59 + sin(angle) * kick + gravity)
                let fraction = age / lifetime
                let turn = angle + (noise(seed &+ 5) < 0.5 ? -1 : 1) * age * (8 + noise(seed) * 14)
                let spriteAngle = (turn / (.pi / 4)).rounded() * (.pi / 4)
                drawChip(scene, x: fx, y: fy, angle: spriteAngle, index: j,
                         fill: fraction > 0.78 ? shadow : tileColor,
                         lit: fraction > 0.60 ? tileColor : lit, shade: shadow, old: fraction > 0.84)
            }
        }
    }

    private static func drawChip(_ scene: Scene, x: CGFloat, y: CGFloat, angle: CGFloat, index: Int,
                                 fill: Int, lit: Int, shade: Int, old: Bool) {
        if old || index == 4 {
            scene.dot(x, y, 1, 1, fill)
            return
        }
        let masks = [["..h..", ".hff.", ".fffs", "..ss."],
                     [".hf.", ".ffs", "ffs.", ".s.."],
                     [".hh", ".fs", "ss."],
                     ["hf.", ".fs", ".s."]]
        let sprite = masks[index]
        let c = cos(angle), s = sin(angle)
        for (v, row) in sprite.enumerated() {
            for (u, bit) in row.enumerated() where bit != "." {
                let du = CGFloat(u) - CGFloat(row.count - 1)/2
                let dv = CGFloat(v) - CGFloat(sprite.count - 1)/2
                scene.dot(x + (du * c - dv * s).rounded() * scene.unit,
                          y + (du * s + dv * c).rounded() * scene.unit,
                          1, 1, bit == "h" ? lit : (bit == "s" ? shade : fill))
            }
        }
    }

    private static func drawDust(_ scene: Scene, seed: Int, x: CGFloat, y: CGFloat, cell: CGFloat, time: CGFloat) {
        guard time > 0.062 else { return }
        for i in 0..<22 {
            let key = seed &+ i &* 6571
            let age = time - (0.052 + noise(key &+ 7) * 0.067)
            let life = 0.20 + noise(key) * 0.13
            guard age >= 0, age < life else { continue }
            let a = noise(key &+ 3) * 2 * .pi
            let r = cell * (0.25 + noise(key &+ 4) * 1.06 + age * 2.70)
            let px = x + cos(a) * r
            let py = y + sin(a) * r - age * cell * 0.68
            let t = age / life
            let tone = t > 0.58 ? darkSoot : soot
            scene.dot(px, py, t > 0.79 ? 1 : 2, t > 0.79 ? 1 : 2, tone)
            if i % 3 == 0, t < 0.46 {
                scene.dot(px + 2 * scene.unit, py - scene.unit, 1, 1, copper)
            }
        }
    }

    private static func drawEmbers(_ scene: Scene, seed: Int, x: CGFloat, y: CGFloat, cell: CGFloat, time: CGFloat) {
        for i in 0..<19 {
            let key = seed &+ i &* 3373
            let age = time - (0.014 + noise(key &+ 7) * 0.026)
            let life = 0.16 + noise(key &+ 6) * 0.23
            guard age >= 0, age < life else { continue }
            let a = noise(key &+ 4) * 2 * .pi
            let v = 2.20 + noise(key &+ 2) * 4.5
            let radius = cell * (0.11 + (1 - exp(-age * 5.1)) * v / 3.7)
            let dx = cos(a), dy = sin(a)
            let px = x + dx * radius
            let py = y + dy * radius + cell * age * age * 2.1
            let t = age / life
            let tone = t > 0.70 ? copper : (t > 0.33 ? orange : gold)
            scene.dot(px, py, t < 0.20 ? 2 : 1, t < 0.20 ? 2 : 1, tone)
            if t < 0.47, i % 3 != 1 {
                let n = scene.unit * 2
                scene.dot(px - dx * n, py - dy * n, 1, 1, copper)
                if t < 0.23 { scene.dot(px - dx * n * 2, py - dy * n * 2, 1, 1, soot) }
            }
        }
    }

    private static func beveledDistance(_ x: CGFloat, _ y: CGFloat) -> CGFloat {
        max(abs(x), abs(y)) + cornerBevel * min(abs(x), abs(y))
    }

    private static func coord(_ raw: [Int]) -> CGPoint? {
        guard raw.count >= 2 else { return nil }
        return CGPoint(x: raw[0], y: raw[1])
    }

    private static func average(_ points: [CGPoint]) -> CGPoint? {
        guard !points.isEmpty else { return nil }
        let count = CGFloat(points.count)
        return CGPoint(x: points.map(\.x).reduce(0, +)/count, y: points.map(\.y).reduce(0, +)/count)
    }

    private static func color(of id: Int) -> Int {
        if id >= 17 { return tileColors[(id - 17) % 7] }
        if (1...tileColors.count).contains(id) { return tileColors[id-1] }
        return orange
    }

    private static func blend(_ a: Int, _ b: Int, _ amount: CGFloat) -> Int {
        [16, 8, 0].reduce(0) { packed, shift in
            let first = CGFloat((a >> shift) & 255), second = CGFloat((b >> shift) & 255)
            return packed | (Int((first + (second - first) * amount).rounded()) << shift)
        }
    }

    private static func noise(_ seed: Int) -> CGFloat {
        var x = UInt32(truncatingIfNeeded: seed)
        x = (x ^ (x >> 16)) &* 0x7feb352d
        x = (x ^ (x >> 15)) &* 0x846ca68b
        return CGFloat((x ^ (x >> 16)) & 0xffff) / 65535
    }

    private struct Scene {
        let context: GraphicsContext
        let unit: CGFloat
        let scale: CGFloat

        func dot(_ x: CGFloat, _ y: CGFloat, _ w: Int, _ h: Int, _ color: Int) {
            let width = unit * CGFloat(w), height = unit * CGFloat(h)
            let left = ((x - width / 2) * scale).rounded() / scale
            let top = ((y - height / 2) * scale).rounded() / scale
            let rect = CGRect(x: left, y: top, width: width, height: height)
            context.fill(Path(rect), with: .color(ArcadeSkin.color(color)))
        }
    }
}
