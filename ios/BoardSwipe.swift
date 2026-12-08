import Foundation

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
