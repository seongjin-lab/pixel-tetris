import SwiftUI

enum HomeMode: Int, CaseIterable, Identifiable {
    case classic, arcade, challenge, versus
    var id: Int { rawValue }

    static let lastPlayedKey = "lastPlayedHomeModeV1"
    static var lastPlayed: Self {
        let key = UserDefaults.standard.string(forKey: lastPlayedKey)
        return allCases.first { $0.key == key } ?? .classic
    }

    func offset(_ step: Int) -> Self {
        let count = Self.allCases.count
        return Self.allCases[((rawValue + step) % count + count) % count]
    }


    var key: String {
        switch self {
        case .classic: "classic"
        case .arcade: "arcade"
        case .challenge: "challenge"
        case .versus: "versus"
        }
    }

    var title: String {
        switch self {
        case .classic: L10n.home("클래식")
        case .arcade: L10n.home("아케이드")
        case .challenge: L10n.home("챌린지")
        case .versus: L10n.home("클래식 1:1")
        }
    }

    var detail: String {
        switch self {
        case .classic: L10n.home("기본 블록 7종")
        case .arcade: L10n.home("블록 30종 · 폭탄과 모래")
        case .challenge: L10n.home("3개 테마 · 30개 스테이지")
        case .versus: L10n.home("실시간 대전")
        }
    }

    var accent: Color {
        switch self {
        case .classic: ArcadeSkin.color(0x80ebcf)
        case .arcade: ArcadeSkin.amber
        case .challenge: ArcadeSkin.color(0xff746d)
        case .versus: ArcadeSkin.lilac
        }
    }

    var glyph: String {
        switch self {
        case .classic: "square.grid.2x2.fill"
        case .arcade: "bolt.square.fill"
        case .challenge: "flag.checkered"
        case .versus: "person.2.fill"
        }
    }
}

struct MainMenuView: View {
    @Binding var selectedMode: HomeMode
    let previewEnabled: Bool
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
    let onProfile: () -> Void

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var page = 1
    @State private var pagerGeneration = 0

    var body: some View {
        VStack(spacing: 0) {
            header
                .frame(maxWidth: 456)
                .padding(.horizontal, 18)
                .padding(.top, 3)

            HomeWordmark()
                .aspectRatio(23.0 / 5, contentMode: .fit)
                .frame(maxWidth: 415)
                .padding(.horizontal, 24)
                .padding(.top, 10)
                .padding(.bottom, 15)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(L10n.home("픽셀 테트리스"))
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("home-logo")

            carousel

            pagination
                .padding(.top, 7)
                .padding(.bottom, 8)

        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            ZStack {
                ArcadeSkin.color(0x110e19)
                RadialGradient(colors: [selectedMode.accent.opacity(0.105), .clear],
                               center: .bottom, startRadius: 34, endRadius: 420)
            }
            .ignoresSafeArea()
        }
        .foregroundStyle(ArcadeSkin.ink)
    }

    private var carousel: some View {
        let modes = HomeMode.allCases
        let repeated = [modes[modes.count - 1]] + modes + [modes[0]]
        return TabView(selection: $page) {
            ForEach(repeated.indices, id: \.self) { index in
                panel(repeated[index], centered: page == index)
                    .frame(maxWidth: 411, maxHeight: 590)
                    .padding(.horizontal, 22)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .accessibilityHidden(page != index)
                    .tag(index)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .id(pagerGeneration)
        .onAppear {
            page = selectedMode.rawValue + 1
        }
        .onChange(of: page) { _, index in
            if repeated.indices.contains(index) { selectedMode = repeated[index] }
        }
        .task(id: page) {
            let edge = page
            guard edge == 0 || edge == repeated.count - 1 else { return }
            // Reset invisibly to the identical real page after the native swipe settles.
            do {
                try await Task.sleep(for: .milliseconds(260))
                guard page == edge else { return }
                var transaction = Transaction(animation: nil)
                transaction.disablesAnimations = true
                withTransaction(transaction) { page = edge == 0 ? modes.count : 1 }
            } catch { }
        }
    }

    private var header: some View {
        HStack(spacing: 7) {
            headerButton("book.closed", label: L10n.home("게임 방법"), id: "home-help", tint: ArcadeSkin.lilac, action: onHelp)
            HStack(spacing: 4) {
                CoinTileMark().frame(width: 27, height: 27).accessibilityHidden(true)
                Text(coins, format: .number)
                    .font(.system(size: 15, weight: .heavy, design: .monospaced))
                    .lineLimit(1).minimumScaleFactor(0.8)
            }
            .foregroundStyle(ArcadeSkin.amber)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(L10n.home("보유 코인 %lld", Int64(coins)))
            .accessibilityIdentifier("home-coins")

            Spacer(minLength: 0)
            HStack(spacing: 5) {
                headerButton("storefront", label: L10n.home("상점"), id: "home-shop", tint: ArcadeSkin.amber, action: onShop)
                headerButton("person.crop.circle", label: L10n.content("내 정보"), id: "home-profile", tint: ArcadeSkin.color(0xa5e9d6), action: onProfile)
                headerButton("gearshape", label: L10n.home("환경설정"), id: "home-settings", tint: ArcadeSkin.ink, action: onSettings)
            }
        }
    }

    private func headerButton(_ icon: String, label: String, id: String, tint: Color,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(tint)
        }
        .buttonStyle(HomeKeycapStyle(tint: tint))
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }

    private func panel(_ mode: HomeMode, centered: Bool) -> some View {
        let edge = PixelCorner(step: 5)
        return GeometryReader { proxy in
            ZStack(alignment: .bottomLeading) {
                ArcadeSkin.color(0x1b152a)
                HomeModePreview(mode: mode, isActive: previewEnabled && centered && scenePhase == .active)
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    .opacity(0.55)
                    .accessibilityHidden(true)
                LinearGradient(stops: [
                    .init(color: .clear, location: 0.42),
                    .init(color: ArcadeSkin.color(0x12101b).opacity(0.55), location: 0.72),
                    .init(color: ArcadeSkin.color(0x12101b).opacity(0.66), location: 1)
                ], startPoint: .top, endPoint: .bottom)
                    .allowsHitTesting(false)
                if centered {
                    cardActions(mode)
                        .frame(maxWidth: 239)
                        .padding(.horizontal, 18)
                        .frame(width: proxy.size.width, height: proxy.size.height, alignment: .center)
                }
                VStack(alignment: .leading, spacing: 5) {
                    HStack(alignment: .center, spacing: 9) {
                        Image(systemName: mode.glyph)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(mode.accent)
                            .frame(width: 30, height: 30)
                            .background { PixelCorner(step: 2).fill(mode.accent.opacity(0.13)) }
                            .accessibilityHidden(true)
                        Text(mode.title)
                            .font(.system(.title2, design: .monospaced, weight: .heavy))
                            .lineLimit(1).minimumScaleFactor(0.65)
                            .accessibilityAddTraits(.isHeader)
                            .accessibilityIdentifier("home-mode-title-" + mode.key)
                        Spacer(minLength: 0)
                        if mode == .classic || mode == .arcade {
                            bestRecord(mode)
                                .frame(maxWidth: proxy.size.width * 0.43, alignment: .trailing)
                                .fixedSize(horizontal: false, vertical: true)
                                .layoutPriority(1)
                        }
                    }
                    Text(mode.detail)
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(ArcadeSkin.ink.opacity(0.77))
                        .lineLimit(2)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, max(38, min(82, proxy.size.height * 0.13)))
            }
            .clipShape(edge)
            .overlay {
                edge.strokeBorder(mode.accent.opacity(0.49), lineWidth: 1)
                    .allowsHitTesting(false)
            }
            .overlay {
                edge.inset(by: 5).strokeBorder(mode.accent.opacity(0.09), lineWidth: 1)
                    .allowsHitTesting(false)
            }
        }
        .shadow(color: .black.opacity(0.28), radius: 9, y: 5)
    }

    private func bestRecord(_ mode: HomeMode) -> some View {
        VStack(alignment: .trailing, spacing: 2) {
            Text(L10n.home("최고 기록"))
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(ArcadeSkin.ink.opacity(0.90))
                .lineLimit(1).minimumScaleFactor(0.70)
            Text(mode == .classic ? classicBest : arcadeBest, format: .number)
                .font(.system(size: 26, weight: .heavy, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(mode.accent)
                .lineLimit(1).minimumScaleFactor(0.46)
        }
        .shadow(color: .black.opacity(0.65), radius: 2, y: 1)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(mode == .classic ? "start-best" : "startMix-best")
    }

    private var pagination: some View {
        HStack(spacing: 1) {
            ForEach(HomeMode.allCases) { mode in
                Button {
                    // A direct jump can span three pages. Recreate the native pager at
                    // its new initial page instead of animating through sentinel pages.
                    var transaction = Transaction(animation: nil)
                    transaction.disablesAnimations = true
                    withTransaction(transaction) {
                        page = mode.rawValue + 1
                        selectedMode = mode
                        pagerGeneration &+= 1
                    }
                } label: {
                    Capsule()
                        .fill(selectedMode == mode ? mode.accent : ArcadeSkin.ink.opacity(0.23))
                        .frame(width: selectedMode == mode ? 21 : 6, height: 5)
                        .frame(width: 37, height: 37)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(mode.title)
                .accessibilityAddTraits(selectedMode == mode ? .isSelected : [])
                .accessibilityIdentifier("home-mode-" + mode.key)
            }
        }
    }

    @ViewBuilder
    private func cardActions(_ mode: HomeMode) -> some View {
        switch mode {
        case .classic, .arcade:
            let classic = mode == .classic
            let hasSave = classic ? hasClassicSave : hasArcadeSave
            let start = classic ? "start" : "startMix"
            let resume = classic ? "resume" : "resumeMix"
            VStack(spacing: 8) {
                actionButton(hasSave ? L10n.home("이어하기") : L10n.home("새 게임"), mode: mode,
                             icon: "play.fill", id: hasSave ? resume : start, primary: true) {
                    onAction(hasSave ? resume : start)
                }
                if hasSave {
                    actionButton(L10n.home("새 게임"), mode: mode, icon: "plus", id: start, primary: false) {
                        onAction(start)
                    }
                }
            }
        case .challenge:
            actionButton(L10n.home("스테이지 선택"), mode: mode, icon: "flag.fill", id: "home-challenge", primary: true, action: onChallenge)
        case .versus:
            actionButton(L10n.home("대전 로비"), mode: mode, icon: "person.2.fill", id: "home-versus", primary: true, action: onVersus)
        }
    }

    private func actionButton(_ label: String, mode: HomeMode, icon: String, id: String, primary: Bool,
                              action: @escaping () -> Void) -> some View {
        let shape = PixelCorner(step: 3)
        let color = mode.accent
        return Button(action: action) {
            Label(label, systemImage: icon)
                .font(.system(primary ? .headline : .subheadline, design: .monospaced, weight: .heavy))
                .lineLimit(1).minimumScaleFactor(0.67)
                .padding(.horizontal, 8)
                .frame(maxWidth: .infinity, minHeight: primary ? 54 : 44)
                .foregroundStyle(primary ? ArcadeSkin.backdrop : color)
                .background { shape.fill(primary ? color : ArcadeSkin.color(0x171220)) }
                .overlay { shape.strokeBorder(color.opacity(primary ? 0 : 0.61), lineWidth: 1) }
                .shadow(color: .black.opacity(primary ? 0.45 : 0.27), radius: 6, y: 3)
        }
        .buttonStyle(HomePressStyle())
        .accessibilityLabel("\(mode.title) \(label)")
        .accessibilityIdentifier(id)
    }

}

/// Low 2C keycap: a neutral face moves over a fixed colored base.
private struct HomeKeycapStyle: ButtonStyle {
    let tint: Color
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let key = PixelCorner(step: 2)
        return ZStack {
            key.fill(.black.opacity(0.75))
                .frame(width: 38, height: 29).offset(y: 5)
            key.fill(tint.opacity(0.48))
                .frame(width: 38, height: 29).offset(y: 4)
            ZStack(alignment: .top) {
                key.fill(ArcadeSkin.color(configuration.isPressed ? 0x32283c : 0x211a2b))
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

private struct HomePressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.73 : 1)
    }
}

/// The same single-line block letters as the A1 icon, without an icon background.
struct HomeWordmark: View {
    @Environment(\.displayScale) private var displayScale
    private let glyphs: [Character:[String]] = [
        "T":["111","010","010","010","010"], "E":["111","100","110","100","111"],
        "R":["110","101","110","101","101"], "I":["111","010","010","010","111"],
        "S":["111","100","111","001","111"]
    ]
    private let inks = [0x26c6da,0xcc7cf4,0xffd553,0x63d98b,0x26c6da,0xff6786]
    private let shine = [0xa0f2ff,0xedd0ff,0xffefae,0xb8f9bf,0xa0f2ff,0xffbdc9]

    var body: some View {
        Canvas { c, size in
            let pitch = min(size.width / 23, size.height / 5)
            let x0 = (size.width - pitch * 23) / 2, y0 = (size.height - pitch * 5) / 2
            for (i, character) in "TETRIS".enumerated() {
                guard let glyph = glyphs[character] else { continue }
                for (row, pattern) in glyph.enumerated() {
                    for (column, bit) in pattern.enumerated() where bit == "1" {
                        PixelBlockSprite.draw(c, in: CGRect(x: x0 + CGFloat(i * 4 + column) * pitch,
                                                             y: y0 + CGFloat(row) * pitch,
                                                             width: pitch, height: pitch),
                                              fill: ArcadeSkin.color(inks[i]), shine: ArcadeSkin.color(shine[i]),
                                              scale: displayScale)
                    }
                }
            }
        }
    }
}

/// Original, resolution-independent pixel illustration. Each feature snaps to
/// the artwork's 344 × 188 point virtual grid instead of using external art.
struct PixelHeroArtwork: View {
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

    @Environment(\.displayScale) private var displayScale
    private static let gameFill = [0x26c6da, 0x6486ff, 0xffa44b, 0xffd553, 0x63d98b, 0xcc7cf4, 0xff6786]
    private static let gameShine = [0xa0f2ff, 0xb4c6ff, 0xffd39b, 0xffefae, 0xb8f9bf, 0xedd0ff, 0xffbdc9]

    var body: some View {
        Canvas { context, size in
            guard size.width > 0, size.height > 0 else { return }
            let sx = size.width / 344, sy = size.height / 188
            let pixelScale = max(1, min(sx, sy) * displayScale)
            var c = context
            c.scaleBy(x: sx, y: sy)
            rect(c, 0, 0, 344, 188, color(0x131022))
            rect(c, 178, 0, 166, 188, color(0x191329))
            for x in stride(from: 187, through: 330, by: 22) {
                for y in stride(from: 12, through: 182, by: 22) {
                    rect(c, x, y, 2, 2, color(0x493650).opacity(0.74))
                }
            }

            lettering(c, "PIXEL", x: 19, y: 64, scale: 3, shadow: 0x52356b, ink: 0x95efdd)
            lettering(c, "TETRIS", x: 19, y: 94, scale: 4, shadow: 0x52356b, ink: 0xfff1fc)
            rect(c, 277, 9, 2, 15, color(0x42626b))
            rect(c, 283, 4, 1, 14, color(0x42626b))

            piece(c, [(0,0),(0,1),(0,2),(0,3)], x: 269, y: 24, id: 1, scale: pixelScale)
            piece(c, [(0,0),(1,0),(0,1),(1,1)], x: 202, y: 134, id: 4, scale: pixelScale)
            piece(c, [(1,0),(0,1),(1,1),(2,1)], x: 247, y: 134, id: 6, scale: pixelScale)
            piece(c, [(0,0),(1,0),(1,1),(2,1)], x: 202, y: 90, id: 7, scale: pixelScale)
            rect(c, 178, 180, 166, 2, color(0x674d81).opacity(0.82))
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
                    rect(c, u+1, v+2, scale, scale, color(shadow))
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

    private func piece(_ c: GraphicsContext, _ cells: [(Int, Int)], x: Int, y: Int,
                       id: Int, scale: CGFloat) {
        for (column, row) in cells {
            PixelBlockSprite.draw(c, in: CGRect(x: x + column * 22, y: y + row * 22,
                                                  width: 22, height: 22),
                                  fill: color(Self.gameFill[id - 1]), shine: color(Self.gameShine[id - 1]), scale: scale)
        }
    }

    private func rect(_ c: GraphicsContext, _ x: Int, _ y: Int, _ width: Int, _ height: Int, _ ink: Color) {
        c.fill(Path(CGRect(x: x, y: y, width: width, height: height)), with: .color(ink))
    }

    private func color(_ hex: Int) -> Color { ArcadeSkin.color(hex) }
}
