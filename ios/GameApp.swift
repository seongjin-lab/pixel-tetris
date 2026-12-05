import AVFoundation
import Combine
import SwiftUI
import UIKit

private let backdrop = Color(rgb: 0x101222)
private let well = Color(rgb: 0x090b16)
private let ink = Color(rgb: 0xe4dbfb)
private let accent = Color(rgb: 0xdd8dff)
private let frameColor = Color(rgb: 0x786799)
private let gold = Color(rgb: 0xffd553)

private let fills = [0x26c6da, 0x6486ff, 0xffa44b, 0xffd553, 0x63d98b, 0xcc7cf4, 0xff6786].map { Color(rgb: $0) }
private let edges = [0xa0f2ff, 0xb4c6ff, 0xffd39b, 0xffefae, 0xb8f9bf, 0xedd0ff, 0xffbdc9].map { Color(rgb: $0) }
private let ghostFills = [0x102f3b, 0x1a243f, 0x382a20, 0x383321, 0x193227, 0x2c223e, 0x381e2b].map { Color(rgb: $0) }
private let ghostEdges = [0x25606c, 0x3a4e80, 0x795437, 0x776637, 0x376b50, 0x694778, 0x783f51].map { Color(rgb: $0) }

private extension Color {
    init(rgb: Int) {
        self.init(red: Double((rgb >> 16) & 255) / 255,
                  green: Double((rgb >> 8) & 255) / 255,
                  blue: Double(rgb & 255) / 255)
    }
}

private struct Frame: Decodable {
    let feedback: String

    let cells, next: [Int]
    let score, lines, level, combo, comboPoints, multi, linePoints: Int
    let paused, over, bright: Bool
    let sounds: [String]?
    let drop: DropFrame?
}

private struct DropFrame: Decodable {
    let id: Int
    let cells: [[Int]]
    let offset: CGFloat
}

@main
struct PixelTetrisApp: App {
    var body: some Scene {
        WindowGroup { GameView().preferredColorScheme(.dark) }
    }
}

private struct GameView: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var frame: Frame?
    @State private var swipe = SwipeInput()
    @GestureState private var touching = false
    @State private var movementFeedback = MovementFeedback()
    @State private var rotationFeedback = UIImpactFeedbackGenerator(style: .light)
    @State private var landingFeedback = UIImpactFeedbackGenerator(style: .medium)
    @State private var clearFeedback = UINotificationFeedbackGenerator()
    @StateObject private var clock = GameClock()
    @StateObject private var audio = GameAudio()
    private let decoder = JSONDecoder()
    @AppStorage("classicHighScore") private var classicBest = 0
    @State private var hasSavedGame = false
    @State private var showingSettings = false
    @State private var resumeAfterSettings = false
    @AppStorage("buttonControls") private var buttonControls = false
    @AppStorage("horizontalSensitivity") private var horizontalSensitivity = 1.0
    @AppStorage("soundEnabled") private var soundEnabled = true

    var body: some View {
        GeometryReader { geometry in
            let panelWidth = min(500, geometry.size.width - 24)
            let cell = floor(min(panelWidth / 10, (geometry.size.height - 157) / 20))
            VStack(spacing: buttonControls ? 6 : 8) {
                if buttonControls {
                    HStack(spacing: 4) {
                        statusBar
                        if let frame {
                            iconButton(frame.paused ? "play.fill" : "pause.fill", frame.paused ? "계속" : "일시정지") {
                                action("pause")
                            }.disabled(frame.over)
                        }
                        iconButton("gearshape.fill", "설정") { openSettings() }
                    }.frame(height: 44)
                } else {
                    header.frame(height: 44)
                    statusBar.frame(height: 49)
                }
                board(cell)
                if buttonControls {
                    ConsoleControls { action($0, buttonInput: true) }
                        .frame(height: 100)
                        .disabled(frame == nil || frame?.paused == true || frame?.over == true ||
                                  showingSettings || scenePhase != .active)
                } else {
                    footer.frame(height: 32)
                }
            }
            .frame(width: panelWidth)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(backdrop.ignoresSafeArea())
        .sheet(isPresented: $showingSettings, onDismiss: {
            swipe.reset()
            if resumeAfterSettings && scenePhase == .active && frame?.paused == true {
                action("pause")
            }
            resumeAfterSettings = false
        }) { settings }
        .onAppear {
            let directory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            if let path = directory?.appendingPathComponent("pixel-tetris/classic-run-v1.json").path {
                path.withCString { PTSetSavePath($0) }
            }
            hasSavedGame = PTCanResume() != 0
            audio.prepare()
            movementFeedback.prepare()
            rotationFeedback.prepare()
            landingFeedback.prepare()
            clearFeedback.prepare()
            clock.start { action("tick") }
            if frame != nil { clock.schedule(after: PTNextTick()) }
        }
        .onDisappear { clock.stop(); audio.stop() }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active {
                swipe.reset()
                action("background")
                clock.schedule(after: -1)
                audio.stop()
            }
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            Text("▰  픽셀 테트리스")
                .font(.system(size: 19, weight: .heavy, design: .monospaced))
                .foregroundStyle(accent)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
            Spacer(minLength: 0)
            if let frame {
                iconButton(frame.paused ? "play.fill" : "pause.fill", frame.paused ? "계속" : "일시정지") {
                    action("pause")
                }
                .disabled(frame.over)
                iconButton("arrow.counterclockwise", "다시 시작") { action("restart") }
                iconButton("house.fill", "메인 메뉴") { showMenu() }
            }
            iconButton("gearshape.fill", "설정") { openSettings() }
        }
        .frame(maxWidth: 500)
    }

    private func openSettings() {
        resumeAfterSettings = frame != nil && frame?.paused == false && frame?.over == false
        if resumeAfterSettings { action("pause") }
        swipe.reset()
        audio.stop()
        showingSettings = true
    }

    private var settings: some View {
        NavigationStack {
            Form {
                Section("조작 방식") {
                    Picker("조작 방식", selection: $buttonControls) {
                        Text("터치·스와이프").tag(false)
                        Text("게임패드 버튼").tag(true)
                    }
                    .pickerStyle(.segmented)
                    Text(buttonControls ? "방향키를 길게 누르면 연속 이동합니다. 회전과 즉시 낙하는 오른쪽 버튼을 누르세요." :
                         "보드를 탭하면 회전하고, 손가락을 좌우로 밀면 이동합니다.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Section {
                    HStack {
                        Text("좌우 이동 민감도")
                        Spacer()
                        Text(String(format: "%.1f배", horizontalSensitivity))
                            .monospacedDigit().foregroundStyle(accent)
                    }
                    Slider(value: $horizontalSensitivity, in: 0.5...2, step: 0.1) {
                        Text("좌우 이동 민감도")
                    } minimumValueLabel: {
                        Text("둔하게").font(.caption)
                    } maximumValueLabel: {
                        Text("민감하게").font(.caption)
                    }.tint(accent)
                    Button("기본값으로 되돌리기") { horizontalSensitivity = 1 }
                        .foregroundStyle(accent)
                } footer: {
                    Text("터치·스와이프 방식에서 높을수록 손가락을 짧게 움직여도 블록이 이동합니다. 설정은 자동으로 저장됩니다.")
                }
                if frame != nil {
                    Section("게임") {
                        Button("다시 시작") {
                            action("restart")
                            resumeAfterSettings = false
                            showingSettings = false
                        }
                        Button("메인 메뉴") {
                            showMenu()
                            resumeAfterSettings = false
                            showingSettings = false
                        }
                    }
                }
                Section {
                    Toggle("효과음", isOn: $soundEnabled).tint(accent)
                }
            }
            .navigationTitle("설정")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("완료") { showingSettings = false }
                        .foregroundStyle(accent)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func board(_ cell: CGFloat) -> some View {
        Canvas { context, _ in
            for row in 0..<20 {
                for col in 0..<10 {
                    let rect = CGRect(x: CGFloat(col) * cell, y: CGFloat(row) * cell, width: cell, height: cell)
                    let id = frame?.cells[row * 10 + col] ?? 0
                    if id == 0 {
                        let dot = CGRect(x: rect.midX - 1, y: rect.midY - 1, width: 2, height: 2)
                        context.fill(Path(dot), with: .color(Color(rgb: 0x252840)))
                    } else {
                        tile(context, rect, id)
                    }
                }
            }
            if let drop = frame?.drop {
                if drop.offset > 1 {
                    for point in drop.cells {
                        tile(context, fallingTile(point, cell, offset: drop.offset - 1.25), -drop.id)
                    }
                }
                for point in drop.cells {
                    tile(context, fallingTile(point, cell, offset: drop.offset), drop.id)
                }
            }
        }
        .frame(width: 10 * cell, height: 20 * cell)
        .clipped()
        .background(well)
        .overlay { Rectangle().strokeBorder(frameColor, lineWidth: 1) }
        .overlay(alignment: .top) {
            if buttonControls, let frame, frame.comboPoints > 0 || frame.multi > 1 {
                footer.padding(6).background(backdrop.opacity(0.9)).allowsHitTesting(false)
            }
        }
        .contentShape(Rectangle())
        .gesture(boardGesture(cell), including: !buttonControls && frame != nil && frame?.paused == false && frame?.over == false ? .gesture : .none)
        .onChange(of: touching) { _, active in
            if !active { swipe.reset() }
        }
        .overlay {
            if frame == nil {
                VStack(spacing: 12) {
                    if hasSavedGame {
                        menuButton("이어하기", "resume", icon: "play.fill")
                    }
                    menuButton("새 게임", "start", icon: "plus")
                }
                .padding(20)
                .background(backdrop)
                .overlay { Rectangle().strokeBorder(frameColor, lineWidth: 1) }
            } else if frame?.over == true {
                overlay("게임 종료", "다시 시작", "restart", icon: "arrow.counterclockwise")
            } else if frame?.paused == true {
                overlay("일시정지", "계속하기", "pause", icon: "play.fill")
            }
        }
    }

    private func fallingTile(_ point: [Int], _ cell: CGFloat, offset: CGFloat) -> CGRect {
        CGRect(x: CGFloat(point[0]) * cell, y: (CGFloat(point[1]) + offset) * cell,
               width: cell, height: cell)
    }

    private func overlay(_ title: String, _ button: String, _ command: String, icon: String) -> some View {
        VStack(spacing: 16) {
            Text(title)
                .font(.system(size: 19, weight: .heavy, design: .monospaced))
                .foregroundStyle(ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            menuButton(button, command, icon: icon)
        }
        .padding(20)
        .background(backdrop)
        .overlay { Rectangle().strokeBorder(frameColor, lineWidth: 1) }
        .padding(5)
    }

    private func showMenu() {
        action("menu")
        frame = nil
        hasSavedGame = PTCanResume() != 0
        clock.schedule(after: -1)
        swipe.reset()
    }

    private func menuButton(_ button: String, _ command: String, icon: String) -> some View {
        Button { action(command) } label: {
            Label(button, systemImage: icon)
                .font(.headline)
                .foregroundStyle(backdrop)
                .padding(.horizontal, 18)
                .frame(minHeight: 48)
                .background(accent)
        }
        .buttonStyle(PixelButton())
        .accessibilityIdentifier(command)
    }

    private var statusBar: some View {
        HStack(spacing: 12) {
            stat("점수", frame?.score ?? 0)
                .frame(maxWidth: .infinity)
            stat("최고", classicBest)
                .frame(maxWidth: .infinity)
            VStack(spacing: 3) {
                Text("줄").font(.caption2)
                Text(String(frame?.lines ?? 0))
                    .font(.system(size: 14, weight: .bold, design: .monospaced))
                    .foregroundStyle(accent).lineLimit(1).minimumScaleFactor(0.5)
            }.frame(maxWidth: .infinity)
            stat("레벨", frame?.level ?? 1)
                .frame(maxWidth: .infinity)
            Rectangle()
                .fill(frameColor)
                .frame(width: 1, height: 28)
                .accessibilityHidden(true)
            VStack(spacing: 2) {
                Text("다음 블록").font(.caption2)
                Canvas { context, size in
                    guard let next = frame?.next else { return }
                    let coordinates = stride(from: 1, to: next.count, by: 2).map { (next[$0], next[$0 + 1]) }
                    guard let minX = coordinates.map(\.0).min(), let maxX = coordinates.map(\.0).max(),
                          let minY = coordinates.map(\.1).min(), let maxY = coordinates.map(\.1).max() else { return }
                    let cell: CGFloat = 10
                    let x = (size.width - CGFloat(maxX - minX + 1) * cell) / 2
                    let y = (size.height - CGFloat(maxY - minY + 1) * cell) / 2
                    for (col, row) in coordinates {
                        tile(context, CGRect(x: x + CGFloat(col - minX) * cell,
                                             y: y + CGFloat(row - minY) * cell, width: cell, height: cell), next[0])
                    }
                }
                .frame(width: 62, height: 22)
            }
        }
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(ink)
        .background(well)
        .overlay { Rectangle().strokeBorder(frameColor, lineWidth: 1) }
    }

    private func stat(_ label: String, _ value: Int) -> some View {
        VStack(spacing: 3) {
            Text(label).font(.caption2)
            Text(value, format: .number.grouping(.never))
                .font(.system(size: 16, weight: .bold, design: .monospaced))
                .foregroundStyle(accent)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        }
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
            } else if buttonControls {
                Text("방향키 길게 누르기 · 연속 이동")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(ink.opacity(0.72))
            } else {
                Text("탭 회전  ·  좌우로 이동\n아래로 끌어 내리기  ·  빠르게 쓸어 즉시 낙하")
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

    private func boardGesture(_ cell: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($touching) { _, state, _ in state = true }
            .onChanged { value in
                let commands = swipe.gesture.update(translation: value.translation, predicted: value.predictedEndTranslation,
                                            time: value.time, cell: cell, sensitivity: CGFloat(horizontalSensitivity))
                for command in commands { action(command) }
            }
            .onEnded { value in
                let commands = swipe.gesture.finish(translation: value.translation, predicted: value.predictedEndTranslation,
                                            time: value.time, cell: cell, sensitivity: CGFloat(horizontalSensitivity))
                for command in commands { action(command) }
            }
    }

    private func iconButton(_ icon: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(accent)
                .frame(width: 38, height: 44)
                .background(well)
        }
        .buttonStyle(PixelButton())
        .accessibilityLabel(label)
    }

    private func tile(_ context: GraphicsContext, _ rect: CGRect, _ id: Int) {
        let fill, edge: Color
        switch id {
        case 8: (fill, edge) = (ink, accent)
        case 9: (fill, edge) = (frameColor, ink)
        case -7 ... -1: (fill, edge) = (ghostFills[-id - 1], ghostEdges[-id - 1])
        case 1 ... 7: (fill, edge) = (fills[id - 1], edges[id - 1])
        default: return
        }
        context.fill(Path(rect), with: .color(fill))
        let highlight = CGRect(x: rect.minX, y: rect.minY, width: max(2, floor(rect.width / 4)), height: rect.height)
        context.fill(Path(highlight), with: .color(edge))
    }

    private func action(_ command: String, buttonInput: Bool = false) {
        guard let result = command.withCString({ PTGame($0) }) else {
            if command == "resume" { hasSavedGame = PTCanResume() != 0 }
            clock.schedule(after: PTNextTick())
            return
        }
        defer { free(result) }
        let data = Data(bytes: result, count: strlen(result))
        guard let updated = try? decoder.decode(Frame.self, from: data) else { return }
        frame = updated
        clock.schedule(after: PTNextTick())
        if updated.score > classicBest { classicBest = updated.score }
        let effects = updated.sounds ?? []
        if !buttonInput && updated.feedback == "move" {
            movementFeedback.pulse()
        } else if !buttonInput && updated.feedback == "drop" {
            rotationFeedback.impactOccurred(intensity: 0.65)

        }
        if !buttonInput && effects.contains("rotate") {
            rotationFeedback.impactOccurred()
        }
        if effects.contains("clear") || effects.contains("multi") {
            clearFeedback.notificationOccurred(.success)
        } else if effects.contains("lock") || effects.contains("over") {
            landingFeedback.impactOccurred()
        }
        guard soundEnabled else { return }
        audio.play(effects)
    }
}

private struct PixelButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.contentShape(Rectangle()).opacity(configuration.isPressed ? 0.7 : 1)
    }
}
