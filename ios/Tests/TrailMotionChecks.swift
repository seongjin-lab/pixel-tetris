import Foundation
import CoreGraphics

@main
enum TrailMotionChecks {
    static func main() {
        var sparks = SwipeSparkField()
        sparks.emit(from: .zero, to: CGPoint(x: 1, y: 0), duration: 0.1, at: 0, intensity: 1)
        precondition(sparks.particles.isEmpty, "Slow precision gestures should not shower sparks")
        sparks.emit(from: .zero, to: CGPoint(x: 80, y: 0), duration: 0.05, at: 0.05, intensity: 1)
        precondition(sparks.particles.count >= 3)
        let p = sparks.particles[0]
        precondition(p.position(at: 0.10).x < p.origin.x, "Fast stroke sparks fly back from the tip")
        precondition(p.opacity(at: 0.12) > p.opacity(at: 0.18))
        for i in 1...1000 {
            let now = 0.06 + Double(i) * 0.0001
            sparks.emit(from: .zero, to: CGPoint(x: 60, y: 30), duration: 0.012, at: now, intensity: 1)
        }
        precondition(sparks.particles.count <= SwipeSparkField.limit, "Particle cost stays bounded at high input rate")
        sparks.prune(at: 1)
        precondition(sparks.particles.isEmpty)
        print("Swipe sparks speed gate, backward motion, fade and frame budget passed")
    }
}
