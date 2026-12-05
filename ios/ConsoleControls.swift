import SwiftUI
import UIKit

struct ConsoleControls: View {
    let send: (String) -> Void

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 7)
                    .fill(Color(red: 0.06, green: 0.06, blue: 0.11))
                    .frame(width: 116, height: 42)
                RoundedRectangle(cornerRadius: 7)
                    .fill(Color(red: 0.06, green: 0.06, blue: 0.11))
                    .frame(width: 42, height: 100)
                key("left", "arrow.left", "왼쪽").offset(x: -36)
                key("right", "arrow.right", "오른쪽").offset(x: 36)
                key("rotate", "arrow.up", "회전").offset(y: -28)
                key("down", "arrow.down", "내리기").offset(y: 28)
                Circle().fill(Color(white: 0.20)).frame(width: 13, height: 13)
                    .overlay { Circle().strokeBorder(.white.opacity(0.1), lineWidth: 1) }
                    .allowsHitTesting(false)
            }
            .frame(width: 116, height: 100)
            Spacer(minLength: 4)
            HStack(spacing: 12) {
                actionKey("drop", "arrow.down.to.line", "낙하", color: Color(red: 0.42, green: 0.37, blue: 0.62))
                    .offset(y: 14)
                actionKey("rotate", "arrow.clockwise", "회전", color: Color(red: 0.68, green: 0.39, blue: 0.86))
                    .offset(y: -14)
            }
        }
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity)
    }

    private func key(_ command: String, _ icon: String, _ label: String) -> some View {
        Button {} label: {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(Color(red: 0.81, green: 0.79, blue: 0.91))
                .frame(width: 44, height: 44)
        }
        .buttonStyle(ConsoleKeyStyle(color: Color(red: 0.14, green: 0.15, blue: 0.22), round: false,
                                     repeats: command != "rotate") { send(command) })
        .accessibilityLabel(label)
        .accessibilityIdentifier("console-" + (icon == "arrow.up" ? "up" : command))
        .accessibilityAction { send(command) }
    }

    private func actionKey(_ command: String, _ icon: String, _ label: String, color: Color) -> some View {
        Button {} label: {
            VStack(spacing: 3) {
                Image(systemName: icon).font(.system(size: 24, weight: .bold))
                Text(label).font(.system(size: 10, weight: .bold, design: .monospaced))
            }
            .foregroundStyle(Color(red: 0.96, green: 0.91, blue: 1))
            .frame(width: 60, height: 60)
        }
        .buttonStyle(ConsoleKeyStyle(color: color, round: true, repeats: false) { send(command) })
        .accessibilityLabel(command == "drop" ? "즉시 낙하" : label)
        .accessibilityIdentifier("console-" + command)
        .accessibilityAction { send(command) }
    }
}

private struct ConsoleKeyStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    @State private var repeating: Task<Void, Never>?
    @State private var feedback = UIImpactFeedbackGenerator(style: .rigid)
    let color: Color
    let round: Bool
    let repeats: Bool
    let perform: () -> Void

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: round ? 30 : 5)
        configuration.label
            .background(color, in: shape)
            .overlay {
                shape.strokeBorder(Color(red: 0.49, green: 0.38, blue: 0.66)
                    .opacity(configuration.isPressed ? 0.3 : 0.9), lineWidth: 1)
            }
            .background {
                shape.fill(.black.opacity(0.7)).offset(y: 3)
            }
            .offset(y: configuration.isPressed ? 3 : 0)
            .opacity(enabled ? 1 : 0.35)
            .contentShape(shape)
            .onAppear { feedback.prepare() }
            .onChange(of: configuration.isPressed) { _, pressed in
                repeating?.cancel()
                repeating = nil
                guard enabled else { return }
                if pressed {
                    feedback.impactOccurred(intensity: round ? 1 : 0.8)
                    perform()
                    if repeats {
                        repeating = Task { @MainActor in
                            do {
                                try await Task.sleep(for: .milliseconds(230))
                                while !Task.isCancelled {
                                    perform()
                                    feedback.impactOccurred(intensity: 0.45)
                                    try await Task.sleep(for: .milliseconds(85))
                                }
                            } catch {}
                        }
                    }
                } else {
                    feedback.impactOccurred(intensity: 0.25)
                }
                feedback.prepare()
            }
            .onChange(of: enabled) { _, _ in
                repeating?.cancel()
                repeating = nil
            }
            .onDisappear { repeating?.cancel(); repeating = nil }
    }
}
