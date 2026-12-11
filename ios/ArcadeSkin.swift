import SwiftUI

enum ArcadeSkin {
    static func color(_ hex: Int) -> Color {
        Color(red: Double((hex >> 16) & 255) / 255,
              green: Double((hex >> 8) & 255) / 255,
              blue: Double(hex & 255) / 255)
    }
    static let backdrop = color(0x110d17)
    static let cabinet = color(0x21162b)
    static let cabinetBottom = color(0x1a111f)
    static let well = color(0x15101d)
    static let seam = color(0x76558d)
    static let grid = color(0x33253e)
    static let ink = color(0xf3ecf8)
    static let lilac = color(0xd9adf8)
    static let key = color(0x553f6c)
    static let amber = color(0xffbd3f)
}

struct PixelCorner: InsettableShape {
    var step: CGFloat
    private var insetAmount: CGFloat = 0

    init(step: CGFloat = 3) { self.step = step }

    func inset(by amount: CGFloat) -> Self {
        var shape = self
        shape.insetAmount += amount
        return shape
    }

    func path(in bounds: CGRect) -> Path {
        let rect = bounds.insetBy(dx: insetAmount, dy: insetAmount)
        guard rect.width > 0, rect.height > 0 else { return Path() }
        let s = max(0, min(step - insetAmount / 2, min(rect.width, rect.height) / 5))
        let w = rect.width, h = rect.height
        let points: [(CGFloat, CGFloat)] = [
            (2*s,0), (w-2*s,0), (w-2*s,s), (w-s,s), (w-s,2*s), (w,2*s),
            (w,h-2*s), (w-s,h-2*s), (w-s,h-s), (w-2*s,h-s), (w-2*s,h),
            (2*s,h), (2*s,h-s), (s,h-s), (s,h-2*s), (0,h-2*s),
            (0,2*s), (s,2*s), (s,s), (2*s,s)
        ]
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + points[0].0, y: rect.minY + points[0].1))
        for (x, y) in points.dropFirst() { path.addLine(to: CGPoint(x: rect.minX + x, y: rect.minY + y)) }
        path.closeSubpath()
        return path
    }
}

/// Hand-mapped pixels, not a bevel. Three tone clusters stay chunky when
/// enlarged and resolve without gradients on the small next-piece preview.
enum PixelBlockSprite {
    private static let stamp: [[Character]] = [
        "222222222222",
        "233332222222",
        "233322222222",
        "233222222222",
        "232222222222",
        "222222222222",
        "222222222212",
        "222222222112",
        "222222221112",
        "222222211112",
        "222222111112",
        "222222222222"
    ].map(Array.init)

    static func draw(_ context: GraphicsContext, in rect: CGRect, fill: Color, shine: Color,
                     mark: [UInt8]? = nil, scale: CGFloat) {
        let size = min(rect.width, rect.height)
        guard size > 0 else { return }
        let gap = max(1 / scale, (size * 0.075 * scale).rounded() / scale)
        let p = (size - gap) / 12
        guard p > 0 else { return }
        let originX = rect.minX + gap / 2, originY = rect.minY + gap / 2
        func snap(_ n: CGFloat) -> CGFloat { (n * scale).rounded() / scale }
        func region(_ x: Int, _ y: Int, run: Int = 1) -> CGRect {
            let left = snap(originX + CGFloat(x) * p), top = snap(originY + CGFloat(y) * p)
            let right = snap(originX + CGFloat(x + run) * p), bottom = snap(originY + CGFloat(y + 1) * p)
            return CGRect(x: left, y: top, width: right - left, height: bottom - top)
        }

        var base = Path()
        var light = Path()
        var dark = Path()
        for (y, row) in stamp.enumerated() {
            base.addRect(region(0, y, run: 12))
            for (x, token) in row.enumerated() {
                if token == "1" { dark.addRect(region(x, y)) }
                if token == "3" { light.addRect(region(x, y)) }
            }
        }
        context.fill(base, with: .color(fill))
        context.fill(dark, with: .color(ArcadeSkin.color(0x2b1c37).opacity(0.47)))
        context.fill(light, with: .color(shine.opacity(0.84)))

        if let mark {
            var symbol = Path()
            var backing = Path()
            for (y, row) in mark.enumerated() {
                for x in 0..<7 where row & (1 << (6-x)) != 0 {
                    let spot = region(x+2, y+2)
                    symbol.addRect(spot)
                    backing.addRect(region(x+3, y+3))
                }
            }
            context.fill(backing, with: .color(ArcadeSkin.backdrop.opacity(0.85)))
            context.fill(symbol, with: .color(shine))
        }
    }
}

struct PixelNumber: View {
    let value: Int
    let color: Color
    let height: CGFloat
    var alignment: HorizontalAlignment = .leading

    @Environment(\.displayScale) private var displayScale

    private static let digits: [[UInt8]] = [
        [0b01110,0b10001,0b10011,0b10101,0b11001,0b10001,0b01110],
        [0b00100,0b01100,0b00100,0b00100,0b00100,0b00100,0b01110],
        [0b01110,0b10001,0b00001,0b00010,0b00100,0b01000,0b11111],
        [0b11110,0b00001,0b00001,0b01110,0b00001,0b00001,0b11110],
        [0b00010,0b00110,0b01010,0b10010,0b11111,0b00010,0b00010],
        [0b11111,0b10000,0b10000,0b11110,0b00001,0b00001,0b11110],
        [0b01110,0b10000,0b10000,0b11110,0b10001,0b10001,0b01110],
        [0b11111,0b00001,0b00010,0b00100,0b01000,0b01000,0b01000],
        [0b01110,0b10001,0b10001,0b01110,0b10001,0b10001,0b01110],
        [0b01110,0b10001,0b10001,0b01111,0b00001,0b00001,0b01110]
    ]

    var body: some View {
        let glyphs = String(max(0, value)).compactMap(\.wholeNumberValue)
        Canvas { context, size in
            let columns = max(5, glyphs.count * 6 - 1)
            let fit = min(size.height / 8, size.width / CGFloat(columns + 1))
            let snapped = (fit * displayScale).rounded(.down) / displayScale
            let p = snapped > 0 ? snapped : fit
            let startX = alignment == .trailing ? max(0, size.width - CGFloat(columns + 1) * p) : 0
            let startY = max(0, (size.height - 8 * p) / 2)
            var solid = Path()
            var shadow = Path()
            for (digit, value) in glyphs.enumerated() {
                for (y, row) in Self.digits[value].enumerated() {
                    for x in 0..<5 where row & (1 << (4-x)) != 0 {
                        let box = CGRect(x: startX + CGFloat(digit * 6 + x) * p,
                                         y: startY + CGFloat(y)*p, width: p, height: p)
                        solid.addRect(box)
                        shadow.addRect(box.offsetBy(dx: p, dy: p))
                    }
                }
            }
            context.fill(shadow, with: .color(color.opacity(0.25)))
            context.fill(solid, with: .color(color))
        }
        .frame(height: height)
        .accessibilityLabel(Text(String(value)))
    }
}


/// Low 2C keycap: a neutral face moves over a fixed colored base.
struct PixelIconKeycap: ButtonStyle {
    let tint: Color
    var face = ArcadeSkin.color(0x211a2b)
    var pressedFace = ArcadeSkin.color(0x32283c)
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let key = PixelCorner(step: 2)
        return ZStack {
            key.fill(.black.opacity(0.75))
                .frame(width: 38, height: 29).offset(y: 5)
            key.fill(tint.opacity(0.48))
                .frame(width: 38, height: 29).offset(y: 4)
            ZStack(alignment: .top) {
                key.fill(configuration.isPressed ? pressedFace : face)
                Rectangle().fill(tint.opacity(0.17)).frame(height: 1).padding(.horizontal, 1)
                key.strokeBorder(.black.opacity(0.28), lineWidth: 0.7)
                configuration.label.frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(width: 38, height: 29)
            .clipShape(key)
            .offset(y: configuration.isPressed ? 4 : 0)
        }
        .offset(y: -2)
        .frame(width: 44, height: 44)
        .contentShape(Rectangle())
        .animation(reduceMotion ? nil : .easeOut(duration: 0.10), value: configuration.isPressed)
    }
}

/// Full-page navigation only. Mostly vertical drags belong to the scroll view.
struct PixelBackSwipe: ViewModifier {
    var enabled = true
    let onBack: () -> Void

    func body(content: Content) -> some View {
        content
            .contentShape(Rectangle())
            .simultaneousGesture(DragGesture(minimumDistance: 24).onEnded { drag in
                guard enabled, drag.translation.width <= -64,
                      abs(drag.translation.width) > abs(drag.translation.height) * 1.55 else { return }
                onBack()
            })
    }
}

struct PixelCloseButton: View {
    let label: String
    let id: String
    var tint = ArcadeSkin.ink
    var face = ArcadeSkin.color(0x211a2b)
    var pressedFace = ArcadeSkin.color(0x32283c)
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(tint)
        }
        .buttonStyle(PixelIconKeycap(tint: tint, face: face, pressedFace: pressedFace))
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }
}
