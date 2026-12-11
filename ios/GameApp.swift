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
        case bomb: return L10n.game("폭탄")
        case sand: return L10n.game("모래")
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
    let tutorialGap: Int?
    let feedback: String
    let mixed: Bool

    let cells, next: [Int]
    let activeCells: [Int]?
    let endingBlocks: [EndingBlock]?
    let nextTiles: [Int]?
    let nextPower: Int?
    let score, lines, level: Int
    let levelProgress, levelGoal: Int
    let levelMax: Bool
    let paused, over, danger: Bool
    let sounds: [String]?
    let drop: DropFrame?
    let impact: ArcadeImpact?
    let challenge: ChallengeFrame?
    let versus: VersusFrame?
    let coinCells: [Int]?
    let coinRunID: String?
    let coinsEarned: Int?
    let coinPickups: [Int]?
    let itemSwapReady, itemBombReady: Bool?
    let itemUsed: String?
    let itemBombCenter: [Int]?
}

private struct VersusFrame: Decodable {
    let pending: Int
    let armored: Int
}

private struct EndingBlock: Decodable {
    let index: Int
    let tile: Int
    let blocked: Bool
}

private struct DropFrame: Decodable {
    let id: Int
    let cells: [[Int]]
    let tiles: [Int]
    let offset: CGFloat
    let coinIndex: Int?
}

@main
struct PixelTetrisApp: App {
    var body: some Scene {
        WindowGroup { PixelAppRoot().preferredColorScheme(.dark) }
    }

    init() {
        // Explicit maintenance launch only; installing or updating never resets records.
        if ProcessInfo.processInfo.arguments.contains("--reset-local-best-scores") {
            UserDefaults.standard.set(0, forKey: "classicHighScore")
            UserDefaults.standard.set(0, forKey: "mixHighScore")
            UserDefaults.standard.set(0, forKey: "classicLineBestV1")
            UserDefaults.standard.set(0, forKey: "arcadeLineBestV1")
            print("Pixel Tetris: both local best scores reset")
        }
    }

}

private struct PixelAppRoot: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showLaunch = true

    var body: some View {
        ZStack {
            GameView()
                .allowsHitTesting(!showLaunch)
                .accessibilityHidden(showLaunch)
            if showLaunch {
                VStack(spacing: 23) {
                    HomeWordmark().frame(width: 204, height: 44)
                    HStack(spacing: 4) {
                        ForEach([0x80ebcf, 0xb297ee, 0xffc55b, 0xff879f], id: \.self) { color in
                            Color(rgb: color).frame(width: 7, height: 7)
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color("LaunchBackdrop").ignoresSafeArea())
                .accessibilityHidden(true)
                .transition(.opacity)
            }
        }
        .task {
            guard showLaunch else { return }
            do { try await Task.sleep(for: .milliseconds(960)) } catch { return }
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.15)) { showLaunch = false }
        }
    }
}

private struct GameView: View {
    private enum SoloSave: Equatable {
        case classic, arcade

        var startCommand: String { self == .classic ? "start" : "startMix" }
        var title: String { self == .classic ? L10n.game("클래식") : L10n.game("아케이드") }
        var slot: Int32 { self == .classic ? 0 : 1 }
    }

    private enum Popup: Equatable {
        case settings, help, paused, gameOver, challengeResult, versusLeave, versusResult
        case replaceSavedGame(SoloSave)
    }

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.displayScale) private var displayScale
    @State private var frame: Frame?
    @State private var entryStarted: Date?
    @State private var selectedHomeMode = HomeMode.lastPlayed
    @AppStorage("brickLCDThemeV1") private var legacyBrickSelected = false
    @AppStorage("profileLinesV1") private var profileLines = 0
    @AppStorage("homePreviewPlaybackV1") private var homePreviewPlayback = true
    @State private var showingProfile = false
    private var brickLCDSelected: Bool { wallet.brickEquipped }
    @AppStorage("tutorialFinishedV1") private var tutorialFinished = false
    @State private var didLoadLocalProgress = false
    @State private var tutorialLesson: FirstRunLesson?
    @State private var tutorialRestoresSave = false
    @State private var tutorialTouching = false
    @State private var tutorialActivity = 0
    @State private var tutorialHintVisible = false
    private struct TutorialIdle: Equatable {
        let lesson: FirstRunLesson?
        let touching: Bool
        let activity: Int
        let active: Bool
    }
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
    @StateObject private var versus = PixelVersusSession()
    @AppStorage("versusAccountRecordsV1") private var savedVersusRecords = Data()
    @State private var recordMatch: (playerID: String, matchID: UUID)?
    @State private var showingVersus = false
    @State private var versusOutcome: VersusOutcome?
    @State private var versusLocalLost = false
    @State private var versusRemoteLost = false
    private let decoder = JSONDecoder()
    @AppStorage("classicLineBestV1") private var classicBest = 0
    @State private var hasSavedGame = false
    @State private var hasSavedMix = false
    @AppStorage("arcadeLineBestV1") private var mixBest = 0
    @State private var requestedPopup: Popup?
    @State private var resumeAfterSettings = false
    @AppStorage("soundEnabled") private var soundEnabled = true
    @AppStorage("effectsVolume") private var effectsVolume = 1.0
    @AppStorage("musicVolume") private var musicVolume = 0.65
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true
    @StateObject private var gamepad = PixelGamepad()
    @Environment(\.accessibilityReduceMotion) private var reduceControlMotion
    @AppStorage("challengeProgressV1") private var challengeProgress = 0
    @State private var showingChallenges = false
    @State private var challengeThemeID: Int?
    @State private var mascotReaction: ChallengeMascotMood?
    @State private var mascotReactionUntil = Date.distantPast
    @AppStorage("pixelWalletV1") private var savedWallet = Data()
    @State private var wallet = PixelWallet()
    @State private var showingShop = false
    @AppStorage("equippedChapterThemeV1") private var chapterThemeID = -1
    @State private var newlyUnlockedChapter: ChallengeTheme?
    @State private var coinFlashes: [CoinPickupFlash] = []
    @State private var coinFlashDeadline = Date.distantPast
    @State private var walletNotice: String?
    @State private var walletNoticeUntil = Date.distantPast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var bombFlight: BombFlight?
    private struct BombFlight {
        let target: [Int]
        let start: Date
        let duration: TimeInterval
        let previous: Frame
    }
    private var visibleFrame: Frame? { bombFlight?.previous ?? frame }

    private struct MusicState: Equatable {
        let track: String?
        let running: Bool
        let volume: Float
    }

    private var musicState: MusicState {
        let track: String?
        if let frame {
            switch frame.challenge?.theme?.id {
            case 0: track = "harbor"
            case 1: track = "desert"
            case 2: track = "snow"
            case 3: track = "station"
            default: track = frame.mixed ? "arcade" : "classic"
            }
        } else {
            track = requestedPopup == .settings ? "classic" : nil
        }
        let finished = frame?.over == true || frame?.challenge?.finished == true || versusOutcome != nil
        let running = scenePhase == .active && !finished
            && (frame?.paused != true || requestedPopup == .settings)
        return MusicState(track: track, running: running, volume: Float(musicVolume))
    }

    var body: some View {
        Group {
            if frame == nil && showingVersus {
                VersusLobbyView(status: versus.statusText, isSearching: versus.isSearching,
                                onConnect: requestVersusMatch,
                                onBack: { versus.leave(notifyOpponent: false); showingVersus = false })
            } else if frame == nil && showingShop {
                PixelShopView(wallet: wallet, onSelect: selectProduct, onClose: { showingShop = false })
            } else if frame == nil && showingProfile {
                ProfileView(wallet: wallet, classicBest: classicBest, arcadeBest: mixBest,
                            progress: challengeProgress, lines: profileLines,
                            gameCenterName: versus.gameCenterName,
                            gameCenterBusy: versus.profileSigningIn,
                            gameCenterMessage: versus.profileSignInMessage,
                            versusRecord: displayedVersusRecord,
                            onGameCenter: versus.signInForProfile,
                            chapterThemeID: equippedChapterTheme?.id,
                            onTheme: { theme in chapterThemeID = -1; updateWallet { $0.selectTheme(theme) } },
                            onChapterTheme: equipChapterTheme,
                            onEquip: { guard let item = WalletProduct(rawValue: $0.rawValue), wallet.owns(item) else { return }; selectProduct($0) },
                            onClose: { showingProfile = false })
                    .onAppear { versus.refreshGameCenterProfile() }
            } else if frame == nil && showingChallenges {
                ChallengeSelectView(themeID: $challengeThemeID, progress: challengeProgress,
                                    onExit: { showingChallenges = false; challengeThemeID = nil },
                                    onPlay: startChallenge)
            } else if frame == nil && didLoadLocalProgress && !tutorialFinished {
                FirstRunTutorialView(start: { startTutorial() }, skip: skipTutorialWelcome)
            } else if frame == nil {
                MainMenuView(selectedMode: $selectedHomeMode, previewEnabled: homePreviewPlayback && activePopup == nil,
                             classicBest: classicBest, arcadeBest: mixBest,
                             hasClassicSave: hasSavedGame, hasArcadeSave: hasSavedMix,
                             onAction: mainMenuAction, onSettings: openSettings,
                             onHelp: { requestedPopup = .help },
                             onChallenge: { showingChallenges = true },
                             onVersus: { showingVersus = true },
                             coins: wallet.coins, onShop: { showingShop = true }, onProfile: { showingProfile = true })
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
            wallet = (try? decoder.decode(PixelWallet.self, from: savedWallet)) ?? PixelWallet()
            updateWallet {
                if legacyBrickSelected { $0.keepLegacyBrick() }
                _ = $0.grantExistingChallenges(progress: challengeProgress)
                #if PIXEL_PERSONAL_TEST_WALLET
                _ = $0.grantPersonalBetaCoins()
                #endif
            }
            if legacyBrickSelected { legacyBrickSelected = false }
            let directory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            if let directory {
                let saveDir = directory.appendingPathComponent("pixel-tetris", isDirectory: true)
                saveDir.appendingPathComponent("classic-run-v1.json").path.withCString { PTSetSavePath(0, $0) }
                saveDir.appendingPathComponent("mix-run-v1.json").path.withCString { PTSetSavePath(1, $0) }
            }
            refreshContinues()
            let hasLegacyRecord = UserDefaults.standard.integer(forKey: "classicHighScore") > 0
                || UserDefaults.standard.integer(forKey: "mixHighScore") > 0
            if hasSavedGame || hasSavedMix || classicBest > 0 || mixBest > 0 || hasLegacyRecord || challengeProgress != 0 {
                tutorialFinished = true
            }
            didLoadLocalProgress = true
            audio.prepare()
            movementFeedback.prepare()
            rotationFeedback.prepare()
            landingFeedback.prepare()
            blastFeedback.prepare()
            clearFeedback.prepare()
            versus.onEvent = handleVersusEvent
            clock.start { action("tick") }
            if frame != nil { clock.schedule(after: PTNextTick()) }
        }
        .task(id: entryStarted) {
            guard let start = entryStarted else { return }
            do { try await Task.sleep(for: .milliseconds(220)) } catch { return }
            if entryStarted == start { entryStarted = nil }
        }
        .task(id: TutorialIdle(lesson: tutorialLesson, touching: tutorialTouching,
                               activity: tutorialActivity, active: scenePhase == .active)) {
            tutorialHintVisible = false
            guard tutorialLesson?.needsGesture == true, !tutorialTouching, scenePhase == .active else { return }
            do {
                try await Task.sleep(for: .seconds(2.1))
                tutorialHintVisible = true
            } catch { }
        }
        .task(id: tutorialLesson) {
            guard tutorialLesson == .complete else { return }
            do {
                try await Task.sleep(for: .milliseconds(980))
                finishTutorial()
            } catch { }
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
            let duration = max(0, blastStarted.timeIntervalSinceNow)
                + (blastBursts.map(\.delay).max() ?? 0) + PixelBlast.duration
            do {
                try await Task.sleep(for: .seconds(duration))
                blastBursts = []
            } catch { }
        }
        .task(id: mascotReactionUntil) {
            guard mascotReaction != nil else { return }
            let delay = max(0, mascotReactionUntil.timeIntervalSinceNow)
            do {
                try await Task.sleep(for: .seconds(delay))
                mascotReaction = nil
            } catch { }
        }
        .task(id: walletNoticeUntil) {
            guard walletNotice != nil else { return }
            do {
                try await Task.sleep(for: .seconds(max(0, walletNoticeUntil.timeIntervalSinceNow)))
                walletNotice = nil
            } catch { }
        }
        .task(id: coinFlashDeadline) {
            guard !coinFlashes.isEmpty else { return }
            do {
                try await Task.sleep(for: .seconds(max(0, coinFlashDeadline.timeIntervalSinceNow)))
                coinFlashes.removeAll()
            } catch { }
        }
        .task(id: bombFlight?.start) {
            guard let flight = bombFlight else { return }
            do {
                try await Task.sleep(for: .seconds(max(0, flight.start.addingTimeInterval(flight.duration).timeIntervalSinceNow)))
                bombFlight = nil
                if scenePhase == .active {
                    if hapticsEnabled { blastFeedback.impactOccurred() }
                    clock.schedule(after: PTNextTick())
                }
            } catch { }
        }
        .onChange(of: musicState, initial: true) { _, state in
            audio.setMusic(state.track, running: state.running, volume: state.volume)
        }
        .onDisappear {
            versus.onEvent = nil
            versus.leave(notifyOpponent: frame?.versus != nil && versusOutcome == nil)
            clock.stop()
            audio.stop()
            audio.setMusic(nil, running: false, volume: 0)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { versus.refreshGameCenterProfile() }
            if frame?.versus != nil {
                if phase == .background && versusOutcome == nil { forfeitVersus() }
                return
            }
            if phase != .active {
                bombFlight = nil
                if tutorialLesson == nil { action("background") }
                clock.schedule(after: -1)
                audio.stop()
            } else if tutorialLesson == .settling {
                clock.schedule(after: PTNextTick())
            }
        }
    }

    private var brickLCDActive: Bool {
        guard brickLCDSelected, tutorialLesson == nil, let frame else { return false }
        return frame.challenge == nil && frame.versus == nil
    }

    private var chromeBack: Color { brickLCDActive ? BrickLCDTheme.chromeBack : backdrop }
    private var chromePanel: Color { brickLCDActive ? BrickLCDTheme.chromePanel : ArcadeSkin.cabinet }
    private var chromeKey: Color { brickLCDActive ? BrickLCDTheme.chromeKey : ArcadeSkin.key }
    private var chromeEdge: Color { brickLCDActive ? BrickLCDTheme.chromeEdge : frameColor }
    private var chromeText: Color { brickLCDActive ? BrickLCDTheme.chromeText : ink }
    private var chromeAccent: Color { brickLCDActive ? BrickLCDTheme.chromeAccent : frame?.challenge != nil ? HomeMode.challenge.accent : accent }
    private var chromeWell: Color { brickLCDActive ? BrickLCDTheme.chromeBack : well }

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
            let styledHeight = 8 + toolbarHeight + 5 + boardHeight

            VStack(spacing: 5) {
                Group {
                    if let tutorialLesson {
                        FirstRunLessonBar(lesson: tutorialLesson, skip: skipTutorialPractice)
                    } else {
                        HStack {
                            if let challenge = frame?.challenge, let theme = challenge.theme {
                                Text(L10n.game("%@ · %lld단계", theme.name, Int64(challenge.number)))
                                    .font(.system(.subheadline, design: .monospaced).weight(.heavy))
                                    .foregroundStyle(chromeAccent)
                                    .lineLimit(1)
                                    .accessibilityIdentifier("challenge-current-stage")
                            } else if frame?.versus != nil {
                                Text(L10n.game("클래식 1:1"))
                                    .font(.system(.subheadline, design: .monospaced).weight(.heavy))
                                    .foregroundStyle(ArcadeSkin.color(0x81e6cc))
                                    .accessibilityIdentifier("versus-match-active")
                            } else {
                                gameplayItems
                            }
                            Spacer(minLength: 0)
                            if frame?.versus != nil {
                                iconButton("rectangle.portrait.and.arrow.right", L10n.game("대전 나가기")) {
                                    requestedPopup = .versusLeave
                                }
                                .accessibilityIdentifier("versus-leave")
                            } else {
                                iconButton("gearshape.fill", L10n.game("환경설정")) { openSettings() }
                                    .accessibilityIdentifier("hud-settings")
                                    .disabled(bombFlight != nil)
                            }
                        }
                    }
                }
                .frame(height: toolbarHeight)

                VStack(spacing: 5) {
                    board(cell)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .overlay(alignment: .trailing) {
                            sidebar
                                .frame(width: sidebarWidth, height: boardHeight)
                                .opacity(tutorialLesson == nil ? 1 : 0.26)
                                .allowsHitTesting(false)
                        }
                        .background {
                            if brickLCDActive { PixelCorner(step: 3).fill(BrickLCDTheme.panelSurface) }
                        }
                        .overlay(alignment: .bottomLeading) {
                            if tutorialLesson == nil {
                                gameplayNotice
                                    .frame(maxWidth: min(gridWidth, cell * 10))
                                    .padding(.bottom, 7)
                                    .allowsHitTesting(false)
                            }
                        }
                    touchPad.frame(height: touchPadHeight)
                        .overlay {
                            if tutorialHintVisible, let lesson = tutorialLesson, lesson.needsGesture {
                                TutorialGestureHint(lesson: lesson, reduceMotion: reduceMotion)
                            }
                        }
                }
                .overlay {
                    if acceptsTouch {
                        BoardTouchSurface(cell: gestureCell,
                                          drawsTrail: !reduceControlMotion, skin: wallet.trailSkin,
                                          onContact: tutorialLesson == nil ? nil : tutorialContact) { action($0) }
                    }
                }

            }
            .frame(width: cabinetWidth - 24)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background {
                Group {
                    if brickLCDActive {
                        rim.fill(LinearGradient(colors: [BrickLCDTheme.shell, BrickLCDTheme.shellShade],
                                                startPoint: .topLeading, endPoint: .bottomTrailing))
                        rim.inset(by: 4).strokeBorder(BrickLCDTheme.shellEdge.opacity(0.54), lineWidth: 1)
                    } else {
                        rim.fill(ArcadeSkin.color(0x21152c).opacity(0.34))
                        rim.inset(by: 3).strokeBorder(ArcadeSkin.seam.opacity(0.27), lineWidth: 1)
                    }
                }
                // Paint only behind the toolbar and board; below them is the actual scene.
                .mask(alignment: .top) { Rectangle().frame(height: styledHeight) }
            }
            .overlay {
                rim.strokeBorder(brickLCDActive ? BrickLCDTheme.seam : ArcadeSkin.seam, lineWidth: 2)
                    .mask(alignment: .top) { Rectangle().frame(height: styledHeight) }
                    .allowsHitTesting(false)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background {
            GeometryReader { viewport in
                if brickLCDActive {
                    Rectangle().fill(LinearGradient(colors: [ArcadeSkin.color(0x383a36), BrickLCDTheme.shellShade],
                                                    startPoint: .topLeading, endPoint: .bottomTrailing))
                } else {
                    Image(frame?.challenge?.theme?.artwork ?? (soloChapterSkin?.artwork ?? "DuskValley"))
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
                            Color.black.opacity(tutorialLesson == nil ? 0 : 0.82)
                                .animation(reduceMotion ? nil : .easeInOut(duration: 0.32), value: tutorialLesson == nil)
                        }
                }
            }
            .ignoresSafeArea()
            .accessibilityHidden(true)
            .allowsHitTesting(false)
        }
        .onAppear {
            gamepad.start { command in if acceptsTouch { action(command) } }
            gamepad.setEnabled(acceptsTouch)
        }
        .onChange(of: acceptsTouch) { _, allowed in gamepad.setEnabled(allowed) }
        .onDisappear { gamepad.stop() }
    }

    private var activePopup: Popup? {
        if versusOutcome != nil { return .versusResult }
        if let requestedPopup { return requestedPopup }
        if frame?.versus != nil { return nil }
        if frame?.challenge?.finished == true { return .challengeResult }
        if frame?.over == true { return .gameOver }
        if frame?.paused == true { return .paused }
        return nil
    }

    private func popupLayer(_ popup: Popup) -> some View {
        GeometryReader { screen in
            ZStack {
                Color.black.opacity(brickLCDActive && popup == .gameOver ? 0.53 : 0.68)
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
        case .gameOver, .challengeResult: showMenu()
        case .versusLeave, .replaceSavedGame: requestedPopup = nil
        case .versusResult: endVersusToLobby()
        }
    }

    @ViewBuilder
    private func popupContent(_ popup: Popup, height: CGFloat) -> some View {
        switch popup {
        case .replaceSavedGame(let mode):
            popupCard(L10n.game("새 게임을 시작할까요?"), icon: "exclamationmark.triangle.fill", id: "new-run",
                      close: { requestedPopup = nil }) {
                Text(L10n.game("새로 시작하면 저장된 %@ 판을 이어할 수 없어요.", mode.title))
                    .font(.subheadline)
                    .foregroundStyle(ink.opacity(0.84))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("new-run-message")
                settingsRow(L10n.game("취소"), icon: "arrow.uturn.backward", id: "new-run-cancel", prominent: true) {
                    requestedPopup = nil
                }
                settingsRow(L10n.game("새 게임 시작"), icon: "play.fill", id: "new-run-confirm", destructive: true) {
                    requestedPopup = nil
                    action(mode.startCommand)
                }
            }
        case .versusLeave:
            popupCard(L10n.game("대전 나가기"), icon: "rectangle.portrait.and.arrow.right", id: "versus-leave",
                      close: { requestedPopup = nil }) {
                Text(L10n.game("나가면 이 판을 포기해요. 대전은 일시정지되지 않아요."))
                    .font(.subheadline)
                    .foregroundStyle(ink.opacity(0.75))
                settingsRow(L10n.game("계속하기"), icon: "play.fill", id: "versus-continue", prominent: true) {
                    requestedPopup = nil
                }
                settingsRow(L10n.game("포기하고 나가기"), icon: "rectangle.portrait.and.arrow.right", id: "versus-leave-confirm") {
                    forfeitVersus()
                }
            }
        case .versusResult:
            if let outcome = versusOutcome {
                popupCard(outcome.title, icon: (outcome == .win || outcome == .opponentForfeitWin) ? "trophy.fill" : "flag.checkered",
                          id: "versus-result") {
                    Text(outcome.message).font(.subheadline).foregroundStyle(ink.opacity(0.8))
                    if let frame {
                        Text(L10n.game("내가 지운 줄 %lld · 상대 %lld", Int64(frame.lines), Int64(versus.opponentLines)))
                            .font(.footnote.weight(.semibold).monospacedDigit())
                            .foregroundStyle(accent)
                    }
                    settingsRow(L10n.game("로비로"), icon: "arrow.uturn.backward", id: "versus-return-lobby", prominent: true) {
                        endVersusToLobby()
                    }
                    settingsRow(L10n.game("메인 화면"), icon: "house.fill", id: "versus-return") {
                        endVersusToLobby()
                        showingVersus = false
                    }
                }
            }
        case .settings:
            popupCard(L10n.game("환경설정"), icon: "gearshape.fill", id: "settings", close: { closeSettings() }) {
                volumeSetting(L10n.game("배경음"), icon: "music.note", id: "settings-music-volume", value: $musicVolume)
                volumeSetting(L10n.game("효과음"), icon: "speaker.wave.2.fill", id: "settings-effects-volume",
                              value: Binding(get: { soundEnabled ? effectsVolume : 0 }, set: {
                    soundEnabled = $0 > 0
                    effectsVolume = $0
                }))
                Toggle(isOn: $hapticsEnabled) {
                    Label(L10n.game("햅틱"), systemImage: "waveform")
                        .font(.system(size: 14, weight: .semibold))
                }
                .tint(chromeAccent)
                .padding(.horizontal, 9)
                .frame(minHeight: 44)
                .background { PixelCorner(step: 2).fill(chromeKey.opacity(0.30)) }
                .accessibilityIdentifier("settings-haptics")
                Toggle(isOn: $homePreviewPlayback) {
                    Label(L10n.content("메인 미리보기 재생"), systemImage: "play.rectangle")
                        .font(.system(size: 14, weight: .semibold))
                }
                .tint(chromeAccent)
                .padding(.horizontal, 9)
                .frame(minHeight: 44)
                .background { PixelCorner(step: 2).fill(chromeKey.opacity(0.30)) }
                .accessibilityIdentifier("settings-home-preview")
                if frame != nil {
                    settingsRow(L10n.game("다시 시작"), icon: "arrow.counterclockwise", id: "settings-restart") {
                        restartCurrent()
                        closeSettings(resuming: false)
                    }
                    settingsRow(exitTitle, icon: "house.fill", id: "settings-menu") {
                        showMenu()
                        closeSettings(resuming: false)
                    }
                }
            }
        case .help:
            popupCard(L10n.game("게임 방법"), icon: "questionmark.circle", id: "help", close: { requestedPopup = nil }) {
                ViewThatFits(in: .vertical) {
                    HowToPlayView(onPractice: practiceFromHelp).fixedSize(horizontal: false, vertical: true)
                    ScrollView {
                        HowToPlayView(onPractice: practiceFromHelp)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .scrollBounceBehavior(.basedOnSize)
                }
                .frame(maxHeight: min(518, max(160, height - 165)))
            }
        case .paused:
            popupCard(L10n.game("일시정지"), icon: "pause.fill", id: "pause") {
                settingsRow(L10n.game("계속하기"), icon: "play.fill", id: "pause", prominent: true) {
                    action("pause")
                }
                settingsRow(exitTitle, icon: "house.fill", id: "pause-menu") {
                    showMenu()
                }
            }
        case .challengeResult:
            if let ended = frame?.challenge {
                popupCard(ended.won ? L10n.game("스테이지 클리어") : L10n.game("다시 도전"), icon: ended.won ? "flag.checkered" : "arrow.counterclockwise", id: "challenge-result") {
                    ShopCompanion(kind: wallet.equipped, mood: ended.won ? .victory : .defeat, tint: ended.theme?.tint ?? accent)
                        .frame(width: 58, height: 66)
                        .frame(maxWidth: .infinity)
                    Text(ended.won && ended.nextStage == nil
                         ? L10n.game("%@ 10단계를 모두 클리어했어요.", ended.theme?.name ?? "")
                         : L10n.game("지운 줄 %lld / %lld", Int64(ended.cleared), Int64(ended.target)))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(ink.opacity(0.8))
                        .padding(.vertical, 3)
                    if let unlocked = newlyUnlockedChapter {
                        Label(L10n.content("%@ 테마 해금", unlocked.name), systemImage: "checkmark.seal.fill")
                            .font(.subheadline.weight(.heavy))
                            .foregroundStyle(unlocked.tint)
                            .accessibilityIdentifier("challenge-theme-reward")
                    }
                    if ended.won, let next = ended.nextStage {
                        settingsRow(L10n.game("다음 스테이지"), icon: "chevron.right", id: "challenge-next", prominent: true) {
                            startChallenge(next)
                        }
                    }
                    settingsRow(L10n.game("다시 하기"), icon: "arrow.counterclockwise", id: "challenge-retry", prominent: !ended.won) {
                        startChallenge(ended.stage)
                    }
                    settingsRow(L10n.game("스테이지 선택"), icon: "square.grid.2x2", id: "challenge-stage-list") {
                        showMenu()
                    }
                }
            }
        case .gameOver:
            if let ended = frame {
                popupCard(L10n.game("게임 종료"), icon: "flag.checkered", id: "game-over") {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(L10n.game("최종 점수"))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(chromeText.opacity(0.65))
                            Text(ended.score, format: .number)
                                .font(.system(.largeTitle, design: .monospaced).weight(.heavy))
                                .foregroundStyle(chromeText)
                                .lineLimit(1)
                                .minimumScaleFactor(0.46)
                                .accessibilityIdentifier("game-over-score")
                            bestRecord(ended.mixed ? mixBest : classicBest, id: "game-over-best")
                        }
                        Spacer(minLength: 0)
                        ShopCompanion(kind: wallet.equipped, mood: .defeat, tint: brickLCDActive ? chromeAccent : mascotTint(ended))
                            .frame(width: 46, height: 58)
                    }
                    .padding(.horizontal, 4)
                    .padding(.bottom, 6)
                    settingsRow(L10n.game("다시 시작"), icon: "arrow.counterclockwise", id: "restart", prominent: true) {
                        action("restart")
                    }
                    settingsRow(L10n.game("메인 화면"), icon: "house.fill", id: "game-over-menu") {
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
                    .foregroundStyle(chromeAccent)
                    .frame(width: 37, height: 37)
                    .background { PixelCorner(step: 2).fill(chromeAccent.opacity(0.13)) }
                    .accessibilityHidden(true)
                Text(title)
                    .font(.system(.title3, design: .monospaced).weight(.heavy))
                    .foregroundStyle(chromeText)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier(id + "-title")
                Spacer(minLength: 0)
                if let close {
                    PixelCloseButton(label: L10n.game("닫기"), id: id + "-close", tint: chromeText,
                                     face: brickLCDActive ? chromeWell : ArcadeSkin.color(0x211a2b),
                                     pressedFace: brickLCDActive ? chromeKey : ArcadeSkin.color(0x32283c),
                                     action: close)
                }
            }
            Rectangle().fill(chromeEdge.opacity(0.45)).frame(height: 1)
                .accessibilityHidden(true)
            content()
        }
        .padding(17)
        .frame(maxWidth: .infinity)
        .background {
            rim.fill(LinearGradient(colors: [chromePanel, chromeBack],
                                    startPoint: .topLeading, endPoint: .bottomTrailing))
            Color.clear.contentShape(Rectangle()).onTapGesture { }
        }
        .overlay {
            rim.strokeBorder(chromeEdge.opacity(0.9), lineWidth: 1.5)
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

    private func volumeSetting(_ title: String, icon: String, id: String, value: Binding<Double>) -> some View {
        VStack(spacing: 3) {
            HStack {
                Label(title, systemImage: icon)
                    .font(.system(size: 14, weight: .semibold))
                Spacer()
                Text(value.wrappedValue == 0 ? L10n.game("끔") : "\(Int((value.wrappedValue * 100).rounded()))%")
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .foregroundStyle(chromeAccent)
            }
            .accessibilityHidden(true)
            Slider(value: value, in: 0...1, step: 0.05)
                .tint(chromeAccent)
                .accessibilityLabel(title)
                .accessibilityIdentifier(id)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background { PixelCorner(step: 2).fill(chromeKey.opacity(0.30)) }
    }

    private func settingsRow(_ label: String, icon: String, detail: String? = nil,
                             id: String, prominent: Bool = false, destructive: Bool = false,
                             action: @escaping () -> Void) -> some View {
        let shape = PixelCorner(step: 2)
        let warning = ArcadeSkin.color(0xffa297)
        return Button(role: destructive ? .destructive : nil, action: action) {
            HStack(spacing: 8) {
                Label(label, systemImage: icon)
                    .labelStyle(.titleAndIcon)
                    .lineLimit(1)
                Spacer(minLength: 0)
                if let detail {
                    Text(detail)
                        .font(.system(size: 11, weight: .heavy, design: .monospaced))
                        .foregroundStyle(soundEnabled ? chromeAccent : chromeText.opacity(0.65))
                        .accessibilityHidden(true)
                }
            }
            .font(.system(size: 14, weight: .semibold, design: .monospaced))
            .foregroundStyle(destructive ? warning : (prominent ? chromeBack : chromeText))
            .padding(.horizontal, 9)
            .frame(minHeight: 44)
            .background { shape.fill(destructive ? warning.opacity(0.09) : (prominent ? chromeAccent : chromeKey.opacity(0.55))) }
            .overlay {
                shape.strokeBorder(destructive ? warning.opacity(0.38) : (prominent ? chromeAccent : chromeEdge), lineWidth: 1)
                    .allowsHitTesting(false)
            }
        }
        .buttonStyle(PixelButton())
        .accessibilityValue(detail ?? "")
        .accessibilityIdentifier(id)
    }

    private func board(_ cell: CGFloat) -> some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60,
                                paused: sandTrails.isEmpty && blastBursts.isEmpty && entryStarted == nil)) { timeline in
            let shift = entryShift(at: timeline.date)
            boardCanvas(cell, date: timeline.date, entryShift: shift)
                .overlay { coinMarks(cell, entryShift: shift) }
        }
        .frame(width: 10 * cell, height: 20 * cell)
        .overlay(alignment: .topLeading) {
            if tutorialLesson?.needsGesture == true, let gap = frame?.tutorialGap {
                Rectangle()
                    .fill(ArcadeSkin.color(0x80ebcf).opacity(0.20))
                    .overlay {
                        Rectangle().strokeBorder(ArcadeSkin.color(0x80ebcf),
                                                 style: StrokeStyle(lineWidth: 1.5, dash: [3, 2]))
                    }
                    .frame(width: cell, height: cell)
                    .offset(x: CGFloat(gap) * cell, y: 19 * cell)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .overlay {
            if !coinFlashes.isEmpty {
                CoinPickupLayer(flashes: coinFlashes, cell: cell, reduceMotion: reduceMotion)
            }
        }
        .overlay {
            if let flight = bombFlight {
                ShopBombFlight(target: flight.target, start: flight.start, duration: flight.duration)
            }
        }
        .clipped()
        .overlay {
            Rectangle()
                .strokeBorder(brickLCDActive ? BrickLCDTheme.lip : ArcadeSkin.seam, lineWidth: 1.5)
                .allowsHitTesting(false)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L10n.game("게임판"))
        .accessibilityIdentifier("arcade-board")
    }

    private func entryShift(at date: Date) -> Int {
        guard let start = entryStarted, bombFlight == nil,
              let indices = visibleFrame?.activeCells, let last = indices.max() else { return 0 }
        return PixelBlockEntry.rowsUp(bottomRow: last / 10, elapsed: date.timeIntervalSince(start))
    }

    private func boardCanvas(_ cell: CGFloat, date: Date, entryShift: Int) -> some View {
        Canvas { context, size in
            if brickLCDActive {
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
                    Gradient(colors: [BrickLCDTheme.screen, BrickLCDTheme.screenShade]),
                    startPoint: .zero, endPoint: CGPoint(x: size.width, y: size.height)))
                BrickLCDTheme.grid(context, cell: cell, scale: displayScale)
            } else {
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
            }

            let elapsed = date.timeIntervalSince(blastStarted)
            let progress = max(0, min(1, date.timeIntervalSince(sandStarted) / sandImpactDuration))
            let animatedSand = Set(sandTrails.compactMap { trail -> Int? in
                guard trail.count > 1, let last = trail.last, progress < 1 else { return nil }
                return last[1] * 10 + last[0]
            })
            let active = entryShift > 0 ? Set(visibleFrame?.activeCells ?? []) : []
            for row in 0..<20 {
                for col in 0..<10 {
                    let index = row * 10 + col
                    let id = visibleFrame?.cells[index] ?? 0
                    if id != 0 && !active.contains(index) && !(id == ArcadeTile.sand && animatedSand.contains(index)) {
                        tile(context, fallingTile([col, row], cell, offset: 0), id)
                    }
                }
            }
            if let cells = visibleFrame?.cells {
                for index in active {
                    if let target = PixelBlockEntry.targetIndex(for: index, rowsUp: entryShift,
                                                                cells: cells, active: active) {
                        tile(context, fallingTile([target % 10, target / 10], cell, offset: 0), cells[index])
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
            if let drop = visibleFrame?.drop {
                for (i, point) in drop.cells.enumerated() {
                    tile(context, fallingTile(point, cell, offset: drop.offset), drop.tiles[i])
                }
            }
            for block in visibleFrame?.endingBlocks ?? [] where (0..<200).contains(block.index) {
                let rect = fallingTile([block.index % 10, block.index / 10], cell, offset: 0)
                if block.blocked {
                    // Keep the settled tile and mark only the attempted overlap.
                    let width = max(2 / displayScale, cell * 0.075)
                    let tint = brickLCDActive ? ArcadeSkin.color(0xe9f2af) : ArcadeSkin.color(0xffb597)
                    context.stroke(Path(rect.insetBy(dx: width * 1.7, dy: width * 1.7)),
                                   with: .color(tint), lineWidth: width)
                } else {
                    tile(context, rect, block.tile)
                }
            }
        }
    }

    private func coinMarks(_ cell: CGFloat, entryShift: Int) -> some View {
        let active = entryShift > 0 ? Set(visibleFrame?.activeCells ?? []) : []
        let cells = visibleFrame?.cells ?? []
        return ZStack(alignment: .topLeading) {
            Color.clear
            ForEach(visibleFrame?.coinCells ?? [], id: \.self) { index in
                let position = active.contains(index)
                    ? PixelBlockEntry.targetIndex(for: index, rowsUp: entryShift, cells: cells, active: active)
                    : index
                if let position, (0..<200).contains(position) {
                    CoinTileMark(lcd: brickLCDActive).frame(width: cell, height: cell)
                        .offset(x: CGFloat(position % 10) * cell, y: CGFloat(position / 10) * cell)
                }
            }
            if let drop = visibleFrame?.drop, let index = drop.coinIndex,
               drop.cells.indices.contains(index) {
                let point = drop.cells[index]
                CoinTileMark(lcd: brickLCDActive).frame(width: cell, height: cell)
                    .offset(x: CGFloat(point[0]) * cell, y: (CGFloat(point[1]) + drop.offset) * cell)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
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

    private var exitTitle: String { frame?.challenge == nil ? L10n.game("메인 화면") : L10n.game("스테이지 선택") }

    private func startChallenge(_ stage: Int) {
        guard let theme = ChallengeTheme.theme(for: stage),
              ChallengeProgress.unlocked(stage, in: challengeProgress) else { return }
        challengeThemeID = theme.id
        showingChallenges = true
        action("challenge:\(stage)")
    }

    private func restartCurrent() {
        if let challenge = frame?.challenge { startChallenge(challenge.stage) }
        else { action("restart") }
    }

    private func showMenu() {
        action("menu")
        entryStarted = nil
        frame = nil
        sandTrails = []
        blastBursts = []
        refreshContinues()
        clock.schedule(after: -1)
    }

    private func requestVersusMatch() {
        guard frame == nil, showingVersus else { return }
#if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--versus-local-ui-test") {
            handleVersusEvent(.started(23))
            handleVersusEvent(.attack(2))
            return
        }
#endif
        versus.findMatch()
    }

    private func handleVersusEvent(_ event: PixelVersusEvent) {
        switch event {
        case .started(let seed):
            guard frame == nil, !showingShop, !showingProfile, !showingChallenges, requestedPopup == nil,
                  scenePhase == .active else {
                versus.leave()
                return
            }
            showingVersus = true
            versusOutcome = nil
            versusLocalLost = false
            versusRemoteLost = false
            versus.refreshGameCenterProfile()
            recordMatch = versus.gameCenterPlayerID.map { ($0, UUID()) }
            action("versus:\(seed)")
        case .attack(let count):
            guard frame?.versus != nil, versusOutcome == nil, count > 0 else { return }
            action("versusAttack:\(min(count, 20))")
        case .opponentLost:
            guard frame?.versus != nil else { return }
            if versusOutcome == .forfeit || versusOutcome == .disconnected { return }
            versusRemoteLost = true
            finishVersus(versusLocalLost ? .draw : .win)
        case .opponentForfeited:
            guard frame?.versus != nil, versusOutcome == nil else { return }
            finishVersus(.opponentForfeitWin)
        case .opponentLeft:
            guard frame?.versus != nil, versusOutcome == nil else { return }
            finishVersus(.disconnected)
        }
    }

    private var displayedVersusRecord: VersusProfileStats? {
        guard let player = versus.gameCenterPlayerID else { return nil }
        return (try? decoder.decode([String: VersusProfileStats].self, from: savedVersusRecords))?[player] ?? VersusProfileStats()
    }

    private func finishVersus(_ outcome: VersusOutcome) {
        if let match = recordMatch {
            let result: VersusProfileStats.Result? = switch outcome {
            case .win, .opponentForfeitWin: .win
            case .loss, .forfeit: .loss
            case .draw: .draw
            case .disconnected: nil
            }
            if let result {
                var records = (try? decoder.decode([String: VersusProfileStats].self, from: savedVersusRecords)) ?? [:]
                records[match.playerID, default: VersusProfileStats()].record(result, for: match.matchID)
                if let data = try? JSONEncoder().encode(records) { savedVersusRecords = data }
            }
        }
        versusOutcome = outcome
        requestedPopup = nil
        clock.schedule(after: -1)
    }

    private func forfeitVersus() {
        guard frame?.versus != nil, versusOutcome == nil else { return }
        finishVersus(.forfeit)
        versus.leave()
    }

    private func endVersusToLobby() {
        versus.leave(notifyOpponent: false)
        showMenu()
        versusOutcome = nil
        requestedPopup = nil
    }

    private func refreshContinues() {
        hasSavedGame = PTCanResume(0) != 0
        hasSavedMix = PTCanResume(1) != 0
    }

    private func bestRecord(_ value: Int, id: String) -> some View {
        Text(L10n.game("최고 기록 %lld", Int64(value)))
            .font(.system(size: 12, weight: .semibold, design: .monospaced))
            .foregroundStyle(chromeText.opacity(0.8))
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .accessibilityIdentifier(id)
    }

    private var sidebar: some View {
        let panel = PixelCorner(step: 2)
        return VStack(spacing: 8) {
            if let challenge = frame?.challenge {
                challengeHud(challenge)
            } else if let current = frame, let match = current.versus {
                versusHud(match, lines: current.lines)
                levelBadge(current)
            } else if let current = frame, !current.over {
                hudScore(current.score)
                levelBadge(current)
            }
            nextPreview
                .padding(.top, 3)

            Spacer(minLength: 0)

            if let current = frame {
                ZStack {
                    ShopCompanion(kind: wallet.equipped, mood: mascotMood(current), tint: brickLCDActive ? BrickLCDTheme.ink : mascotTint(current))
                }
                .frame(width: 46, height: 58)
                .padding(.bottom, 4)
                .allowsHitTesting(false)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(L10n.game("픽셀 캐릭터"))
                .accessibilityAddTraits(.isImage)
                .accessibilityIdentifier("gameplay-mascot")
            }
        }
        .padding(6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(brickLCDActive ? BrickLCDTheme.ink : ink)
        .background { panel.fill(brickLCDActive ? BrickLCDTheme.screen : ArcadeSkin.well.opacity(0.65)) }
        .overlay { panel.strokeBorder(brickLCDActive ? BrickLCDTheme.lip : ArcadeSkin.seam.opacity(0.55), lineWidth: 1).allowsHitTesting(false) }
    }

    private func versusHud(_ match: VersusFrame, lines: Int) -> some View {
        VStack(spacing: 6) {
            VersusOpponentMap(cells: versus.opponentCells, name: versus.opponentName, lines: versus.opponentLines)
            Text(L10n.game("내 공격 %lld", Int64(lines)))
                .foregroundStyle(ArcadeSkin.color(0x81e6cc))
            Text(L10n.game("철갑 대기 %lld", Int64(match.pending)))
                .foregroundStyle(match.pending == 0 ? ink.opacity(0.7) : gold)
                .accessibilityIdentifier("versus-pending")
            Text(L10n.game("철갑 %lld", Int64(match.armored)))
                .foregroundStyle(ink.opacity(0.72))
                .accessibilityIdentifier("versus-armored")
        }
        .font(.system(size: 10, weight: .bold, design: .monospaced))
        .lineLimit(1)
        .minimumScaleFactor(0.68)
    }

    private func mascotTint(_ current: Frame) -> Color {
        current.challenge?.theme?.tint ?? (current.mixed ? ArcadeSkin.amber : accent)
    }

    private func mascotMood(_ current: Frame) -> ChallengeMascotMood {
        if current.versus != nil && (versusOutcome == .win || versusOutcome == .opponentForfeitWin) { return .victory }
        if current.challenge?.won == true { return .victory }
        if current.over || current.challenge?.finished == true { return .defeat }
        if mascotReaction == .clear { return .clear }
        if current.danger { return .danger }
        return mascotReaction ?? .idle
    }

    private func challengeHud(_ frame: ChallengeFrame) -> some View {
        let tint = frame.theme?.tint ?? accent
        return VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(L10n.game("목표 줄")).font(.system(size: 10, weight: .semibold))
                Text("\(frame.cleared)/\(frame.target)")
                    .font(.system(size: 18, weight: .heavy, design: .monospaced))
                    .foregroundStyle(tint)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(L10n.game("남은 블록")).font(.system(size: 10, weight: .semibold))
                Text("\(frame.remaining)")
                    .font(.system(size: 18, weight: .heavy, design: .monospaced))
                    .foregroundStyle(tint)
            }
        }
        .lineLimit(1).minimumScaleFactor(0.68)
        .padding(.horizontal, 3)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("challenge-hud")
    }

    private func hudScore(_ score: Int) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(L10n.game("점수"))
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundStyle(brickLCDActive ? BrickLCDTheme.ink : ink.opacity(0.8))
            if brickLCDActive { BrickLCDDigits(value: score, height: 24) }
            else { PixelNumber(value: score, color: ArcadeSkin.color(0xb8f5e8), height: 26).accessibilityHidden(true) }
        }
        .padding(.horizontal, 5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(L10n.game("점수 %lld", Int64(score)))
        .accessibilityIdentifier("hud-점수")
    }

    private func levelBadge(_ current: Frame) -> some View {
        let badge = PixelCorner(step: 2)
        let isMax = current.levelMax
        let fraction = min(1, max(0, CGFloat(current.levelProgress) / CGFloat(max(1, current.levelGoal))))
        let tint = brickLCDActive ? BrickLCDTheme.ink : (isMax ? gold : accent)
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 3) {
                if isMax {
                    Text("LV").font(.system(size: 9, weight: .bold, design: .monospaced))
                } else {
                    Text(L10n.game("레벨")).font(.system(size: 10, weight: .semibold))
                }
                Spacer(minLength: 0)
                if brickLCDActive { BrickLCDDigits(value: current.level, height: 12).frame(width: 18) }
                else {
                    PixelNumber(value: current.level, color: tint, height: 12, alignment: .trailing)
                        .frame(width: 18).accessibilityHidden(true)
                }
                if isMax {
                    Text("MAX")
                        .font(.system(size: 8, weight: .heavy, design: .monospaced))
                        .fixedSize()
                }
            }
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Rectangle().fill(brickLCDActive ? BrickLCDTheme.lip.opacity(0.22) : well)
                    Rectangle().fill(tint)
                        .frame(width: (proxy.size.width * fraction).rounded(.down))
                }
            }
            .frame(height: 5)
        }
        .lineLimit(1).minimumScaleFactor(0.65)
        .foregroundStyle(tint)
        .padding(.horizontal, 5)
        .padding(.vertical, 5)
        .background { badge.fill(tint.opacity(0.11)) }
        .overlay { badge.strokeBorder(tint.opacity(0.5), lineWidth: 1).allowsHitTesting(false) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isMax ? L10n.game("레벨 %lld MAX", Int64(current.level)) : L10n.game("레벨 %lld", Int64(current.level)))
        .accessibilityIdentifier("hud-level")
    }

    private var nextPreview: some View {
        VStack(spacing: 3) {
            Text(ArcadeTile.name(frame?.nextPower) ?? L10n.game("다음"))
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
            Canvas { context, size in
                guard let frame else { return }
                let next = frame.next
                let coordinates = stride(from: 1, to: max(1, next.count - 1), by: 2).map { (next[$0], next[$0 + 1]) }
                guard let tiles = frame.nextTiles, tiles.count == coordinates.count,
                      let minX = coordinates.map(\.0).min(), let maxX = coordinates.map(\.0).max(),
                      let minY = coordinates.map(\.1).min(), let maxY = coordinates.map(\.1).max() else { return }
                let cols = CGFloat(maxX - minX + 1), rows = CGFloat(maxY - minY + 1)
                let c = min(12, min(size.width / cols, size.height / rows))
                let x = (size.width - cols * c) / 2, y = (size.height - rows * c) / 2
                for (i, coordinate) in coordinates.enumerated() {
                    let (col, row) = coordinate
                    tile(context, CGRect(x: x + CGFloat(col - minX) * c,
                                         y: y + CGFloat(row - minY) * c, width: c, height: c), tiles[i])
                }
            }
            .frame(width: 49, height: 31)
            .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 56)
        .background { PixelCorner(step: 2).fill(brickLCDActive ? BrickLCDTheme.screenShade.opacity(0.45) : well) }
        .overlay { PixelCorner(step: 2).strokeBorder(brickLCDActive ? BrickLCDTheme.lip : frameColor, lineWidth: 1) }
        .accessibilityLabel(ArcadeTile.name(frame?.nextPower).map { L10n.game("다음 블록: %@", $0) } ?? L10n.game("다음 블록"))
    }

    private var gameplayNotice: some View {
        Group {
            if let walletNotice {
                Text(walletNotice)
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .foregroundStyle(gold)
            }
        }
    }

    private var acceptsTouch: Bool {
        activePopup == nil && bombFlight == nil && scenePhase == .active && frame?.paused == false && frame?.over == false
    }

    private var touchPad: some View {
        Color.clear
            .overlay {
                VStack(spacing: 5) {
                    if tutorialLesson == .complete {
                        Label(L10n.game("1줄 삭제"), systemImage: "checkmark.circle.fill")
                            .font(.system(.headline, design: .monospaced, weight: .black))
                            .foregroundStyle(ArcadeSkin.color(0x80ebcf))
                            .accessibilityIdentifier("tutorial-first-line")
                    } else if !tutorialHintVisible, tutorialLesson?.needsGesture == true {
                        Text(L10n.game("여기서 움직여보세요"))
                            .font(.caption2)
                            .foregroundStyle(ink.opacity(0.70))
                    }
                }
                .padding(.horizontal, 8)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(L10n.game("터치 영역"))
            .accessibilityIdentifier("arcade-touch-pad")
    }

    private func iconButton(_ icon: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .heavy))
                .foregroundStyle(chromeText)
        }
        .buttonStyle(PixelIconKeycap(tint: chromeText,
                                    face: brickLCDActive ? chromeWell : ArcadeSkin.color(0x211a2b),
                                    pressedFace: brickLCDActive ? chromeKey : ArcadeSkin.color(0x32283c)))
        .accessibilityLabel(label)
    }

    private func tile(_ context: GraphicsContext, _ rect: CGRect, _ id: Int) {
        if brickLCDActive {
            guard id > 0 else { return }
            BrickLCDTheme.tile(context, in: rect, id: id, scale: displayScale)
            return
        }
        if let theme = frame?.challenge?.theme ?? soloChapterSkin,
           ChallengeBlockSkin.draw(context, in: rect, tile: id, theme: theme.id, scale: displayScale) {
            return
        }
        let fill, edge: Color
        switch id {
        case 13: (fill, edge) = (Color(rgb: 0x637582), Color(rgb: 0xc1d3df))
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
        case 13:
            mark = [0b1000001,0b0100010,0b0010100,0b0001000,0b0010100,0b0100010,0b1000001]
        default: mark = nil
        }
        PixelBlockSprite.draw(context, in: rect, fill: fill, shine: edge, mark: mark, scale: displayScale)
    }

    private var gameplayItems: some View {
        HStack(spacing: 7) {
            HStack(spacing: 4) {
                CoinTileMark(lcd: brickLCDActive).frame(width: 20, height: 20).accessibilityHidden(true)
                Text(wallet.coins, format: .number).monospacedDigit()
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
            .font(.system(size: 13, weight: .heavy, design: .monospaced))
            .foregroundStyle(brickLCDActive ? chromeAccent : gold)
            .padding(.horizontal, 6)
            .frame(minHeight: 36)
            .background { PixelCorner(step: 2).fill(chromeWell) }
            .accessibilityLabel(L10n.game("보유 코인 %lld", Int64(wallet.coins)))
            .accessibilityIdentifier("gameplay-coin-balance")
            if frame?.mixed == true {
                itemButton("arrow.triangle.2.circlepath", ready: frame?.itemSwapReady == true,
                           title: L10n.game("다음 블록 교체"), count: wallet.swaps, command: "itemSwap", id: "gameplay-item-swap")
                itemButton("burst.fill", ready: frame?.itemBombReady == true,
                           title: L10n.game("폭탄"), count: wallet.bombs, command: "itemBomb", id: "gameplay-item-bomb")
            }
        }
    }

    private func itemButton(_ icon: String, ready: Bool, title: String, count: Int,
                            command: String, id: String) -> some View {
        Button { action(command) } label: {
            HStack(spacing: 3) {
                Image(systemName: icon)
                Text(count, format: .number).monospacedDigit().lineLimit(1)
            }
            .font(.system(size: 12, weight: .heavy, design: .monospaced))
            .foregroundStyle(count > 0 && ready ? chromeText : chromeText.opacity(0.45))
            .padding(.horizontal, 6)
            .frame(minWidth: 44, minHeight: 44)
            .background { PixelCorner(step: 2).fill(count > 0 ? chromeKey : chromeWell) }
            .overlay { PixelCorner(step: 2).strokeBorder(chromeEdge, lineWidth: 1).allowsHitTesting(false) }
        }
        .buttonStyle(PixelButton())
        .disabled(count == 0 || !ready || !acceptsTouch)
        .accessibilityLabel(title)
        .accessibilityValue(L10n.game("%lld개", Int64(count)))
        .accessibilityIdentifier(id)
    }

    private func updateWallet(_ update: (inout PixelWallet) -> Void) {
        var next = wallet
        update(&next)
        guard next != wallet, let data = try? JSONEncoder().encode(next) else { return }
        savedWallet = data
        wallet = next
    }

    private func selectProduct(_ product: ShopProduct) {
        guard let walletProduct = WalletProduct(rawValue: product.rawValue) else { return }
        updateWallet { _ = $0.buy(walletProduct, cost: product.price) }
        if product == .brickTheme && wallet.brickEquipped { chapterThemeID = -1 }
    }

    private var equippedChapterTheme: ChallengeTheme? {
        guard ChallengeProgress.themeEarned(chapterThemeID, in: challengeProgress) else { return nil }
        return ChallengeTheme.all.first { $0.id == chapterThemeID }
    }

    private var soloChapterSkin: ChallengeTheme? {
        guard let frame, frame.challenge == nil, frame.versus == nil, tutorialLesson == nil else { return nil }
        return equippedChapterTheme
    }

    private func equipChapterTheme(_ id: Int) {
        guard ChallengeProgress.themeEarned(id, in: challengeProgress) else { return }
        updateWallet { $0.selectTheme(nil) }
        chapterThemeID = id
    }

    private func showWalletNotice(_ message: String) {
        walletNotice = message
        walletNoticeUntil = Date().addingTimeInterval(1.6)
    }

    private var practiceFromHelp: (() -> Void)? {
        guard frame == nil else { return nil }
        return {
            requestedPopup = nil
            refreshContinues()
            startTutorial(restoringSave: hasSavedGame)
        }
    }

    private func tutorialContact(_ touching: Bool) {
        tutorialTouching = touching
        if touching { tutorialActivity &+= 1 }
    }

    private func startTutorial(restoringSave: Bool = false) {
        tutorialRestoresSave = restoringSave
        tutorialTouching = false
        tutorialLesson = .move
        action("startTutorial")
        if frame == nil { tutorialLesson = nil }
    }

    private func skipTutorialWelcome() {
        action("start")
        if frame != nil { tutorialFinished = true }
    }

    private func skipTutorialPractice() {
        guard tutorialLesson?.needsGesture == true else { return }
        tutorialLesson = nil
        if tutorialRestoresSave { action("resume") } else { action("start") }
        tutorialRestoresSave = false
        tutorialFinished = true
    }

    private func finishTutorial() {
        guard tutorialLesson == .complete else { return }
        tutorialLesson = nil
        if tutorialRestoresSave { action("resume") } else { action("finishTutorial") }
        tutorialRestoresSave = false
        tutorialFinished = true
    }

    private func mainMenuAction(_ command: String) {
        let mode: SoloSave? = command == "start" ? .classic : (command == "startMix" ? .arcade : nil)
        if let mode, PTCanResume(mode.slot) != 0 {
            requestedPopup = .replaceSavedGame(mode)
        } else {
            action(command)
        }
    }

    private func action(_ command: String) {
        let lesson = tutorialLesson
        if let lesson, command != "startTutorial", !lesson.allows(command) { return }
        if frame?.versus != nil && versusOutcome != nil && command != "menu" { return }
        let requestedItem: WalletProduct? = command == "itemSwap" ? .swap : command == "itemBomb" ? .bomb : nil
        if let requestedItem {
            let count = requestedItem == .swap ? wallet.swaps : wallet.bombs
            guard count > 0, acceptsTouch, frame?.mixed == true, frame?.challenge == nil, frame?.versus == nil else { return }
        }
        guard let result = command.withCString({ PTGame($0) }) else {
            if command == "resume" || command == "resumeMix" { refreshContinues() }
            if requestedItem != nil { showWalletNotice(L10n.game("지금은 사용할 수 없어요.")) }
            clock.schedule(after: PTNextTick())
            return
        }
        defer { free(result) }
        let data = Data(bytes: result, count: strlen(result))
        guard let updated = try? decoder.decode(Frame.self, from: data) else { return }
        let previous = frame
        let newRun = command == "restart" || command == "start" || command == "startMix"
            || command == "startTutorial" || command == "resume" || command == "resumeMix" || command.hasPrefix("challenge:") || command.hasPrefix("versus:")
        frame = updated
        let spawned = newRun || (command == "tick" && previous?.activeCells == nil && previous?.drop == nil)
        if spawned, !reduceMotion, updated.activeCells != nil, command != "resume", command != "resumeMix" {
            entryStarted = Date()
        } else if command != "tick" || updated.activeCells == nil {
            // Player input takes effect immediately at the real piece position.
            entryStarted = nil
        }
        if (newRun && lesson == nil && command != "startTutorial") || command == "finishTutorial" {
            let playedMode: HomeMode = updated.versus != nil ? .versus
                : updated.challenge != nil ? .challenge : updated.mixed ? .arcade : .classic
            UserDefaults.standard.set(playedMode.key, forKey: HomeMode.lastPlayedKey)
            selectedHomeMode = playedMode
        }
        if newRun {
            newlyUnlockedChapter = nil
            coinFlashes.removeAll()
            walletNotice = nil
            bombFlight = nil
            sandTrails = []
            blastBursts = []
            mascotReaction = nil
            mascotReactionUntil = .distantPast
        }
        if !newRun, lesson == nil, command != "finishTutorial", let previous,
           updated.versus == nil, updated.challenge == nil,
           previous.challenge == nil, previous.versus == nil, !previous.over {
            let cleared = max(0, updated.lines - previous.lines)
            if cleared > 0 { profileLines += cleared }
        }
        var visualDelay: TimeInterval = 0
        var coinGain = 0
        if let requestedItem, updated.itemUsed == requestedItem.rawValue {
            updateWallet { _ = $0.use(requestedItem) }
            if requestedItem == .bomb, let previous, let target = updated.itemBombCenter,
               target.count == 2, !reduceMotion {
                visualDelay = 0.32
                bombFlight = BombFlight(target: target, start: Date(), duration: visualDelay, previous: previous)
            }
        }
        if let run = updated.coinRunID {
            updateWallet { coinGain = $0.collect(run: run, total: updated.coinsEarned ?? 0, mixed: updated.mixed) }
        }
        if coinGain > 0 {
            let cells = (updated.coinPickups ?? []).filter { (0..<200).contains($0) }
            if !cells.isEmpty && !newRun {
                let now = Date()
                coinFlashes.removeAll { now.timeIntervalSince($0.start) >= CoinPickupFlash.duration }
                coinFlashes += cells.prefix(coinGain).enumerated().map { i, index in
                    CoinPickupFlash(cell: index, start: now.addingTimeInterval(Double(i) * 0.025))
                }
                coinFlashDeadline = coinFlashes.last!.start.addingTimeInterval(CoinPickupFlash.duration)
            }
        }
        if let triggered = updated.impact {
            let time = Date().addingTimeInterval(visualDelay)
            let bursts = triggered.bombs ?? []
            if !bursts.isEmpty {
                blastBursts = bursts
                blastStarted = time
                if visualDelay == 0 && hapticsEnabled { blastFeedback.impactOccurred() }
            }
            if let trails = triggered.trails, !trails.isEmpty {
                sandTrails = trails
                sandStarted = time.addingTimeInterval(bursts.isEmpty ? 0 : (bursts.map(\.delay).max() ?? 0) + 0.055)
            }
        }
        clock.schedule(after: bombFlight == nil ? PTNextTick() : -1)
        if updated.versus != nil {
            versus.publishLines(updated.lines)
            versus.publishBoard(updated.cells)
            if updated.over && !versusLocalLost {
                versusLocalLost = true
                finishVersus(versusRemoteLost ? .draw : .loss)
                versus.reportLoss()
            }
        } else if let challenge = updated.challenge {
            if challenge.won {
                let progress = ChallengeProgress.markingCleared(challenge.stage, in: challengeProgress)
                if progress != challengeProgress {
                    if let theme = challenge.theme,
                       !ChallengeProgress.themeEarned(theme.id, in: challengeProgress),
                       ChallengeProgress.themeEarned(theme.id, in: progress) {
                        newlyUnlockedChapter = theme
                    }
                    challengeProgress = progress
                }
                updateWallet { _ = $0.grantChallenge(stage: challenge.stage) }
            }
        } else if updated.mixed {
            if updated.score > mixBest { mixBest = updated.score }
        } else if lesson == nil, updated.score > classicBest {
            classicBest = updated.score
        }
        let effects = updated.sounds ?? []
        if !newRun, let previous, !updated.over, updated.challenge?.finished != true {
            if updated.lines > previous.lines || effects.contains("clear") || effects.contains("multi") {
                mascotReaction = .clear
                mascotReactionUntil = Date().addingTimeInterval(0.58)
            } else if mascotReaction != .clear {
                let placedChallengePiece = (updated.challenge?.remaining ?? 0) < (previous.challenge?.remaining ?? 0)
                if effects.contains("lock") || placedChallengePiece {
                    mascotReaction = .placing
                    mascotReactionUntil = Date().addingTimeInterval(0.27)
                }
            }
        }
        if hapticsEnabled {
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
        }
        if soundEnabled {
            let pickedUp = coinGain > 0 && !newRun && !(updated.coinPickups ?? []).isEmpty
            audio.play(pickedUp ? effects + ["coin"] : effects, volume: Float(effectsVolume))
        }
        if let lesson {
            let next = lesson.result(after: command, feedback: updated.feedback, sounds: effects, lines: updated.lines)
            if lesson != next {
                tutorialHintVisible = false
                tutorialLesson = next
            }
        }
    }
}

struct PixelButton: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.78 : 1)
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.10), value: configuration.isPressed)
    }
}
