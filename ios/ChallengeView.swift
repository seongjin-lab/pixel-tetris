import SwiftUI

struct ChallengeTheme: Identifiable {
    let id: Int
    let name: String
    let artwork: String
    let tint: Color

    static let all = [
        ChallengeTheme(id: 0, name: L10n.content("항구"), artwork: "ChallengeHarbor", tint: ArcadeSkin.color(0x8ce3e6)),
        ChallengeTheme(id: 1, name: L10n.content("사막"), artwork: "ChallengeDesert", tint: ArcadeSkin.color(0xffc080)),
        ChallengeTheme(id: 2, name: L10n.content("설원"), artwork: "ChallengeSnow", tint: ArcadeSkin.color(0xb5d7ff))
    ]
    static let count = 10

    static func theme(for stage: Int) -> ChallengeTheme? {
        guard (0..<(all.count * count)).contains(stage) else { return nil }
        return all[stage / count]
    }
}

enum ChallengeProgress {
    static func completed(_ encoded: Int, theme: Int) -> Int {
        guard ChallengeTheme.all.indices.contains(theme) else { return 0 }
        return min(ChallengeTheme.count, (encoded >> (theme * 4)) & 0xF)
    }

    static func themeEarned(_ id: Int, in encoded: Int) -> Bool {
        ChallengeTheme.all.indices.contains(id) && completed(encoded, theme: id) == ChallengeTheme.count
    }

    static func unlocked(_ stage: Int, in encoded: Int) -> Bool {
        guard let theme = ChallengeTheme.theme(for: stage) else { return false }
        return stage % ChallengeTheme.count <= completed(encoded, theme: theme.id)
    }

    static func markingCleared(_ stage: Int, in encoded: Int) -> Int {
        guard let theme = ChallengeTheme.theme(for: stage), unlocked(stage, in: encoded) else {
            return encoded
        }
        let depth = max(completed(encoded, theme: theme.id), stage % ChallengeTheme.count + 1)
        let shift = theme.id * 4
        return (encoded & ~(0xF << shift)) | (depth << shift)
    }
}

struct ChallengeFrame: Decodable {
    let stage: Int
    let remaining: Int
    let target: Int
    let cleared: Int
    let status: String

    var won: Bool { status == "won" }
    var finished: Bool { won || status == "lost" }
    var number: Int { stage % ChallengeTheme.count + 1 }
    var theme: ChallengeTheme? { ChallengeTheme.theme(for: stage) }
    var nextStage: Int? { number < ChallengeTheme.count ? stage + 1 : nil }
}

struct ChallengeSelectView: View {
    @Binding var themeID: Int?
    let progress: Int
    let onExit: () -> Void
    let onPlay: (Int) -> Void

    private let danger = HomeMode.challenge.accent

    private var visibleThemes: [ChallengeTheme] {
        ChallengeTheme.all
    }

    private var theme: ChallengeTheme? {
        visibleThemes.first { $0.id == themeID }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 12) {
                    Button {
                        if theme == nil { onExit() } else { themeID = nil }
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 16, weight: .heavy))
                            .foregroundStyle(danger)
                    }
                    .buttonStyle(PixelIconKeycap(tint: danger))
                    .accessibilityLabel(theme == nil ? L10n.content("메인 화면") : L10n.content("테마 선택"))
                    .accessibilityIdentifier("challenge-back")
                    Text(theme?.name ?? L10n.content("챌린지"))
                        .font(.system(.largeTitle, weight: .heavy))
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 0)
                }

                if let theme {
                    themeBanner(theme, height: 154)
                    let cleared = ChallengeProgress.completed(progress, theme: theme.id)
                    Text(L10n.content("10단계 완료 보상: %@ 테마", theme.name))
                        .font(.footnote.weight(.semibold)).foregroundStyle(theme.tint)
                    Text(L10n.content("스테이지"))
                        .font(.headline.weight(.heavy))
                        .accessibilityAddTraits(.isHeader)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(minimum: 38), spacing: 8), count: 5), spacing: 8) {
                        ForEach(0..<ChallengeTheme.count, id: \.self) { number in
                            stageButton(number, cleared: cleared, theme: theme)
                        }
                    }
                    Text(L10n.content("하나씩 클리어하면 다음 스테이지가 열려요."))
                        .font(.footnote)
                        .foregroundStyle(ArcadeSkin.ink.opacity(0.68))
                } else {
                    Text(L10n.content("테마마다 10개 스테이지. 블록이 쌓인 판에서 시작해요."))
                        .font(.subheadline)
                        .foregroundStyle(ArcadeSkin.ink.opacity(0.77))
                        .fixedSize(horizontal: false, vertical: true)
                    ForEach(visibleThemes) { theme in
                        Button { themeID = theme.id } label: { themeBanner(theme, height: 132) }
                            .buttonStyle(PixelButton())
                            .accessibilityLabel(L10n.content("%@, 10개 중 %lld개 클리어", theme.name, Int64(ChallengeProgress.completed(progress, theme: theme.id))))
                            .accessibilityIdentifier("challenge-theme-\(theme.id)")
                    }
                }
            }
            .frame(maxWidth: 456)
            .padding(.horizontal, 18)
            .padding(.top, 8)
            .padding(.bottom, 22)
            .frame(maxWidth: .infinity)
        }
        .foregroundStyle(ArcadeSkin.ink)
        .scrollIndicators(.visible)
        .modifier(PixelBackSwipe { if theme == nil { onExit() } else { themeID = nil } })
        .background(LinearGradient(colors: [ArcadeSkin.color(0x2b141d), ArcadeSkin.backdrop], startPoint: .top, endPoint: .bottom).ignoresSafeArea())
        .accessibilityIdentifier(theme == nil ? "challenge-theme-screen" : "challenge-stage-screen")
    }

    private func themeBanner(_ theme: ChallengeTheme, height: CGFloat) -> some View {
        let shape = PixelCorner(step: 4)
        return GeometryReader { geo in
            ZStack(alignment: .bottomLeading) {
                ArcadeSkin.cabinet
                Image(theme.artwork)
                    .resizable()
                    .interpolation(.none)
                    .scaledToFill()
                    .frame(width: geo.size.width, height: geo.size.height)
                    .clipped()
                LinearGradient(colors: [.clear, .black.opacity(0.78)], startPoint: .center, endPoint: .bottom)
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(theme.name)
                            .font(.title2.weight(.heavy))
                        Text(L10n.content("%lld / %lld 클리어", Int64(ChallengeProgress.completed(progress, theme: theme.id)), Int64(ChallengeTheme.count)))
                            .font(.system(.caption, design: .monospaced).weight(.bold))
                            .foregroundStyle(theme.tint)
                    }
                    Spacer()
                    if themeID == nil {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 14, weight: .heavy))
                            .foregroundStyle(theme.tint)
                    }
                }
                .padding(14)
                .accessibilityHidden(true)
            }
        }
        .frame(height: height)
        .clipShape(shape)
        .overlay { shape.strokeBorder(danger.opacity(0.48), lineWidth: 1).allowsHitTesting(false) }
        .contentShape(shape)
    }

    private func stageButton(_ number: Int, cleared: Int, theme: ChallengeTheme) -> some View {
        let stage = theme.id * ChallengeTheme.count + number
        let available = number <= cleared
        let done = number < cleared
        let shape = PixelCorner(step: 2)
        return Button { onPlay(stage) } label: {
            VStack(spacing: 4) {
                Text("\(number + 1)")
                    .font(.system(.title3, design: .monospaced).weight(.heavy))
                    .monospacedDigit()
                Image(systemName: done ? "checkmark" : available ? "play.fill" : "lock.fill")
                    .font(.system(size: 9, weight: .heavy))
            }
            .frame(maxWidth: .infinity, minHeight: 60)
            .foregroundStyle(available ? danger : ArcadeSkin.ink.opacity(0.4))
            .background { shape.fill(available ? danger.opacity(done ? 0.12 : 0.21) : ArcadeSkin.well) }
            .overlay { shape.strokeBorder(available ? danger.opacity(0.55) : ArcadeSkin.seam.opacity(0.32), lineWidth: 1).allowsHitTesting(false) }
        }
        .buttonStyle(PixelButton())
        .disabled(!available)
        .accessibilityLabel(L10n.content("%lld단계", Int64(number + 1)))
        .accessibilityValue(done ? L10n.content("클리어") : available ? L10n.content("플레이 가능") : L10n.content("잠김"))
        .accessibilityIdentifier("challenge-stage-\(stage)")
    }
}
