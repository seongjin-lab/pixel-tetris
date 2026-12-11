import SwiftUI

/// Local records and owned cosmetics. This screen never spends coins.
struct ProfileView: View {
    let wallet: PixelWallet
    let classicBest: Int
    let arcadeBest: Int
    let progress: Int
    let lines: Int
    let games: Int
    let onTheme: (WalletProduct?) -> Void
    let onEquip: (ShopProduct) -> Void
    let onClose: () -> Void

    private let teal = ArcadeSkin.color(0xa5e9d6)
    private var chapters: Int { wallet.secretUnlocked ? 4 : 3 }
    private var cleared: Int {
        (0..<chapters).reduce(0) { $0 + ChallengeProgress.completed(progress, theme: $1) }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Label(L10n.content("내 정보"), systemImage: "person.crop.circle")
                    .font(.system(.title2, design: .monospaced, weight: .heavy))
                    .foregroundStyle(teal)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button(action: onClose) {
                    Image(systemName: "xmark").font(.system(size: 16, weight: .bold))
                        .frame(width: 44, height: 44)
                        .background(PixelCorner(step: 2).fill(ArcadeSkin.key))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L10n.content("닫기"))
                .accessibilityIdentifier("profile-close")
            }
            .padding(.horizontal, 18).padding(.vertical, 8)
            .frame(maxWidth: 500)

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(spacing: 8) {
                        ShopCompanion(kind: wallet.equipped, mood: .idle, tint: teal)
                            .frame(width: 44, height: 44).accessibilityHidden(true)
                        Spacer()
                        CoinTileMark().frame(width: 30, height: 30)
                        Text(wallet.coins.formatted()).monospacedDigit().foregroundStyle(ArcadeSkin.amber)
                    }
                    .font(.system(.title3, design: .monospaced, weight: .heavy))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(L10n.home("보유 코인 %lld", Int64(wallet.coins)))
                    .padding(10)
                    .background(PixelCorner(step: 3).fill(teal.opacity(0.08)))
                    section(L10n.content("게임 통계")) {
                        stats
                    }
                    section(L10n.content("화면 테마")) {
                        option(L10n.game("기본 화면"), icon: "rectangle.on.rectangle", tint: teal,
                               selected: !wallet.brickEquipped && !wallet.secretEquipped, id: "standard") { onTheme(nil) }
                        if wallet.ownsBrick {
                            option(ShopProduct.brickTheme.title, icon: "square.grid.3x3.fill", tint: BrickLCDTheme.screen,
                                   selected: wallet.brickEquipped, id: "brickTheme") { onTheme(.brickTheme) }
                        }
                        if wallet.secretUnlocked {
                            option(ShopProduct.secretTheme.title, icon: "moon.stars", tint: ArcadeSkin.lilac,
                                   selected: wallet.secretEquipped, id: "secretTheme") { onTheme(.secretTheme) }
                        }
                    }
                    section(L10n.content("캐릭터")) {
                        ForEach([ShopProduct.robot, .cat, .slime].filter { item in
                            WalletProduct(rawValue: item.rawValue).map(wallet.owns) == true
                        }) { item in
                            option(item.title, icon: "face.smiling", tint: item.tint,
                                   selected: wallet.equipped == item.rawValue, id: item.rawValue) { onEquip(item) }
                        }
                    }
                    section(L10n.content("터치 궤적")) {
                        ForEach([ShopProduct.trailWhite, .trailMint, .trailEmber, .trailPrism].filter {
                            $0.trail.map(wallet.ownsTrail) == true
                        }) { item in
                            option(item.title, icon: "scribble", tint: item.tint,
                                   selected: wallet.trailSkin == item.trail, id: item.rawValue) { onEquip(item) }
                        }
                    }
                }
                .padding(.horizontal, 18).padding(.top, 8).padding(.bottom, 18)
                .frame(maxWidth: 500).frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
        }
        .foregroundStyle(ArcadeSkin.ink)
        .background {
            LinearGradient(colors: [ArcadeSkin.color(0x161e25), ArcadeSkin.backdrop],
                           startPoint: .top, endPoint: .bottom).ignoresSafeArea()
        }
    }

    private var stats: some View {
        VStack(alignment: .leading, spacing: 8) {
            stat(L10n.content("클래식 최고 기록"), classicBest.formatted(), tint: HomeMode.classic.accent)
            stat(L10n.content("아케이드 최고 기록"), arcadeBest.formatted(), tint: HomeMode.arcade.accent)
            stat(L10n.content("챌린지 클리어"), "\(cleared) / \(chapters * 10)", tint: HomeMode.challenge.accent)
            Divider().overlay(teal.opacity(0.2))
            stat(L10n.content("누적 삭제 줄"), lines.formatted(), tint: teal)
            stat(L10n.content("종료한 게임"), games.formatted(), tint: teal)
            Text(L10n.content("누적 줄과 종료 횟수는 이 업데이트부터 클래식·아케이드에서 기록해요."))
                .font(.caption).foregroundStyle(ArcadeSkin.ink.opacity(0.72))
        }
        .padding(12)
        .background(PixelCorner(step: 3).fill(ArcadeSkin.cabinet))
        .accessibilityIdentifier("profile-stats")
    }

    private func stat(_ title: String, _ value: String, tint: Color) -> some View {
        HStack {
            Text(title).font(.subheadline)
            Spacer()
            Text(value).font(.system(.subheadline, design: .monospaced, weight: .heavy))
                .monospacedDigit().foregroundStyle(tint)
        }
        .accessibilityElement(children: .combine)
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline.weight(.heavy)).accessibilityAddTraits(.isHeader)
            content()
        }
    }

    private func option(_ title: String, icon: String, tint: Color, selected: Bool,
                        id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon).foregroundStyle(tint).frame(width: 21)
                Text(title).font(.subheadline.weight(.semibold))
                Spacer()
                if selected { Image(systemName: "checkmark.circle.fill").foregroundStyle(tint) }
            }
            .padding(.horizontal, 12).frame(minHeight: 46)
            .background(PixelCorner(step: 2).fill(selected ? tint.opacity(0.12) : ArcadeSkin.cabinet))
            .overlay { PixelCorner(step: 2).strokeBorder(tint.opacity(selected ? 0.55 : 0.20), lineWidth: 1) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("profile-equip-" + id)
    }
}
