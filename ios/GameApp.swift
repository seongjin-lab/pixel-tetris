import AVFoundation
import Combine
import SwiftUI
import UIKit

private let backdrop = ArcadeSkin.backdrop
private let well = ArcadeSkin.well
private let ink = ArcadeSkin.ink
private let accent = ArcadeSkin.lilac
private let frameColor = ArcadeSkin.seam
private let gold = ArcadeSkin.amber

private let fills = [0x26c6da, 0x6486ff, 0xffa44b, 0xffd553, 0x63d98b, 0xcc7cf4, 0xff6786, 0xd0dff0, 0xde7760, 0x95b351, 0xdf5b49, 0xab6c34].map { Color(rgb: $0) }
private let edges = [0xa0f2ff, 0xb4c6ff, 0xffd39b, 0xffefae, 0xb8f9bf, 0xedd0ff, 0xffbdc9, 0xffffff, 0xffbda5, 0xc8e48b, 0xffd090, 0xffd995].map { Color(rgb: $0) }


private enum ArcadeTile {
    static let bomb = 11, sand = 12
    static let clearFlash = 15, clearDim = 16

    static func name(_ id: Int?) -> String? {
        switch id {
        case bomb: return "폭탄"
        case sand: return "모래"
        default: return nil
        }
    }
}

private struct ArcadeImpact: Decodable {
    let trails: [[[Int]]]?
    let bombs: [BombBurst]?
}

private struct BombBurst: Decodable {
    let center: [Int]
    let cells: [[Int]]
    let debris: [[Int]]?
    let wave: Int?

    var delay: TimeInterval { min(0.32, Double(wave ?? 0) * 0.075) }
}

private extension Color {
    init(rgb: Int) {
        self.init(red: Double((rgb >> 16) & 255) / 255,
                  green: Double((rgb >> 8) & 255) / 255,
                  blue: Double(rgb & 255) / 255)
    }
}

private struct Frame: Decodable {
    let feedback: String
    let mixed: Bool

    let cells, next, nextTiles: [Int]
    let nextPower: Int?
    let score, level, combo, comboPoints, multi, linePoints: Int
    let paused, over, bright: Bool
    let sounds: [String]?
    let drop: DropFrame?
    let impact: ArcadeImpact?
}

private struct DropFrame: Decodable {
    let id: Int
    let cells: [[Int]]
    let tiles: [Int]
    let offset: CGFloat
}

@main
struct PixelTetrisApp: App {
    init() {
        // Explicit maintenance launch only; installing or updating never resets records.
        if ProcessInfo.processInfo.arguments.contains("--reset-local-best-scores") {
            UserDefaults.standard.set(0, forKey: "classicHighScore")
            UserDefaults.standard.set(0, forKey: "mixHighScore")
            print("Pixel Tetris: both local best scores reset")
        }
    }

    var body: some Scene {
        WindowGroup { GameView().preferredColorScheme(.dark) }
    }
}

private struct GameView: View {
    private enum Popup {
        case settings, help, paused, gameOver
    }

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.displayScale) private var displayScale
    @State private var frame: Frame?
    @State private var sandTrails: [[[Int]]] = []
    @State private var sandStarted = Date.distantPast
    @State private var blastBursts: [BombBurst] = []
    @State private var blastStarted = Date.distantPast
    private let sandImpactDuration: TimeInterval = 0.24
    @State private var movementFeedback = MovementFeedback()
    @State private var rotationFeedback = UIImpactFeedbackGenerator(style: .light)
    @State private var landingFeedback = UIImpactFeedbackGenerator(style: .medium)
    @State private var blastFeedback = UIImpactFeedbackGenerator(style: .heavy)
    @State private var clearFeedback = UINotificationFeedbackGenerator()
    @StateObject private var clock = GameClock()
    @StateObject private var audio = GameAudio()
    private let decoder = JSONDecoder()
    @AppStorage("classicHighScore") private var classicBest = 0
    @State private var hasSavedGame = false
    @State private var hasSavedMix = false
    @AppStorage("mixHighScore") private var mixBest = 0
    @State private var requestedPopup: Popup?
    @State private var resumeAfterSettings = false
    @AppStorage("soundEnabled") private var soundEnabled = true

    var body: some View {
        Group {
            if frame == nil {
                MainMenuView(classicBest: classicBest, arcadeBest: mixBest,
                             hasClassicSave: hasSavedGame, hasArcadeSave: hasSavedMix,
                             onAction: action, onSettings: openSettings,
                             onHelp: { requestedPopup = .help })
            } else {
                gameplayScreen
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .allowsHitTesting(activePopup == nil)
        .accessibilityHidden(activePopup != nil)
        .overlay {
            if let popup = activePopup {
                popupLayer(popup).ignoresSafeArea()
            }
        }
        .background(backdrop.ignoresSafeArea())
        .onAppear {
            let directory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            if let directory {
                let saveDir = directory.appendingPathComponent("pixel-tetris", isDirectory: true)
                saveDir.appendingPathComponent("classic-run-v1.json").path.withCString { PTSetSavePath(0, $0) }
                saveDir.appendingPathComponent("mix-run-v1.json").path.withCString { PTSetSavePath(1, $0) }
            }
            refreshContinues()
            audio.prepare()
            movementFeedback.prepare()
            rotationFeedback.prepare()
            landingFeedback.prepare()
            blastFeedback.prepare()
            clearFeedback.prepare()
            clock.start { action("tick") }
            if frame != nil { clock.schedule(after: PTNextTick()) }
        }
        .task(id: sandStarted) {
            guard !sandTrails.isEmpty else { return }
            let duration = max(0, sandStarted.timeIntervalSinceNow) + sandImpactDuration
            do {
                try await Task.sleep(for: .seconds(duration))
                sandTrails = []
            } catch { }
        }
        .task(id: blastStarted) {
            guard !blastBursts.isEmpty else { return }
            let duration = (blastBursts.map(\.delay).max() ?? 0) + PixelBlast.duration
            do {
                try await Task.sleep(for: .seconds(duration))
                blastBursts = []
            } catch { }
        }
        .onDisappear { clock.stop(); audio.stop() }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active {
                action("background")
                clock.schedule(after: -1)
                audio.stop()
            }
        }
    }

    private var gameplayScreen: some View {
        GeometryReader { geometry in
            let availableWidth = min(510, max(64, geometry.size.width - 18))
            let cabinetHeight = min(max(150, geometry.size.height - 12), availableWidth * 2.22)
            let touchPadHeight = min(152, max(112, cabinetHeight * 0.19))
            // Keep the cabinet width and gesture sensitivity from the previous layout.
            let referenceBoardHeight = max(20, cabinetHeight - 58 - 78 - 26)
            let gestureCell = max(1, min((availableWidth - 24) / 10, referenceBoardHeight / 20).rounded(.down))
            let cabinetWidth = min(availableWidth, max(318, gestureCell * 10 + 66))
            let sidebarWidth = min(80, max(62, cabinetWidth * 0.205))
            let sidebarGap: CGFloat = 8
            let gridWidth = cabinetWidth - 24 - sidebarWidth - sidebarGap
            let toolbarHeight: CGFloat = 44
            let gridHeight = cabinetHeight - touchPadHeight - toolbarHeight - 26
            let cell = max(1, min(gridWidth / 10, gridHeight / 20).rounded(.down))
            let boardHeight = cell * 20
            let rim = PixelCorner(step: 4)

            VStack(spacing: 5) {
                iconButton("gearshape.fill", "환경설정") { openSettings() }
                    .accessibilityIdentifier("hud-settings")
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .frame(height: toolbarHeight)

                VStack(spacing: 5) {
                    board(cell)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .overlay(alignment: .trailing) {
                            sidebar
                                .frame(width: sidebarWidth, height: boardHeight)
                                .allowsHitTesting(false)
                        }
                    touchPad.frame(height: touchPadHeight)
                }
                .overlay {
                    // The board, sidebar and lower pad share one uninterrupted touch surface.
                    if acceptsTouch {
                        BoardTouchSurface(cell: gestureCell) { action($0) }
                    }
                }
            }
            .frame(width: cabinetWidth - 24)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background {
                rim.fill(ArcadeSkin.color(0x21152c).opacity(0.34))
                rim.inset(by: 3).strokeBorder(ArcadeSkin.seam.opacity(0.27), lineWidth: 1)
            }
            .overlay {
                rim.strokeBorder(ArcadeSkin.seam, lineWidth: 2)
                    .allowsHitTesting(false)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background {
            GeometryReader { viewport in
                Image("DuskValley")
                    .resizable()
                    .interpolation(.none)
                    .scaledToFill()
                    .frame(width: viewport.size.width, height: viewport.size.height)
                    .clipped()
                    .overlay {
                        LinearGradient(stops: [
                            .init(color: .black.opacity(0.18), location: 0),
                            .init(color: .black.opacity(0.05), location: 0.40),
                            .init(color: .black.opacity(0.25), location: 1)
                        ], startPoint: .top, endPoint: .bottom)
                    }
            }
            .ignoresSafeArea()
            .accessibilityHidden(true)
            .allowsHitTesting(false)
        }
    }

    private var activePopup: Popup? {
        if let requestedPopup { return requestedPopup }
        if frame?.over == true { return .gameOver }
        if frame?.paused == true { return .paused }
        return nil
    }

    private func popupLayer(_ popup: Popup) -> some View {
        GeometryReader { screen in
            ZStack {
                Color.black.opacity(0.68)
                    .contentShape(Rectangle())
                    .onTapGesture { dismissPopup(popup) }
                    .accessibilityHidden(true)
                popupContent(popup, height: screen.size.height)
                    .frame(width: min(344, screen.size.width - 40))
                    .position(x: screen.size.width / 2, y: screen.size.height / 2)
            }
        }
    }

    private func dismissPopup(_ popup: Popup) {
        switch popup {
        case .settings: closeSettings()
        case .help: requestedPopup = nil
        case .paused: action("pause")
        case .gameOver: showMenu()
        }
    }

    @ViewBuilder
    private func popupContent(_ popup: Popup, height: CGFloat) -> some View {
        switch popup {
        case .settings:
            popupCard("환경설정", icon: "gearshape.fill", id: "settings", close: { closeSettings() }) {
                settingsRow("효과음", icon: soundEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill",
                            detail: soundEnabled ? "켜짐" : "꺼짐", id: "settings-sound") {
                    soundEnabled.toggle()
                }
                if frame != nil {
                    settingsRow("다시 시작", icon: "arrow.counterclockwise", id: "settings-restart") {
                        action("restart")
                        closeSettings(resuming: false)
                    }
                    settingsRow("메인 화면", icon: "house.fill", id: "settings-menu") {
                        showMenu()
                        closeSettings(resuming: false)
                    }
                }
            }
        case .help:
            popupCard("게임 방법", icon: "questionmark.circle", id: "help", close: { requestedPopup = nil }) {
                ViewThatFits(in: .vertical) {
                    HowToPlayView().fixedSize(horizontal: false, vertical: true)
                    ScrollView {
                        HowToPlayView()
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .scrollBounceBehavior(.basedOnSize)
                }
                .frame(maxHeight: min(518, max(160, height - 165)))
            }
        case .paused:
            popupCard("일시정지", icon: "pause.fill", id: "pause") {
                settingsRow("계속하기", icon: "play.fill", id: "pause", prominent: true) {
                    action("pause")
                }
                settingsRow("메인 화면", icon: "house.fill", id: "pause-menu") {
                    showMenu()
                }
            }
        case .gameOver:
            if let ended = frame {
                popupCard("게임 종료", icon: "flag.checkered", id: "game-over") {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("최종 점수")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(ink.opacity(0.65))
                            Text(ended.score, format: .number)
                                .font(.system(.largeTitle, design: .monospaced).weight(.heavy))
                                .foregroundStyle(ink)
                                .lineLimit(1)
                                .minimumScaleFactor(0.46)
                                .accessibilityIdentifier("game-over-score")
                            bestRecord(ended.mixed ? mixBest : classicBest, id: "game-over-best")
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 4)
                    .padding(.bottom, 6)
                    settingsRow("다시 시작", icon: "arrow.counterclockwise", id: "restart", prominent: true) {
                        action("restart")
                    }
                    settingsRow("메인 화면", icon: "house.fill", id: "game-over-menu") {
                        showMenu()
                    }
                }
            }
        }
    }

    private func popupCard<Content: View>(_ title: String, icon: String, id: String,
                                          close: (() -> Void)? = nil,
                                          @ViewBuilder content: () -> Content) -> some View {
        let rim = PixelCorner(step: 4)
        let layout = VStack(alignment: .leading, spacing: 13) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(accent)
                    .frame(width: 37, height: 37)
                    .background { PixelCorner(step: 2).fill(accent.opacity(0.13)) }
                    .accessibilityHidden(true)
                Text(title)
                    .font(.system(.title3, design: .monospaced).weight(.heavy))
                    .foregroundStyle(ink)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier(id + "-title")
                Spacer(minLength: 0)
                if let close {
                    Button(action: close) {
                        Image(systemName: "xmark")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(ink)
                            .frame(width: 44, height: 44)
                            .background { PixelCorner(step: 2).fill(ArcadeSkin.key.opacity(0.55)) }
                    }
                    .buttonStyle(PixelButton())
                    .accessibilityLabel("닫기")
                    .accessibilityIdentifier(id + "-close")
                }
            }
            Rectangle().fill(frameColor.opacity(0.45)).frame(height: 1)
                .accessibilityHidden(true)
            content()
        }
        .padding(17)
        .frame(maxWidth: .infinity)
        .background {
            rim.fill(LinearGradient(colors: [ArcadeSkin.cabinet, backdrop],
                                    startPoint: .topLeading, endPoint: .bottomTrailing))
            Color.clear.contentShape(Rectangle()).onTapGesture { }
        }
        .overlay {
            rim.strokeBorder(frameColor.opacity(0.9), lineWidth: 1.5)
                .allowsHitTesting(false)
        }
        .shadow(color: .black.opacity(0.60), radius: 25, y: 13)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(id + "-popup")
        return Group {
            if let close {
                layout.accessibilityAction(.escape, close)
            } else {
                layout
            }
        }
    }

    private func openSettings() {
        resumeAfterSettings = frame != nil && frame?.paused == false && frame?.over == false
        if resumeAfterSettings { action("pause") }
        audio.stop()
        requestedPopup = .settings
    }

    private func closeSettings(resuming: Bool = true) {
        let shouldResume = resuming && resumeAfterSettings && scenePhase == .active && frame?.paused == true
        resumeAfterSettings = false
        requestedPopup = nil
        if shouldResume { action("pause") }
    }

    private func settingsRow(_ label: String, icon: String, detail: String? = nil,
                             id: String, prominent: Bool = false, action: @escaping () -> Void) -> some View {
        let shape = PixelCorner(step: 2)
        return Button(action: action) {
            HStack(spacing: 8) {
                Label(label, systemImage: icon)
                    .labelStyle(.titleAndIcon)
                    .lineLimit(1)
                Spacer(minLength: 0)
                if let detail {
                    Text(detail)
                        .font(.system(size: 11, weight: .heavy, design: .monospaced))
                        .foregroundStyle(soundEnabled ? accent : ink.opacity(0.65))
                        .accessibilityHidden(true)
                }
            }
            .font(.system(size: 14, weight: .semibold, design: .monospaced))
            .foregroundStyle(prominent ? backdrop : ink)
            .padding(.horizontal, 9)
            .frame(minHeight: 44)
            .background { shape.fill(prominent ? accent : ArcadeSkin.key.opacity(0.55)) }
            .overlay { shape.strokeBorder(prominent ? accent : frameColor, lineWidth: 1).allowsHitTesting(false) }
        }
        .buttonStyle(PixelButton())
        .accessibilityValue(detail ?? "")
        .accessibilityIdentifier(id)
    }

    private func board(_ cell: CGFloat) -> some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60, paused: sandTrails.isEmpty && blastBursts.isEmpty)) { timeline in
            boardCanvas(cell, date: timeline.date)
        }
        .frame(width: 10 * cell, height: 20 * cell)
        .clipped()
        .overlay {
            Rectangle()
                .strokeBorder(ArcadeSkin.seam, lineWidth: 1.5)
                .allowsHitTesting(false)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("게임판")
        .accessibilityIdentifier("arcade-board")
    }

    private func boardCanvas(_ cell: CGFloat, date: Date) -> some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(ArcadeSkin.color(0x131021).opacity(0.78)))
            var dots = Path()
            var accents = Path()
            let dot = max(1, (cell * 0.072 * displayScale).rounded() / displayScale)
            for row in 0..<20 {
                for col in 0..<10 {
                    let x = ((CGFloat(col) + 0.5) * cell * displayScale).rounded() / displayScale
                    let y = ((CGFloat(row) + 0.5) * cell * displayScale).rounded() / displayScale
                    let rect = CGRect(x: x-dot/2, y: y-dot/2, width: dot, height: dot)
                    if col == 4 || col == 5 || row % 5 == 4 { accents.addRect(rect) }
                    else { dots.addRect(rect) }
                }
            }
            context.fill(dots, with: .color(ArcadeSkin.color(0xbc96ca).opacity(0.18)))
            context.fill(accents, with: .color(ArcadeSkin.color(0xcfacd9).opacity(0.24)))

            let elapsed = date.timeIntervalSince(blastStarted)
            let progress = max(0, min(1, date.timeIntervalSince(sandStarted) / sandImpactDuration))
            let animatedSand = Set(sandTrails.compactMap { trail -> Int? in
                guard trail.count > 1, let last = trail.last, progress < 1 else { return nil }
                return last[1] * 10 + last[0]
            })
            for row in 0..<20 {
                for col in 0..<10 {
                    let id = frame?.cells[row * 10 + col] ?? 0
                    if id != 0 && !(id == ArcadeTile.sand && animatedSand.contains(row * 10 + col)) {
                        tile(context, fallingTile([col, row], cell, offset: 0), id)
                    }
                }
            }
            if !sandTrails.isEmpty {
                drawFallingSand(context, cell: cell, trails: sandTrails, progress: progress)
            }
            for burst in blastBursts {
                PixelBlast.draw(context, cell: cell, cells: burst.cells, center: burst.center,
                                debris: burst.debris ?? [], elapsed: elapsed - burst.delay, displayScale: displayScale)
            }
            if let drop = frame?.drop {
                for (i, point) in drop.cells.enumerated() {
                    tile(context, fallingTile(point, cell, offset: drop.offset), drop.tiles[i])
                }
            }
        }
    }

    private func drawFallingSand(_ context: GraphicsContext, cell: CGFloat, trails: [[[Int]]], progress: Double) {
        guard progress < 1 else { return }
        for trail in trails where trail.count > 1 {
            for i in 0..<6 {
                let grainProgress = min(1, max(0, (progress - Double(i) * 0.022) / 0.89))
                let along = pow(grainProgress, 1.4) * Double(trail.count - 1)
                let step = min(trail.count - 2, Int(along))
                let fraction = CGFloat(along - Double(step))
                let start = trail[step], end = trail[step + 1]
                let x = CGFloat(trail[0][0])
                let y = CGFloat(start[1]) + CGFloat(end[1] - start[1]) * fraction
                let row = Int(y.rounded(.down)), col = Int(x)
                if let frame, (0..<20).contains(row), (0..<10).contains(col) {
                    let id = frame.cells[row * 10 + col]
                    if id != 0 && id != ArcadeTile.sand { continue }
                }
                let fleck = max(1, cell * (i % 2 == 0 ? 0.12 : 0.16))
                let rect = CGRect(x: (x + 0.22 + CGFloat(i % 3) * 0.23) * cell,
                                  y: (y + 0.25 + CGFloat(i / 3) * 0.27) * cell,
                                  width: fleck, height: fleck)
                context.fill(Path(roundedRect: rect, cornerRadius: fleck * 0.2),
                             with: .color((i % 2 == 0 ? Color(rgb: 0xffd995) : Color(rgb: 0xdb973e))
                                .opacity(progress > 0.83 ? (1 - progress) / 0.17 : 1)))
            }
        }
    }

    private func fallingTile(_ point: [Int], _ cell: CGFloat, offset: CGFloat) -> CGRect {
        CGRect(x: CGFloat(point[0]) * cell, y: (CGFloat(point[1]) + offset) * cell,
               width: cell, height: cell)
    }

    private func showMenu() {
        action("menu")
        frame = nil
        sandTrails = []
        blastBursts = []
        refreshContinues()
        clock.schedule(after: -1)
    }

    private func refreshContinues() {
        hasSavedGame = PTCanResume(0) != 0
        hasSavedMix = PTCanResume(1) != 0
    }

    private func bestRecord(_ value: Int, id: String) -> some View {
        Text("최고 기록 \(value)")
            .font(.system(size: 12, weight: .semibold, design: .monospaced))
            .foregroundStyle(ink.opacity(0.8))
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .accessibilityIdentifier(id)
    }

    private var sidebar: some View {
        let panel = PixelCorner(step: 2)
        return VStack(spacing: 8) {
            if let current = frame, !current.over {
                hudScore(current.score)
                levelBadge(current.level)
            }
            nextPreview
                .padding(.top, 3)

            Spacer(minLength: 0)
        }
        .padding(6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(ink)
        .background { panel.fill(ArcadeSkin.well.opacity(0.65)) }
        .overlay { panel.strokeBorder(ArcadeSkin.seam.opacity(0.55), lineWidth: 1).allowsHitTesting(false) }
    }

    private func hudScore(_ score: Int) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("점수")
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundStyle(ink.opacity(0.8))
            PixelNumber(value: score, color: ArcadeSkin.color(0xb8f5e8), height: 26)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("점수 \(score)")
        .accessibilityIdentifier("hud-점수")
    }

    private func levelBadge(_ level: Int) -> some View {
        let badge = PixelCorner(step: 2)
        return HStack(spacing: 3) {
            Text("레벨")
            Spacer(minLength: 0)
            PixelNumber(value: level, color: accent, height: 13, alignment: .trailing)
                .frame(width: 20)
                .accessibilityHidden(true)
        }
        .font(.system(size: 11, weight: .semibold, design: .monospaced))
        .lineLimit(1).minimumScaleFactor(0.68)
        .foregroundStyle(accent)
        .padding(.horizontal, 6)
        .frame(height: 25)
        .background { badge.fill(accent.opacity(0.12)) }
        .overlay { badge.strokeBorder(accent.opacity(0.5), lineWidth: 1).allowsHitTesting(false) }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("레벨 \(level)")
        .accessibilityIdentifier("hud-level")
    }

    private var nextPreview: some View {
        VStack(spacing: 3) {
            Text(ArcadeTile.name(frame?.nextPower) ?? "다음")
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
            Canvas { context, size in
                guard let frame else { return }
                let next = frame.next
                let coordinates = stride(from: 1, to: next.count, by: 2).map { (next[$0], next[$0 + 1]) }
                guard let minX = coordinates.map(\.0).min(), let maxX = coordinates.map(\.0).max(),
                      let minY = coordinates.map(\.1).min(), let maxY = coordinates.map(\.1).max() else { return }
                let cols = CGFloat(maxX - minX + 1), rows = CGFloat(maxY - minY + 1)
                let c = min(12, min(size.width / cols, size.height / rows))
                let x = (size.width - cols * c) / 2, y = (size.height - rows * c) / 2
                for (i, coordinate) in coordinates.enumerated() {
                    let (col, row) = coordinate
                    tile(context, CGRect(x: x + CGFloat(col - minX) * c,
                                         y: y + CGFloat(row - minY) * c, width: c, height: c), frame.nextTiles[i])
                }
            }
            .frame(width: 49, height: 31)
            .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 56)
        .background { PixelCorner(step: 2).fill(well) }
        .overlay { PixelCorner(step: 2).strokeBorder(frameColor, lineWidth: 1) }
        .accessibilityLabel(ArcadeTile.name(frame?.nextPower).map { "다음 블록: \($0)" } ?? "다음 블록")
    }

    private var footer: some View {
        Group {
            if let frame, frame.comboPoints > 0 || frame.multi > 1 {
                HStack(spacing: 8) {
                    if frame.comboPoints > 0 {
                        reward("\(frame.combo) 콤보", frame.comboPoints, accent, bright: frame.bright)
                    }
                    if frame.multi > 1 {
                        reward("\(frame.multi)줄 삭제", frame.linePoints, gold, bright: frame.bright)
                    }
                }
            } else {
                Text("탭 회전  ·  좌우로 밀어 이동\n아래로 천천히 한 칸 · 빠르게 즉시 낙하")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(ink.opacity(0.72))
                    .multilineTextAlignment(.center)
            }
        }
    }

    private func reward(_ label: String, _ points: Int, _ tint: Color, bright: Bool) -> some View {
        HStack(spacing: 5) {
            Text(label)
            Text("+\(points)").monospacedDigit()
        }
        .font(.system(size: 12, weight: .bold))
        .foregroundStyle(bright ? backdrop : tint)
        .padding(6)
        .frame(maxWidth: .infinity)
        .background(bright ? tint : well)
        .overlay { Rectangle().strokeBorder(tint, lineWidth: 1) }
    }

    private var acceptsTouch: Bool {
        activePopup == nil && scenePhase == .active && frame?.paused == false && frame?.over == false
    }

    private var touchPad: some View {
        let shape = PixelCorner(step: 2.5)
        return VStack(spacing: 5) {
            Text("터치 영역")
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .foregroundStyle(accent.opacity(0.8))
            footer
        }
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { shape.fill(ArcadeSkin.well.opacity(0.44)) }
        .overlay { shape.strokeBorder(ArcadeSkin.seam.opacity(0.55), lineWidth: 1) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("터치 영역")
        .accessibilityIdentifier("arcade-touch-pad")
    }

    private func iconButton(_ icon: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .heavy))
                .foregroundStyle(ink)
                .frame(width: 44, height: 44)
                .background { PixelCorner(step: 2).fill(ArcadeSkin.key) }
                .overlay { PixelCorner(step: 2).strokeBorder(frameColor, lineWidth: 1) }
        }
        .buttonStyle(PixelButton())
        .accessibilityLabel(label)
    }

    private func tile(_ context: GraphicsContext, _ rect: CGRect, _ id: Int) {
        let fill, edge: Color
        switch id {
        case ArcadeTile.clearFlash: (fill, edge) = (ink, accent)
        case ArcadeTile.clearDim: (fill, edge) = (frameColor, ink)
        case 1 ... ArcadeTile.sand: (fill, edge) = (fills[id - 1], edges[id - 1])
        case 17...:
            let index = (id - 17) % 7
            (fill, edge) = (fills[index], edges[index])
        default: return
        }
        let mark: [UInt8]?
        switch id {
        case ArcadeTile.bomb:
            mark = [0b0000101,0b0001010,0b0011000,0b0111100,0b1111110,0b1111110,0b0111100]
        case ArcadeTile.sand:
            mark = [0b0100010,0b0001000,0b1000001,0b0010100,0b0000010,0b0101000,0b0000001]
        default: mark = nil
        }
        PixelBlockSprite.draw(context, in: rect, fill: fill, shine: edge, mark: mark, scale: displayScale)
    }

    private func action(_ command: String) {
        guard let result = command.withCString({ PTGame($0) }) else {
            if command == "resume" || command == "resumeMix" { refreshContinues() }
            clock.schedule(after: PTNextTick())
            return
        }
        defer { free(result) }
        let data = Data(bytes: result, count: strlen(result))
        guard let updated = try? decoder.decode(Frame.self, from: data) else { return }
        frame = updated
        if command == "restart" || command == "start" || command == "startMix" {
            sandTrails = []
            blastBursts = []
        }
        if let triggered = updated.impact {
            let time = Date()
            let bursts = triggered.bombs ?? []
            if !bursts.isEmpty {
                blastBursts = bursts
                blastStarted = time
                blastFeedback.impactOccurred()
            }
            if let trails = triggered.trails, !trails.isEmpty {
                sandTrails = trails
                sandStarted = time.addingTimeInterval(bursts.isEmpty ? 0 : (bursts.map(\.delay).max() ?? 0) + 0.055)
            }
        }
        clock.schedule(after: PTNextTick())
        if updated.mixed {
            if updated.score > mixBest { mixBest = updated.score }
        } else if updated.score > classicBest {
            classicBest = updated.score
        }
        let effects = updated.sounds ?? []
        if updated.feedback == "move" {
            movementFeedback.pulse()
        } else if updated.feedback == "drop" {
            rotationFeedback.impactOccurred(intensity: 0.65)
        }
        if effects.contains("rotate") {
            rotationFeedback.impactOccurred()
        }
        if effects.contains("clear") || effects.contains("multi") {
            clearFeedback.notificationOccurred(.success)
        } else if effects.contains("lock") || effects.contains("over") {
            landingFeedback.impactOccurred()
        }
        if soundEnabled { audio.play(effects) }
    }
}

private struct PixelButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.contentShape(Rectangle()).opacity(configuration.isPressed ? 0.7 : 1)
    }
}
