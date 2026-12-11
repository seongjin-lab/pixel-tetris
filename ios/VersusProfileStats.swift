import Foundation

/// Device-local standings keyed by the authenticated player's per-game ID.
struct VersusProfileStats: Codable, Equatable {
    enum Result: String, Codable { case win, loss, draw }
    private struct Receipt: Codable, Equatable {
        let id: UUID
        let result: Result
    }
    private(set) var wins = 0
    private(set) var losses = 0
    private(set) var draws = 0
    private var last: Receipt?

    mutating func record(_ result: Result, for id: UUID) {
        if let last, last.id == id {
            // A near-simultaneous loss received after a local verdict turns it
            // into a draw; don't count the same match twice.
            guard last.result != result else { return }
            adjust(last.result, -1)
        }
        adjust(result, 1)
        last = Receipt(id: id, result: result)
    }

    private mutating func adjust(_ result: Result, _ amount: Int) {
        switch result {
        case .win: wins = max(0, wins + amount)
        case .loss: losses = max(0, losses + amount)
        case .draw: draws = max(0, draws + amount)
        }
    }
}
