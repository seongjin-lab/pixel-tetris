import Foundation
import CoreGraphics

@main
enum ControlInputChecks {
    static func main() {
        let t = Date(timeIntervalSinceReferenceDate: 1)
        var swipe = BoardSwipe()
        _ = swipe.update(translation: .zero, time: t, cell: 24)
        precondition(swipe.finish(translation: .zero, time: t.addingTimeInterval(0.1), cell: 24) == ["rotate"])
        _ = swipe.update(translation: .zero, time: t, cell: 24)
        precondition(swipe.update(translation: CGSize(width: 9, height: 4), time: t.addingTimeInterval(0.1), cell: 24) == ["right"])
        _ = swipe.finish(translation: CGSize(width: 9, height: 4), time: t.addingTimeInterval(0.17), cell: 24)
        _ = swipe.update(translation: .zero, time: t, cell: 24)
        precondition(swipe.finish(translation: CGSize(width: 0, height: 22), time: t.addingTimeInterval(0.4), cell: 24) == ["down"])
        _ = swipe.update(translation: .zero, time: t, cell: 24)
        precondition(swipe.finish(translation: CGSize(width: 0, height: 65), time: t.addingTimeInterval(0.1), cell: 24) == ["drop"])

        var trail = SwipeTrail()
        trail.begin(at: .zero, time: 0)
        trail.append(CGPoint(x: 2, y: 0), time: 0.02)
        precondition(trail.points.isEmpty)
        trail.append(CGPoint(x: 5, y: 1), time: 0.03)
        precondition(trail.points.count == 2)
        trail.append(CGPoint(x: 25, y: 1), time: 0.20)
        precondition(trail.points.first == .zero, "The trail must still show its tail after 170 ms")
        for i in 2...100 { trail.append(CGPoint(x: 6*i, y: i), time: 0.20 + Double(i)*0.012) }
        precondition(trail.points.count <= 40)
        precondition(trail.points.last == CGPoint(x: 600, y: 100))
        trail.begin(at: CGPoint(x: 40, y: 40), time: 2)
        precondition(trail.points.isEmpty)
        print("Touch input and visible swipe trail checks passed")
    }
}
