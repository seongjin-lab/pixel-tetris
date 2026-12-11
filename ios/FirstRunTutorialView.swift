import SwiftUI

struct FirstRunTutorialView: View {
    let start: () -> Void
    let skip: () -> Void

    var body: some View {
        let rim = PixelCorner(step: 5)
        let mint = ArcadeSkin.color(0x80ebcf)
        ViewThatFits(in: .vertical) {
            card(rim: rim, mint: mint)
            ScrollView { card(rim: rim, mint: mint) }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(ArcadeSkin.backdrop)
    }

    private func card(rim: PixelCorner, mint: Color) -> some View {
        VStack(alignment: .leading, spacing: 17) {
            PixelHeroArtwork()
                .aspectRatio(344.0 / 188.0, contentMode: .fit)
                .clipShape(rim)
                .accessibilityHidden(true)
            Text(L10n.content("첫 판 시작하기"))
                .font(.system(.title2, design: .monospaced, weight: .black))
                .foregroundStyle(ArcadeSkin.ink)
                .accessibilityAddTraits(.isHeader)
            Text(L10n.content("이동, 회전, 낙하를 연습해 한 줄을 지우세요. 그 판에서 바로 클래식을 이어가요."))
                .font(.subheadline)
                .foregroundStyle(ArcadeSkin.ink.opacity(0.83))
                .fixedSize(horizontal: false, vertical: true)
            Button(action: start) {
                Label(L10n.content("조작 연습하기"), systemImage: "play.fill")
                    .font(.system(.headline, design: .monospaced, weight: .heavy))
                    .padding(.horizontal, 12)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .foregroundStyle(ArcadeSkin.well)
                    .background { PixelCorner(step: 2).fill(mint) }
            }
            .buttonStyle(PixelButton())
            .accessibilityIdentifier("tutorial-start")
            Button(action: skip) {
                Text(L10n.content("건너뛰고 클래식 시작"))
                    .font(.system(.subheadline, weight: .semibold))
                    .foregroundStyle(ArcadeSkin.ink.opacity(0.81))
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(PixelButton())
            .accessibilityIdentifier("tutorial-skip")
        }
        .padding(19)
        .frame(maxWidth: 395)
        .background { rim.fill(ArcadeSkin.well) }
        .overlay { rim.strokeBorder(mint.opacity(0.48), lineWidth: 1).allowsHitTesting(false) }
    }
}

struct FirstRunLessonBar: View {
    let lesson: FirstRunLesson
    let skip: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Text(lesson.needsGesture ? "\(lesson.rawValue + 1)/4" : (lesson == .complete ? "✓" : "···"))
                .font(.system(.caption, design: .monospaced, weight: .heavy))
                .foregroundStyle(ArcadeSkin.color(0x80ebcf))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(lesson.title)
                    .font(.system(.subheadline, weight: .heavy))
                    .foregroundStyle(lesson == .complete ? ArcadeSkin.color(0x80ebcf) : ArcadeSkin.ink)
                    .accessibilityIdentifier("tutorial-step")
                Text(lesson.hint)
                    .font(.caption2)
                    .foregroundStyle(ArcadeSkin.ink.opacity(0.83))
                    .lineLimit(2)
            }
            Spacer(minLength: 3)
            if lesson.needsGesture {
                Button(L10n.content("건너뛰기"), action: skip)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(ArcadeSkin.color(0x80ebcf))
                    .padding(.horizontal, 3)
                    .frame(minHeight: 44)
                    .buttonStyle(PixelButton())
                    .accessibilityIdentifier("tutorial-skip-lesson")
            }
        }
        .foregroundStyle(ArcadeSkin.ink)
        .padding(.horizontal, 7)
        .background { PixelCorner(step: 2).fill(ArcadeSkin.well) }
    }
}

/// Read-only coaching sits below the board; it never steals a swipe.
struct TutorialGestureHint: View {
    let lesson: FirstRunLesson
    let reduceMotion: Bool
    @State private var began = Date()

    private let mint = ArcadeSkin.color(0x80ebcf)

    var body: some View {
        Group {
            if reduceMotion {
                illustration(progress: 0.52)
            } else {
                TimelineView(.animation(minimumInterval: 1.0 / 30)) { context in
                    let seconds = context.date.timeIntervalSince(began)
                    let period = lesson == .lower ? 1.85 : 1.35
                    let progress = max(0, seconds.truncatingRemainder(dividingBy: period)) / period
                    illustration(progress: progress)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L10n.content("조작 안내. %@", lesson.hint))
        .accessibilityIdentifier("tutorial-gesture-hint")
        .allowsHitTesting(false)
    }

    private func illustration(progress: Double) -> some View {
        GeometryReader { proxy in
            let w = proxy.size.width, h = proxy.size.height
            let start = CGPoint(x: w * (lesson == .move ? 0.36 : 0.48), y: h * 0.35)
            let end = switch lesson {
            case .move: CGPoint(x: w * 0.61, y: start.y)
            case .lower: CGPoint(x: start.x, y: h * 0.56)
            case .drop: CGPoint(x: start.x, y: h * 0.70)
            default: start
            }
            let ratio = min(1, max(0, (progress - 0.10) / (lesson == .drop ? 0.23 : 0.56)))
            let eased = lesson == .drop ? ratio * ratio : ratio * ratio * (3 - 2 * ratio)
            let tip = CGPoint(x: start.x + (end.x - start.x) * eased, y: start.y + (end.y - start.y) * eased)
            ZStack {
                if lesson == .rotate {
                    Circle().strokeBorder(mint.opacity(0.75 * (1 - eased)), lineWidth: 2)
                        .frame(width: 17 + 32 * eased, height: 17 + 32 * eased)
                        .position(start)
                } else {
                    Path { p in
                        p.move(to: start)
                        p.addLine(to: end)
                    }
                    .stroke(mint.opacity(0.39), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [4, 5]))
                    Path { p in
                        p.move(to: start)
                        p.addLine(to: tip)
                    }
                    .stroke(mint, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    Image(systemName: lesson == .move ? "chevron.right" : "chevron.down")
                        .font(.system(size: 13, weight: .heavy))
                        .foregroundStyle(mint)
                        .position(x: end.x + (lesson == .move ? 10 : 0),
                                  y: end.y + (lesson == .move ? 0 : 8))
                }
                Circle().fill(mint).frame(width: 7, height: 7).position(tip)
                Image(systemName: "hand.point.up.fill")
                    .font(.system(size: 30, weight: .regular))
                    .foregroundStyle(.white, ArcadeSkin.well)
                    .shadow(color: .black.opacity(0.6), radius: 2, y: 2)
                    .scaleEffect(lesson == .rotate ? 1 - 0.08 * sin(eased * .pi) : 1)
                    .position(x: tip.x + 8, y: tip.y + 20)
            }
            .opacity(reduceMotion ? 1 : (progress > 0.85 ? max(0.12, (1 - progress) / 0.15) : 1))
        }
    }
}
