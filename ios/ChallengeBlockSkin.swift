import SwiftUI

/// Four hand-pixelled 12×12 material stamps. Tetromino hue identity stays
/// consistent (cyan, blue, orange, yellow, green, violet, red) in every map.
enum ChallengeBlockSkin {
    private struct Run {
        let x: Int
        let y: Int
        let width: Int
        let ink: Int
    }

    private struct Material {
        let tones: [[Color]]
        let runs: [Run]

        init(_ swatches: [[Int]], _ stamp: [String]) {
            tones = swatches.map { $0.map(ArcadeSkin.color) }
            runs = stamp.enumerated().flatMap { y, row in
                let ink = row.compactMap(\.wholeNumberValue)
                assert(ink.count == 12)
                var spans: [Run] = []
                var x = 0
                while x < ink.count {
                    let current = ink[x]
                    var end = x + 1
                    while end < ink.count && ink[end] == current { end += 1 }
                    spans.append(Run(x: x, y: y, width: end - x, ink: current))
                    x = end
                }
                return spans
            }
            assert(stamp.count == 12)
        }
    }

    private static let materials: [Material] = [
        // Port: faded marine enamel, a raised lip and four steel rivets.
        Material([
            [0x183B48, 0x28657A, 0x4598AF, 0x71BDD0, 0xD2E8DF],
            [0x24334F, 0x415987, 0x6585BE, 0x9AB4DF, 0xD3E1F8],
            [0x55362B, 0x9A5D3C, 0xC58353, 0xE8B480, 0xF9DDB9],
            [0x544525, 0x886D32, 0xC7A555, 0xE9CB78, 0xF3E4B9],
            [0x254639, 0x3F7757, 0x569A74, 0x83C796, 0xD2E7CF],
            [0x423052, 0x705080, 0x9870B0, 0xB99ED0, 0xE2D3ED],
            [0x52313C, 0x8C4156, 0xB95F70, 0xE58B99, 0xF3C7CE],
        ], [
            "333333333333", "322222222220", "324022220420", "320222222020",
            "322222222220", "322222222120", "322222221120", "322222222220",
            "320222222020", "324022220420", "321111111120", "000000000000",
        ]),
        // Canyon: chipped shelves and sediment lines in dry sandstone.
        Material([
            [0x32413F, 0x557369, 0x77978B, 0xA8BFB0, 0xDDDBB4],
            [0x35334A, 0x554D73, 0x786B9A, 0xA096BF, 0xCEC0D4],
            [0x61362B, 0x996046, 0xC58963, 0xE8AD80, 0xFBD2AC],
            [0x5E482A, 0x976C3D, 0xC79C5C, 0xECC17C, 0xF9DC9C],
            [0x3D482D, 0x687B45, 0x90A05C, 0xB8BF83, 0xDEDAA3],
            [0x503347, 0x795268, 0xA2758D, 0xC394AD, 0xE4BCCB],
            [0x623039, 0x994956, 0xC16B72, 0xE1938B, 0xF1B2A9],
        ], [
            "133333333321", "332223322220", "322222242220", "321133333320",
            "322221122110", "322222222220", "314223332220", "332221122110",
            "322222222240", "321133322220", "312211221110", "110000000011",
        ]),
        // Snow: faceted frost across the tops of translucent frozen blocks.
        Material([
            [0x233C60, 0x2A7394, 0x4CB5C8, 0x91DCEC, 0xDCF5F8],
            [0x28365E, 0x475AA0, 0x6686CF, 0xA7BAEF, 0xE7EDFC],
            [0x5A3C47, 0xA86855, 0xCF9871, 0xEABF96, 0xFBE9D5],
            [0x554B3F, 0x9F8C4B, 0xCAC274, 0xE4DF9B, 0xF9F4D3],
            [0x294C53, 0x437C75, 0x64AF99, 0x9BD8C0, 0xE2F3E7],
            [0x3C365F, 0x6F58A2, 0x9F83C7, 0xCDB5E4, 0xF1E8FB],
            [0x57374D, 0x99546F, 0xC78098, 0xE5A6B7, 0xFBE0E6],
        ], [
            "344443334443", "444333344330", "343333443320", "333334332220",
            "332343322220", "323433222220", "334332222210", "343322222110",
            "333222224210", "322222222110", "322111111100", "100000000001",
        ]),
        // Station: dark enamel transit signage, a bright route band and fasteners.
        Material([
            [0x142331, 0x286171, 0x3E9BAC, 0x67CDD7, 0xC9F0EB],
            [0x151C39, 0x314B86, 0x5B7BC7, 0x8FAAF0, 0xDAE4FF],
            [0x351A28, 0x81463F, 0xCB754F, 0xEF9A5D, 0xFFE3B8],
            [0x322521, 0x88672B, 0xBC9948, 0xECD070, 0xFFF3BF],
            [0x172D2C, 0x3F6847, 0x5FA86C, 0xA0CB83, 0xD6F3CD],
            [0x2C2143, 0x5F4388, 0x9763C0, 0xC498EE, 0xEDD6FC],
            [0x371D38, 0x824062, 0xBA5C88, 0xEE83B0, 0xFAD6E8],
        ], [
            "011111111110", "134222222431", "122222222221", "122222222221",
            "122222222221", "122222222221", "120000000021", "133333333331",
            "133333333331", "120303030021", "134222222431", "011111111110",
        ]),
    ]

    /// Returns false for effect tiles and until a Challenge theme is active,
    /// so the caller can keep the shared Arcade sprite path unchanged.
    static func draw(_ context: GraphicsContext, in rect: CGRect, tile: Int, theme: Int, scale: CGFloat) -> Bool {
        guard materials.indices.contains(theme) else { return false }
        let index: Int
        switch tile {
        case 1...7: index = tile - 1
        case 17...: index = (tile - 17) % 7
        default: return false
        }
        let d = min(rect.width, rect.height)
        guard d > 0, scale > 0 else { return false }
        let frame = materials[theme]
        let colors = frame.tones[index]
        let gap = max(1 / scale, (d * 0.075 * scale).rounded() / scale)
        let p = (d - gap) / 12
        guard p > 0 else { return false }
        let ox = rect.midX - p * 6, oy = rect.midY - p * 6
        func snap(_ value: CGFloat) -> CGFloat { (value * scale).rounded() / scale }
        let xs = (0...12).map { snap(ox + CGFloat($0) * p) }
        let ys = (0...12).map { snap(oy + CGFloat($0) * p) }
        var paths = Array(repeating: Path(), count: 5)
        for run in frame.runs {
            paths[run.ink].addRect(CGRect(x: xs[run.x], y: ys[run.y],
                                          width: xs[run.x + run.width] - xs[run.x],
                                          height: ys[run.y + 1] - ys[run.y]))
        }
        for i in paths.indices {
            context.fill(paths[i], with: .color(colors[i]))
        }
        return true
    }
}
