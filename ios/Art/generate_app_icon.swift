import AppKit
import SwiftUI

// From the repository root:
// swiftc -O ios/ArcadeSkin.swift ios/Art/generate_app_icon.swift -o /tmp/pixel-icon
// /tmp/pixel-icon ios/GameApp.swift ios/Assets.xcassets/AppIcon.appiconset/Icon.png
//
// Compiling ArcadeSkin.swift uses the actual gameplay sprite. Read the palette
// from GameApp.swift so regenerated artwork stays aligned with the game.
private struct WordmarkA1Icon: View {
    let fills: [Int]
    let edges: [Int]

    private static let glyphs: [Character: [String]] = [
        "T": ["111", "010", "010", "010", "010"],
        "E": ["111", "100", "110", "100", "111"],
        "R": ["110", "101", "110", "101", "101"],
        "I": ["111", "010", "010", "010", "111"],
        "S": ["111", "100", "111", "001", "111"]
    ]

    var body: some View {
        Canvas { c, _ in
            func plate(_ rect: CGRect, _ hex: Int, opacity: Double = 1) {
                c.fill(Path(rect), with: .color(ArcadeSkin.color(hex).opacity(opacity)))
            }
            plate(CGRect(x: 0, y: 0, width: 1024, height: 1024), 0x151023)
            plate(CGRect(x: 0, y: 385, width: 1024, height: 250), 0x221933, opacity: 0.74)
            for y in [390, 633] {
                plate(CGRect(x: 80, y: y, width: 864, height: 3), 0x655180, opacity: 0.5)
            }
            let colors = [0, 5, 3, 4, 0, 6]
            let pitch = 38
            for (i, letter) in "TETRIS".enumerated() {
                guard let glyph = Self.glyphs[letter] else { continue }
                for (row, pattern) in glyph.enumerated() {
                    for (column, bit) in pattern.enumerated() where bit == "1" {
                        let rect = CGRect(x: 75 + (i * 4 + column) * pitch,
                                          y: 417 + row * pitch, width: pitch, height: pitch)
                        PixelBlockSprite.draw(c, in: rect, fill: ArcadeSkin.color(fills[colors[i]]),
                                              shine: ArcadeSkin.color(edges[colors[i]]), scale: 3)
                    }
                }
            }
        }
        .frame(width: 1024, height: 1024)
    }
}

@main
struct GenerateAppIcon {
    @MainActor
    static func main() throws {
        let args = CommandLine.arguments
        guard args.count == 3 else { fatalError("usage: pixel-icon GameApp.swift Icon.png") }
        let source = try String(contentsOfFile: args[1], encoding: .utf8)
        let renderer = ImageRenderer(content: WordmarkA1Icon(
            fills: try palette("fills", in: source),
            edges: try palette("edges", in: source)
        ).environment(\.colorScheme, .dark))
        renderer.scale = 1
        renderer.isOpaque = true

        let size = 1024
        guard let image = renderer.cgImage,
              image.width == size, image.height == size,
              let space = CGColorSpace(name: CGColorSpace.sRGB),
              let rgb = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8,
                                  bytesPerRow: 0, space: space,
                                  bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else {
            fatalError("could not render a 1024 x 1024 icon")
        }
        rgb.draw(image, in: CGRect(x: 0, y: 0, width: size, height: size))
        guard let opaque = rgb.makeImage(),
              let data = NSBitmapImageRep(cgImage: opaque).representation(using: .png, properties: [:]) else {
            fatalError("could not encode icon")
        }
        try data.write(to: URL(fileURLWithPath: args[2]))
    }

    private static func palette(_ name: String, in source: String) throws -> [Int] {
        let regex = try NSRegularExpression(pattern: "private let \(name) = \\[([^\\]]+)\\]")
        let range = NSRange(source.startIndex..., in: source)
        guard let match = regex.firstMatch(in: source, range: range),
              let colors = Range(match.range(at: 1), in: source) else {
            fatalError("could not read gameplay palette \(name)")
        }
        let result = source[colors].split(separator: ",").compactMap { value in
            Int(value.trimmingCharacters(in: .whitespacesAndNewlines).dropFirst(2), radix: 16)
        }
        guard result.count >= 7 else { fatalError("incomplete gameplay palette \(name)") }
        return result
    }
}
