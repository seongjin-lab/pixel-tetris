import Foundation

enum FirstRunLesson: Int {
    case move, rotate, lower, drop, settling, complete

    var needsGesture: Bool { rawValue < Self.settling.rawValue }

    func allows(_ command: String) -> Bool {
        switch self {
        case .move: command == "right"
        case .rotate: command == "rotate"
        case .lower: command == "down"
        case .drop: command == "drop"
        case .settling: command == "tick"
        case .complete: false
        }
    }

    func result(after command: String, feedback: String, sounds: [String], lines: Int = 0) -> Self {
        guard allows(command) else { return self }
        let succeeded = switch self {
        case .move, .lower: feedback == "move"
        case .rotate: sounds.contains("rotate")
        case .drop: feedback == "drop"
        case .settling: lines == 1
        case .complete: false
        }
        return succeeded ? (Self(rawValue: rawValue + 1) ?? self) : self
    }

    var title: String {
        switch self {
        case .move: L10n.content("오른쪽으로 한 칸")
        case .rotate: L10n.content("블록 돌리기")
        case .lower: L10n.content("한 칸 내리기")
        case .drop: L10n.content("즉시 낙하")
        case .settling: L10n.content("빈칸을 채우는 중")
        case .complete: L10n.content("첫 줄 완성!")
        }
    }

    var hint: String {
        switch self {
        case .move: L10n.content("오른쪽으로 밀어 아래 빈칸에 맞춰요.")
        case .rotate: L10n.content("게임판을 한 번 가볍게 탭해요.")
        case .lower: L10n.content("아래로 짧고 천천히 밀어보세요.")
        case .drop: L10n.content("빠르게 쓸어내려 마지막 빈칸을 채워요.")
        case .settling: L10n.content("블록이 들어가면 가로줄이 지워져요.")
        case .complete: L10n.content("이 판에서 바로 클래식이 이어져요.")
        }
    }
}
