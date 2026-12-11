@main
enum PixelGamepadChecks {
    static func main() {
        typealias Direction = PixelGamepadDirection
        precondition(Direction.resolve(x: 0, y: 0, previous: nil) == nil)
        precondition(Direction.resolve(x: 0.54, y: 0, previous: nil) == nil)
        precondition(Direction.resolve(x: -0.55, y: 0, previous: nil) == .left)
        precondition(Direction.resolve(x: 0.75, y: 0.10, previous: nil) == .right)
        precondition(Direction.resolve(x: 0.20, y: -0.75, previous: nil) == .down)
        precondition(Direction.resolve(x: 0, y: 1, previous: .down) == nil)
        precondition(Direction.resolve(x: -0.36, y: 0, previous: .left) == nil)
        precondition(Direction.resolve(x: -0.37, y: 0, previous: .left) == .left)
        precondition(Direction.resolve(x: 0.9, y: 0, previous: .left) == .right)
        precondition(Direction.resolve(x: 0.75, y: -0.8, previous: .right) == .right)
        precondition(Direction.resolve(x: 0.75, y: -0.8, previous: nil) == .down)
        print("Physical gamepad direction checks passed")
    }
}
