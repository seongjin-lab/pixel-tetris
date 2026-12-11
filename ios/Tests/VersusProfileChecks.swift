import Foundation
@main enum Checks {
    static func main() throws {
        let match = UUID()
        var stats = VersusProfileStats()
        stats.record(.loss, for: match)
        stats.record(.loss, for: match)
        precondition(stats.losses == 1 && stats.draws == 0)
        stats.record(.draw, for: match)
        precondition(stats.losses == 0 && stats.draws == 1)
        stats.record(.win, for: UUID())
        stats.record(.loss, for: UUID())
        precondition(stats.wins == 1 && stats.losses == 1 && stats.draws == 1)
        let data = try JSONEncoder().encode(["one":stats, "two":VersusProfileStats()])
        let restored = try JSONDecoder().decode([String:VersusProfileStats].self, from: data)
        precondition(restored["one"] == stats && restored["two"]?.wins == 0)
        print("Versus profile checks passed")
    }
}
