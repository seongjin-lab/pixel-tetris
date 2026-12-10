import SwiftUI

/// Standalone front door for Pixel Tetris, independent of the game surface.
struct MainMenuView: View {
    let classicBest: Int
    let arcadeBest: Int
    let hasClassicSave: Bool
    let hasArcadeSave: Bool
    let onAction: (String) -> Void
    let onSettings: () -> Void
    let onHelp: () -> Void
    let onChallenge: () -> Void
    let onVersus: () -> Void
    let coins: Int
    let onShop: () -> Void

    private let mint = ArcadeSkin.color(0x80ebcf)
    private let secondary = ArcadeSkin.color(0xbeb1cb)
    private let line = ArcadeSkin.color(0x46334f)

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                header
                hero
                sectionHeading
                modeCard(number: "01", title: "클래식", subtitle: "일곱 가지 블록, 정통 테트리스",
                         best: classicBest, saved: hasClassicSave, tint: mint,
                         start: "start", resume: "resume")
                modeCard(number: "02", title: "아케이드", subtitle: "30가지 모양, 폭탄과 모래",
                         best: arcadeBest, saved: hasArcadeSave, tint: ArcadeSkin.amber,
                         start: "startMix", resume: "resumeMix")
                challengeCard
                versusCard
                helpButton
            }
            .frame(maxWidth: 456)
            .padding(.horizontal, 18)
            .padding(.top, 5)
            .padding(.bottom, 22)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
        .background {
            LinearGradient(colors: [ArcadeSkin.color(0x1c1229), ArcadeSkin.color(0x110d17), ArcadeSkin.color(0x130e1e)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
        }
        .foregroundStyle(ArcadeSkin.ink)
        .accessibilityIdentifier("home-screen")
    }

    private var header: some View {
        HStack {
            HStack(spacing: 9) {
                Image(systemName: "square.grid.2x2.fill")
                    .font(.system(size: 12, weight: .heavy))
                    .foregroundStyle(mint)
                Text("PIXEL ARCADE")
                    .font(.system(size: 11, weight: .heavy, design: .monospaced))
                    .tracking(2)
                    .foregroundStyle(ArcadeSkin.ink.opacity(0.88))
            }
            .accessibilityHidden(true)
            Spacer(minLength: 4)
            Button(action: onShop) {
                HStack(spacing: 5) {
                    CoinTileMark().frame(width: 17, height: 17).accessibilityHidden(true)
                    Text(coins, format: .number).monospacedDigit()
                        .foregroundStyle(ArcadeSkin.amber)
                    Text("상점")
                        .foregroundStyle(ArcadeSkin.ink)
                }
                .font(.system(size: 12, weight: .heavy, design: .monospaced))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .padding(.horizontal, 9)
                .frame(minHeight: 44)
                .background { PixelCorner(step: 2).fill(ArcadeSkin.color(0x211730)) }
                .overlay { PixelCorner(step: 2).strokeBorder(ArcadeSkin.amber.opacity(0.55), lineWidth: 1) }
            }
            .buttonStyle(HomePressStyle())
            .accessibilityLabel("상점, 보유 코인 \(coins)")
            .accessibilityIdentifier("home-shop")
            Button(action: onSettings) {
                Image(systemName: "gearshape")
                    .font(.system(size: 18, weight: .semibold))
                    .frame(width: 44, height: 44)
                    .background { PixelCorner(step: 2).fill(ArcadeSkin.color(0x211730)) }
                    .overlay { PixelCorner(step: 2).strokeBorder(line, lineWidth: 1) }
            }
            .buttonStyle(HomePressStyle())
            .accessibilityLabel("환경설정")
            .accessibilityIdentifier("home-settings")
        }
    }

    private var hero: some View {
        PixelHeroArtwork()
            .aspectRatio(344.0 / 188.0, contentMode: .fit)
            .background { PixelCorner(step: 4).fill(ArcadeSkin.color(0x221435)) }
            .clipShape(PixelCorner(step: 4))
            .overlay { PixelCorner(step: 4).strokeBorder(ArcadeSkin.color(0x74528b), lineWidth: 1) }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("픽셀 테트리스")
            .accessibilityAddTraits(.isHeader)
    }

    private var sectionHeading: some View {
        HStack(spacing: 10) {
            Text("게임 모드")
                .font(.system(.headline, design: .monospaced, weight: .heavy))
                .accessibilityAddTraits(.isHeader)
            Rectangle().fill(line).frame(height: 1).accessibilityHidden(true)
            Text("01 / 04")
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .tracking(1)
                .foregroundStyle(secondary)
                .accessibilityHidden(true)
        }
        .padding(.top, 4)
        .padding(.bottom, -2)
    }

    private func modeCard(number: String, title: String, subtitle: String,
                          best: Int, saved: Bool, tint: Color,
                          start: String, resume: String) -> some View {
        let shell = PixelCorner(step: 3)
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 9) {
                PixelModeMark(arcade: number == "02", tint: tint)
                    .frame(width: 38, height: 38)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(.headline, design: .default, weight: .heavy))
                        .accessibilityAddTraits(.isHeader)
                    Text(subtitle)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 3)
                VStack(alignment: .trailing, spacing: 4) {
                    Text("최고 기록")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(secondary)
                    Text(best, format: .number)
                        .font(.system(size: 15, weight: .heavy, design: .monospaced))
                        .foregroundStyle(tint)
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier(start + "-best")
            }

            HStack(spacing: 8) {
                actionButton(saved ? "이어하기" : "새 게임", icon: "play.fill",
                             command: saved ? resume : start, tint: tint, primary: true, mode: title)
                if saved {
                    actionButton("새 게임", icon: "plus", command: start, tint: tint, primary: false, mode: title)
                }
            }
        }
        .padding(12)
        .background {
            shell.fill(LinearGradient(colors: [tint.opacity(0.095), ArcadeSkin.color(0x21172b)],
                                      startPoint: .topLeading, endPoint: .bottomTrailing))
        }
        .overlay { shell.strokeBorder(tint.opacity(0.32), lineWidth: 1).allowsHitTesting(false) }
    }

    private func actionButton(_ title: String, icon: String, command: String,
                              tint: Color, primary: Bool, mode: String) -> some View {
        let shape = PixelCorner(step: 2)
        return Button { onAction(command) } label: {
            HStack(spacing: 7) {
                Image(systemName: icon).font(.system(size: 10, weight: .black))
                Text(title).font(.system(.subheadline, design: .default, weight: .heavy))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .padding(.horizontal, 4)
            .foregroundStyle(primary ? ArcadeSkin.color(0x18121e) : tint)
            .background { shape.fill(primary ? tint : tint.opacity(0.075)) }
            .overlay { shape.strokeBorder(tint.opacity(primary ? 0 : 0.34), lineWidth: 1) }
        }
        .buttonStyle(HomePressStyle())
        .accessibilityLabel("\(mode) \(title)")
        .accessibilityIdentifier(command)
    }

    private var challengeCard: some View {
        let tint = ArcadeSkin.color(0x9ddaef)
        return Button(action: onChallenge) {
            HStack(spacing: 12) {
                Image(systemName: "flag.checkered")
                    .font(.system(size: 15, weight: .heavy))
                    .frame(width: 38, height: 38)
                    .foregroundStyle(tint)
                    .background { PixelCorner(step: 2).fill(tint.opacity(0.13)) }
                VStack(alignment: .leading, spacing: 4) {
                    Text("챌린지").font(.headline.weight(.heavy))
                    Text("미리 쌓인 판 · 3개 테마 · 30개 스테이지")
                        .font(.footnote)
                        .foregroundStyle(secondary)
                }
                Spacer(minLength: 6)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(tint)
            }
            .padding(12)
            .background { PixelCorner(step: 3).fill(ArcadeSkin.color(0x211c32)) }
            .overlay { PixelCorner(step: 3).strokeBorder(tint.opacity(0.38), lineWidth: 1).allowsHitTesting(false) }
        }
        .buttonStyle(HomePressStyle())
        .accessibilityIdentifier("home-challenge")
    }

    private var versusCard: some View {
        Button(action: onVersus) {
            HStack(spacing: 12) {
                Image(systemName: "person.2.fill")
                    .font(.system(size: 15, weight: .heavy))
                    .frame(width: 38, height: 38)
                    .foregroundStyle(mint)
                    .background { PixelCorner(step: 2).fill(mint.opacity(0.13)) }
                VStack(alignment: .leading, spacing: 4) {
                    Text("클래식 1:1").font(.headline.weight(.heavy))
                    Text("실시간 대전 · 상대에게 철갑 줄 보내기").font(.footnote)
                        .foregroundStyle(secondary)
                }
                Spacer(minLength: 6)
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold))
                    .foregroundStyle(mint)
            }
            .padding(12)
            .background { PixelCorner(step: 3).fill(ArcadeSkin.color(0x17272c)) }
            .overlay { PixelCorner(step: 3).strokeBorder(mint.opacity(0.45), lineWidth: 1).allowsHitTesting(false) }
        }
        .buttonStyle(HomePressStyle())
        .accessibilityIdentifier("home-versus")
    }

    private var helpButton: some View {
        Button(action: onHelp) {
            HStack(spacing: 10) {
                Image(systemName: "book.closed")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(ArcadeSkin.lilac)
                Text("게임 방법")
                    .font(.system(.subheadline, design: .default, weight: .semibold))
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(secondary)
            }
            .padding(.horizontal, 13)
            .frame(minHeight: 47)
            .background { PixelCorner(step: 2).fill(ArcadeSkin.color(0x1b1326)) }
            .overlay { PixelCorner(step: 2).strokeBorder(line, lineWidth: 1) }
        }
        .buttonStyle(HomePressStyle())
        .accessibilityIdentifier("home-help")
    }
}

private struct HomePressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.72 : 1)
    }
}

private struct PixelModeMark: View {
    let arcade: Bool
    let tint: Color

    var body: some View {
        Canvas { context, _ in
            let coords = arcade ? [(1,0),(1,1),(0,1),(1,2),(2,2)] : [(1,0),(0,1),(1,1),(2,1)]
            for (x, y) in coords {
                let rect = CGRect(x: 8 + x * 8, y: 8 + y * 8, width: 7, height: 7)
                context.fill(Path(rect), with: .color(tint.opacity(0.85)))
                context.fill(Path(CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: 1)),
                             with: .color(.white.opacity(0.62)))
            }
        }
        .background { PixelCorner(step: 2).fill(tint.opacity(0.09)) }
        .overlay { PixelCorner(step: 2).strokeBorder(tint.opacity(0.33), lineWidth: 1) }
    }
}

/// Original, resolution-independent pixel illustration. Each feature snaps to
/// the artwork's 344 × 188 point virtual grid instead of using external art.
private struct PixelHeroArtwork: View {
    private let font: [Character: [String]] = [
        "P": ["11110","10001","10001","11110","10000","10000","10000"],
        "I": ["11111","00100","00100","00100","00100","00100","11111"],
        "X": ["10001","10001","01010","00100","01010","10001","10001"],
        "E": ["11111","10000","10000","11110","10000","10000","11111"],
        "L": ["10000","10000","10000","10000","10000","10000","11111"],
        "T": ["11111","00100","00100","00100","00100","00100","00100"],
        "R": ["11110","10001","10001","11110","10100","10010","10001"],
        "S": ["01111","10000","10000","01110","00001","00001","11110"]
    ]

    var body: some View {
        Canvas { target, size in
            var ctx = target
            ctx.scaleBy(x: size.width / 344, y: size.height / 188)
            ctx.fill(Path(CGRect(x: 0, y: 0, width: 344, height: 188)),
                     with: .linearGradient(.init(colors: [color(0x231433), color(0x100e1e), color(0x241339)]),
                                           startPoint: CGPoint(x: 75, y: 0), endPoint: CGPoint(x: 290, y: 188)))
            skyline(ctx)

            // Background stars and pixel contrails converge on the block stack.
            for (x, y, side) in [(24,21,2),(92,34,2),(160,21,2),(184,54,3),(207,20,2),(224,56,2),
                                 (268,22,2),(319,31,3),(176,114,2),(310,103,2),(288,48,2),(328,111,2)] {
                rect(ctx, x, y, side, side, color(0xd9b6f9).opacity(0.34))
            }
            for (x, y, tone) in [(215,44,0x79f5d4),(327,53,0xfbd58e),(185,101,0xea91f6),(310,16,0xddb4f8)] {
                rect(ctx, x-4, y, 9, 1, color(tone).opacity(0.83))
                rect(ctx, x, y-4, 1, 9, color(tone).opacity(0.83))
                rect(ctx, x-1, y-1, 3, 3, color(tone))
            }
            for (x, y, h, shade) in [(236,25,28,0x518a88),(251,13,41,0x637684),(266,37,23,0x577591),
                                     (292,63,30,0x684273),(306,72,27,0x744f83),(319,75,21,0x744f83)] {
                rect(ctx, x, y, 2, h, color(shade).opacity(0.44))
            }

            piece(ctx, [(0,0),(1,0),(2,0),(3,0)], origin: (228,54), pitch: 15, fill: 0x39a89f, shine: 0xaaefdf)
            piece(ctx, [(0,0),(0,1),(1,1),(2,1)], origin: (254,82), pitch: 15, fill: 0x9651db, shine: 0xe7b5fb)
            piece(ctx, [(1,0),(0,1),(1,1),(2,1)], origin: (199,112), pitch: 15, fill: 0xe49737, shine: 0xffe2a2)
            piece(ctx, [(0,0),(1,0),(0,1),(1,1)], origin: (293,107), pitch: 15, fill: 0xda667e, shine: 0xffaabd)
            piece(ctx, [(1,0),(2,0),(0,1),(1,1)], origin: (243,120), pitch: 15, fill: 0x4e9f98, shine: 0xa3e8cd)
            piece(ctx, [(0,0),(1,0),(2,0),(2,1)], origin: (278,134), pitch: 15, fill: 0x7061bd, shine: 0xc4aae9)
            piece(ctx, [(0,0),(0,1),(1,1),(2,1)], origin: (198,142), pitch: 15, fill: 0x5b49a2, shine: 0xbda4ed)
            title(ctx)
        }
    }

    private func skyline(_ c: GraphicsContext) {
        // Stepped silhouettes suggest a vaporwave cabinet city, not a game board.
        let towers = [(0,150,15),(14,143,23),(36,157,18),(53,147,32),(85,163,29),(112,152,33),(143,144,18),
                      (161,155,27),(187,134,16),(201,147,28),(228,129,18),(245,144,29),(272,129,25),(296,143,20),(315,125,29)]
        for (x,y,w) in towers {
            rect(c, x, y+5, w, 188-y, color(0x2c1c41))
            rect(c, x+3, y, max(0,w-6), 8, color(0x2c1c41))
        }
        for (x,y) in [(8,165),(20,159),(68,169),(96,167),(150,153),(178,170),(196,145),(234,139),(263,157),(320,141)] {
            rect(c, x, y, 3, 2, color(0x785da2).opacity(0.48))
        }
        for y in [150,159,171,186] {
            rect(c, 0, y, 344, 1, color(0xac7ac6).opacity(0.20))
        }
        rect(c, 1, 174, 343, 2, color(0x694586))
        rect(c, 1, 177, 343, 1, color(0xd989cd).opacity(0.34))
        rect(c, 190, 174, 137, 2, color(0xb584e8).opacity(0.65))
    }

    private func title(_ c: GraphicsContext) {
        rect(c, 18, 48, 24, 2, color(0x73e5ca))
        rect(c, 45, 48, 6, 2, color(0x537d82))
        lettering(c, "PIXEL", x: 18, y: 61, scale: 3, shadow: 0x36535c, ink: 0x95efdd)
        lettering(c, "TETRIS", x: 18, y: 91, scale: 4, shadow: 0x6c4386, ink: 0xfff1fc)

        let label = Text("블록을 쌓는 두 가지 방법")
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(color(0xe4caeb))
        c.draw(label, at: CGPoint(x: 19, y: 137), anchor: .leading)
        rect(c, 19, 159, 100, 1, color(0x7c6092).opacity(0.74))
        for (index, shade) in [0x80ebcf,0xcc9df9,0xffbd62,0xe77b94].enumerated() {
            rect(c, 19 + index*8, 164, 5, 3, color(shade))
        }
    }

    private func lettering(_ c: GraphicsContext, _ word: String, x: Int, y: Int,
                           scale: Int, shadow: Int, ink: Int) {
        for (column, letter) in word.enumerated() {
            guard let glyph = font[letter] else { continue }
            for (gy, row) in glyph.enumerated() {
                for (gx, dot) in row.enumerated() where dot == "1" {
                    let u = x + (column*6+gx)*scale
                    let v = y + gy*scale
                    rect(c, u+2, v+3, scale, scale, color(shadow))
                }
            }
        }
        for (column, letter) in word.enumerated() {
            guard let glyph = font[letter] else { continue }
            for (gy, row) in glyph.enumerated() {
                for (gx, dot) in row.enumerated() where dot == "1" {
                    rect(c, x + (column*6+gx)*scale, y + gy*scale, scale, scale, color(ink))
                }
            }
        }
    }

    private func piece(_ c: GraphicsContext, _ tiles: [(Int,Int)], origin: (Int,Int), pitch: Int, fill: Int, shine: Int) {
        for (column,row) in tiles {
            let x = origin.0 + column*pitch
            let y = origin.1 + row*pitch
            rect(c, x+2, y+3, pitch, pitch, color(0x080712).opacity(0.78))
        }
        for (column,row) in tiles {
            let x = origin.0 + column*pitch
            let y = origin.1 + row*pitch
            rect(c, x, y, pitch-1, pitch-1, color(fill))
            rect(c, x, y, pitch-1, 2, color(shine))
            rect(c, x, y+2, 2, pitch-3, color(shine).opacity(0.52))
            rect(c, x+2, y+pitch-3, pitch-3, 2, color(0x110d20).opacity(0.56))
            rect(c, x+pitch-3, y+2, 2, pitch-5, color(0x110d20).opacity(0.34))
            rect(c, x+4, y+4, 2, 2, color(shine).opacity(0.35))
        }
    }

    private func rect(_ c: GraphicsContext, _ x: Int, _ y: Int, _ width: Int, _ height: Int, _ ink: Color) {
        c.fill(Path(CGRect(x: x, y: y, width: width, height: height)), with: .color(ink))
    }

    private func color(_ hex: Int) -> Color { ArcadeSkin.color(hex) }
}
