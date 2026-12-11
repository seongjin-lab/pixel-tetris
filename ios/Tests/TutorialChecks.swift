import Foundation

@main
enum TutorialChecks {
    static func main() {
        let move = FirstRunLesson.move
        precondition(move.result(after: "rotate", feedback: "", sounds: ["rotate"]) == .move)
        precondition(move.result(after: "left", feedback: "", sounds: []) == .move)
        precondition(move.result(after: "left", feedback: "move", sounds: []) == .move)
        precondition(move.result(after: "right", feedback: "move", sounds: []) == .rotate)
        precondition(FirstRunLesson.rotate.result(after: "rotate", feedback: "", sounds: ["rotate"]) == .lower)
        precondition(FirstRunLesson.lower.result(after: "drop", feedback: "drop", sounds: []) == .lower)
        precondition(FirstRunLesson.lower.result(after: "down", feedback: "move", sounds: []) == .drop)
        precondition(FirstRunLesson.drop.result(after: "drop", feedback: "", sounds: []) == .drop)
        precondition(FirstRunLesson.drop.result(after: "drop", feedback: "drop", sounds: []) == .settling)
        precondition(FirstRunLesson.settling.result(after: "tick", feedback: "", sounds: [], lines: 0) == .settling)
        precondition(FirstRunLesson.settling.result(after: "tick", feedback: "", sounds: [], lines: 1) == .complete)
        print("Tutorial rejects out-of-order and ineffective inputs and continues only after a real line clear")
    }
}
