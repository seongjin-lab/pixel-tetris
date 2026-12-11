import Foundation

enum PixelBlockEntry {
    static let step: TimeInterval = 0.045

    static func rowsUp(bottomRow: Int, elapsed: TimeInterval) -> Int {
        guard bottomRow > 0, elapsed < Double(bottomRow) * step else { return 0 }
        return bottomRow - Int(max(0, elapsed) / step)
    }

    static func targetIndex(for index: Int, rowsUp: Int, cells: [Int], active: Set<Int>) -> Int? {
        let target = index - rowsUp * 10
        guard cells.indices.contains(target), cells[target] == 0 || active.contains(target) else { return nil }
        return target
    }
}
