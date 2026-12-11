import Foundation
import CoreGraphics

struct BoardSwipe {
    private static let horizontalStart: CGFloat = 0.35
    private static let tapSlop: CGFloat = 7
    private static let verticalStart: CGFloat = 2.5
    private static let flickWindow: TimeInterval = 0.25
    private var horizontal = false
    private var started: Date?
    private var anchor: CGFloat = 0
    private var lastX: CGFloat = 0
    private var lastMotion: Date?
    private var horizontalSpeed: CGFloat = 0
    private var lastHorizontalStep: Date?
    private var moved = false
    private var peakHorizontalTravel: CGFloat = 0

    mutating func update(translation: CGSize, time: Date, cell: CGFloat) -> [String] {
        if started == nil { started = time; lastMotion = time }
        let changedX = translation.width != lastX
        if changedX {
            let dt = time.timeIntervalSince(lastMotion ?? time)
            let sampleTime = CGFloat(max(1.0 / 120, min(0.05, dt)))
            let speed = abs(translation.width - lastX) / sampleTime
            horizontalSpeed = max(speed, horizontalSpeed * CGFloat(exp(-max(0, dt) / 0.055)))
            lastMotion = time
            lastX = translation.width
        }
        // Tiny, slow drags can steer immediately; a flick needs more travel per cell.
        let fast = min(1, max(0, (horizontalSpeed - 75) / 200))
        let firstDistance = Self.horizontalStart + fast * (max(5, cell * 0.17) - Self.horizontalStart)

        let x = abs(translation.width)
        let y = abs(translation.height)
        peakHorizontalTravel = max(peakHorizontalTravel, x)
        if max(x, y) >= Self.tapSlop { moved = true }

        let fastStep = max(11, cell * 0.5)
        var commands: [String] = []
        if !horizontal {
            // A deliberate diagonal can lead sideways even past 45 degrees.
            // Subpoint motion stays tighter so small near-vertical jitter cannot steal a tap.
            let horizontalBias: CGFloat = x < 0.75 ? 1.0 : 0.73
            if x >= Self.horizontalStart && x >= y * horizontalBias {
                // A short, quick swipe that misses the movement threshold is not a tap.
                if x >= 2 { moved = true }
                if x >= firstDistance {
                    moved = true
                    horizontal = true
                    let remainder = fast * min(fastStep * 0.5, x - firstDistance)
                    anchor = translation.width - (translation.width > 0 ? remainder : -remainder)
                    lastHorizontalStep = time
                    return [translation.width < 0 ? "left" : "right"]
                }
            }
        } else {
            let slowStep = max(6, cell * 0.28)
            let step = slowStep + (fastStep - slowStep) * fast
            let delta = translation.width - anchor
            let interval = 0.055 - Double(fast) * 0.043
            if changedX, abs(delta) >= step,
               time.timeIntervalSince(lastHorizontalStep ?? time) >= interval {
                // Carry a small fast-motion remainder without allowing catch-up bursts.
                let remainder = fast * min(step * 0.5, abs(delta) - step)
                anchor = translation.width - (delta > 0 ? remainder : -remainder)
                lastHorizontalStep = time
                commands.append(delta > 0 ? "right" : "left")
            }
        }
        return commands
    }

    mutating func finish(translation: CGSize, time: Date, cell: CGFloat) -> [String] {
        defer { self = Self() }
        let commands = update(translation: translation, time: time, cell: cell)
        let elapsed = time.timeIntervalSince(started ?? time)
        if horizontal, commands.isEmpty, horizontalSpeed >= 250, elapsed <= 0.18,
           let lastMotion, time.timeIntervalSince(lastMotion) <= 0.04 {
            // The last delivered position can arrive before the interval expires.
            // Count one full remaining cell on lift, without adding any inertia.
            let delta = translation.width - anchor
            if abs(delta) >= max(11, cell * 0.5) { return [delta > 0 ? "right" : "left"] }
        }
        // Decide downward intent on lift. The first samples of a diagonal often
        // point down before enough sideways travel has registered.
        let distance = translation.height
        if !horizontal, distance >= Self.verticalStart, distance > peakHorizontalTravel * 1.40 {
            let flick = distance >= max(22, cell * 0.72)
                && elapsed <= Self.flickWindow
                && distance / max(0.001, elapsed) >= 300
            return [flick ? "drop" : "down"]
        }
        if !moved && elapsed <= 0.28 { return ["rotate"] }
        return commands
    }
}

struct SwipeTrail {
    private var origin = CGPoint.zero
    private var samples: [(point: CGPoint, time: TimeInterval)] = []
    var points: [CGPoint] { samples.map(\.point) }
    var isVisible: Bool { samples.count > 1 }

    mutating func begin(at point: CGPoint, time: TimeInterval) {
        origin = point
        samples.removeAll(keepingCapacity: true)
    }

    mutating func append(_ point: CGPoint, time: TimeInterval) {
        if samples.isEmpty {
            guard hypot(point.x - origin.x, point.y - origin.y) >= 4 else { return }
            samples.append((origin, time))
        }
        guard let last = samples.last,
              hypot(point.x - last.point.x, point.y - last.point.y) >= 0.7 else { return }
        samples.removeAll { $0.time < time - 0.23 }
        samples.append((point, time))
        if samples.count > 40 { samples.removeFirst(samples.count - 40) }
    }
}

/// Short-lived, analytic motion: no per-frame mutation or physics stepping.
struct SwipeSpark {
    let origin: CGPoint
    let velocity: CGVector
    let birth: TimeInterval
    let life: TimeInterval
    let size: CGFloat
    let heat: CGFloat

    func position(at time: TimeInterval) -> CGPoint {
        let t = CGFloat(max(0, min(life, time - birth)))
        let drag = t * (1 - 0.9 * t)
        return CGPoint(x: origin.x + velocity.dx * drag,
                       y: origin.y + velocity.dy * drag + 250 * t * t)
    }

    func opacity(at time: TimeInterval) -> CGFloat {
        let left = CGFloat(max(0, min(1, 1 - (time - birth) / life)))
        return left * left
    }
}

struct SwipeSparkField {
    static let limit = 24
    private(set) var particles: [SwipeSpark] = []
    private var lastEmission = -Double.infinity
    private var random: UInt32 = 0xab894de1

    mutating func clear() {
        particles.removeAll(keepingCapacity: true)
        lastEmission = -.infinity
    }

    mutating func prune(at now: TimeInterval) {
        particles.removeAll { now >= $0.birth + $0.life }
    }

    mutating func emit(from start: CGPoint, to end: CGPoint, duration: TimeInterval,
                       at now: TimeInterval, intensity: CGFloat) {
        let dx = end.x - start.x, dy = end.y - start.y
        let distance = hypot(dx, dy)
        let speed = distance / CGFloat(max(0.003, duration))
        guard distance >= 1.1, speed >= 210, now - lastEmission >= 0.011 else { return }
        lastEmission = now
        prune(at: now)
        let power = min(1, (speed - 210) / 1050)
        let count = max(1, min(7, Int((2 + 5 * power) * intensity)))
        let overflow = particles.count + count - Self.limit
        if overflow > 0 { particles.removeFirst(overflow) }
        let x = dx / distance, y = dy / distance
        for index in 0..<count {
            let along = (CGFloat(index) + unit()) / CGFloat(count)
            let spread = (unit() * 2 - 1) * (52 + 170 * power)
            let back = 45 + (72 + 210 * power) * unit()
            let spawn = 2 + 4 * unit()
            particles.append(SwipeSpark(
                origin: CGPoint(x: start.x + dx * along - y * spawn * (spread < 0 ? -1 : 1),
                                y: start.y + dy * along + x * spawn * (spread < 0 ? -1 : 1)),
                velocity: CGVector(dx: -x * back - y * spread, dy: -y * back + x * spread - 36),
                birth: now, life: 0.17 + Double(unit()) * 0.22,
                size: 1.25 + (1.5 + power) * unit(), heat: unit()))
        }
    }

    private mutating func unit() -> CGFloat {
        random = random &* 1_664_525 &+ 1_013_904_223
        return CGFloat(random >> 8) / 16_777_216
    }
}
