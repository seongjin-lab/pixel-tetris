import SwiftUI

/// Monochrome LCD and plastic shell; the game engine and input remain unchanged.
enum BrickLCDTheme {
    static let shell = ArcadeSkin.color(0x24272a)
    static let shellShade = ArcadeSkin.color(0x131619)
    static let shellEdge = ArcadeSkin.color(0x575a52)
    static let seam = ArcadeSkin.color(0x0d1110)
    static let screen = ArcadeSkin.color(0xb6bd83)
    static let screenShade = ArcadeSkin.color(0x929c68)
    static let ink = ArcadeSkin.color(0x273324)
    static let inactive = ArcadeSkin.color(0x657143)
    static let lip = ArcadeSkin.color(0x505b3b)
    static let chromeBack = ArcadeSkin.color(0x1b2019)
    static let chromePanel = ArcadeSkin.color(0x2c3429)
    static let chromeKey = ArcadeSkin.color(0x424d3b)
    static let chromeEdge = ArcadeSkin.color(0x7a8967)
    static let chromeText = ArcadeSkin.color(0xecf0db)
    static let chromeAccent = ArcadeSkin.color(0xc5d298)

    static var panelSurface: LinearGradient {
        LinearGradient(colors: [screen, ArcadeSkin.color(0xaeb67b), screenShade],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    static func grid(_ c: GraphicsContext, cell: CGFloat, scale: CGFloat) {
        let snap: (CGFloat) -> CGFloat = { ($0 * scale).rounded() / scale }
        let gap = max(1 / scale, snap(cell * 0.12))
        let border = max(1 / scale, snap(cell * 0.048))
        var outlines = Path()
        var dots = Path()
        for row in 0..<20 {
            for col in 0..<10 {
                let x = snap(CGFloat(col) * cell + gap / 2)
                let y = snap(CGFloat(row) * cell + gap / 2)
                let outer = CGRect(x: x, y: y, width: snap(cell - gap), height: snap(cell - gap))
                outlines.addRect(outer)
                outlines.addRect(outer.insetBy(dx: border, dy: border))
                dots.addRect(outer.insetBy(dx: snap(cell * 0.28), dy: snap(cell * 0.28)))
            }
        }
        c.fill(outlines, with: .color(inactive.opacity(0.14)), style: FillStyle(eoFill: true, antialiased: false))
        c.fill(dots, with: .color(inactive.opacity(0.08)), style: FillStyle(antialiased: false))
    }

    static func tile(_ c: GraphicsContext, in rect: CGRect, id: Int, scale: CGFloat) {
        let cell = min(rect.width, rect.height)
        guard cell > 2 else { return }
        let snap: (CGFloat) -> CGFloat = { ($0 * scale).rounded() / scale }
        let gap = max(1 / scale, snap(cell * 0.12))
        let border = max(1 / scale, snap(cell * 0.09))
        let outer = CGRect(x: snap(rect.minX + gap / 2), y: snap(rect.minY + gap / 2),
                           width: snap(cell - gap), height: snap(cell - gap))
        let glyph = id == 15 ? ink.opacity(0.38) : (id == 16 ? ink.opacity(0.68) : ink)
        var frame = Path(outer)
        frame.addRect(outer.insetBy(dx: border, dy: border))
        c.fill(frame, with: .color(glyph), style: FillStyle(eoFill: true, antialiased: false))
        let center = outer.insetBy(dx: snap(cell * 0.22), dy: snap(cell * 0.22))
        if id == 11 {
            let fuse = max(1 / scale, snap(cell * 0.12))
            c.fill(Path(CGRect(x: center.midX, y: center.minY, width: fuse, height: fuse)),
                   with: .color(ink))
            c.fill(Path(CGRect(x: center.minX, y: center.minY + fuse, width: center.width,
                               height: max(fuse, center.height - fuse))), with: .color(ink))
        } else if id == 12 {
            let dot = max(1 / scale, snap(cell * 0.12))
            var speckles = Path()
            for (x,y) in [(0.0,0.2),(0.56,0.0),(0.25,0.57),(0.72,0.58)] {
                speckles.addRect(CGRect(x: snap(center.minX + center.width * x), y: snap(center.minY + center.height * y),
                                        width: dot, height: dot))
            }
            c.fill(speckles, with: .color(ink), style: FillStyle(antialiased: false))
        } else {
            c.fill(Path(center), with: .color(glyph), style: FillStyle(antialiased: false))
        }
    }
}

struct BrickLCDDigits: View {
    let value: Int
    let height: CGFloat
    private static let segments: [UInt8] = [0x3f,0x06,0x5b,0x4f,0x66,0x6d,0x7d,0x07,0x7f,0x6f]

    var body: some View {
        Canvas { c, size in
            let text = Array(String(max(0, value)))
            let unit = min(size.height / 19, size.width / CGFloat(max(1, text.count * 11 - 2)))
            let positions: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
                (1,0,7,2), (7,2,2,6), (7,10,2,7), (1,17,7,2),
                (0,10,2,7), (0,2,2,6), (1,8,7,2)
            ]
            for (i, digit) in text.enumerated() {
                let active = Self.segments[digit.wholeNumberValue ?? 0]
                for (j, part) in positions.enumerated() {
                    let (x,y,w,h) = part
                    let rect = CGRect(x:(CGFloat(i * 11)+x)*unit, y:y*unit, width:w*unit, height:h*unit)
                    c.fill(Path(rect), with: .color(BrickLCDTheme.ink.opacity(active & (1 << j) != 0 ? 1 : 0.10)))
                }
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}
