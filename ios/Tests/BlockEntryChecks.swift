import Foundation

@main
struct BlockEntryChecks {
    static func main() {
        assert(PixelBlockEntry.rowsUp(bottomRow: 3, elapsed: 0) == 3)
        assert(PixelBlockEntry.rowsUp(bottomRow: 3, elapsed: 0.050) == 2)
        assert(PixelBlockEntry.rowsUp(bottomRow: 3, elapsed: 0.095) == 1)
        assert(PixelBlockEntry.rowsUp(bottomRow: 3, elapsed: 0.140) == 0)
        assert(PixelBlockEntry.rowsUp(bottomRow: 0, elapsed: 0) == 0)
        assert(PixelBlockEntry.rowsUp(bottomRow: 1, elapsed: -1) == 1)
        assert(PixelBlockEntry.rowsUp(bottomRow: 4, elapsed: 12) == 0)
        var cells = Array(repeating: 0, count: 200)
        let active = Set([13, 23, 33])
        for index in active { cells[index] = 1 }
        cells[4] = 2
        assert(PixelBlockEntry.targetIndex(for: 23, rowsUp: 3, cells: cells, active: active) == nil)
        assert(PixelBlockEntry.targetIndex(for: 33, rowsUp: 3, cells: cells, active: active) == 3)
        assert(PixelBlockEntry.targetIndex(for: 33, rowsUp: 2, cells: cells, active: active) == 13)
        assert(PixelBlockEntry.targetIndex(for: 34, rowsUp: 3, cells: cells, active: active) == nil)
        print("Block entry row and collision masking checks passed")
    }
}
