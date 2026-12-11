import SwiftUI

enum ShopProduct: String, CaseIterable, Identifiable {
    case swap, bomb, robot, cat, slime, secretTheme, brickTheme
    case trailWhite, trailMint, trailEmber, trailPrism

    var trail: TrailSkin? { TrailSkin(rawValue: rawValue) }

    var id: String { rawValue }

    var title: String {
        switch self {
        case .swap: L10n.content("다음 블록 교체")
        case .bomb: L10n.content("폭탄")
        case .robot: L10n.content("로봇")
        case .cat: L10n.content("고양이")
        case .slime: L10n.content("슬라임")
        case .secretTheme: L10n.content("히든 테마")
        case .brickTheme: L10n.content("브릭게임")
        case .trailWhite: L10n.content("기본 흰 선")
        case .trailMint: L10n.content("민트 리본")
        case .trailEmber: L10n.content("불씨")
        case .trailPrism: L10n.content("프리즘")
        }
    }

    var price: Int {
        switch self {
        case .swap: 4
        case .bomb: 8
        case .robot: 0
        case .cat: 24
        case .slime: 38
        case .secretTheme: 55
        case .brickTheme: 45
        case .trailWhite, .trailMint, .trailEmber, .trailPrism: trail?.price ?? 0
        }
    }

    fileprivate var subtitle: String {
        switch self {
        case .swap: L10n.content("다음 차례의 블록을 한 번 바꿔요.")
        case .bomb: L10n.content("게임 중 폭탄을 한 번 사용해요.")
        case .robot: L10n.content("기본 픽셀 캐릭터")
        case .cat: L10n.content("고양이 캐릭터로 바꿔요.")
        case .slime: L10n.content("슬라임 캐릭터로 바꿔요.")
        case .secretTheme: L10n.content("새 배경과 숨겨진 챌린지 10개가 열려요.")
        case .brickTheme: L10n.content("클래식·아케이드용 흑백 LCD 테마")
        case .trailWhite: L10n.content("흰 선과 작은 불티")
        case .trailMint: L10n.content("두 가닥의 차가운 빛이 나란히 흘러요.")
        case .trailEmber: L10n.content("주황빛 선 뒤로 작은 픽셀 불씨가 튀어요.")
        case .trailPrism: L10n.content("분홍색에서 보라·파랑으로 번지는 선")
        }
    }

    var tint: Color {
        switch self {
        case .swap: ArcadeSkin.color(0x88E8D6)
        case .bomb: ArcadeSkin.color(0xFF9C83)
        case .robot: ArcadeSkin.color(0xD6C9EA)
        case .cat: ArcadeSkin.color(0xFFD49B)
        case .slime: ArcadeSkin.color(0xA8EA8F)
        case .secretTheme: ArcadeSkin.color(0xDBA7FA)
        case .brickTheme: BrickLCDTheme.screen
        case .trailWhite: ArcadeSkin.ink
        case .trailMint: ArcadeSkin.color(0x8cefd9)
        case .trailEmber: ArcadeSkin.color(0xffb078)
        case .trailPrism: ArcadeSkin.color(0xc8a5fa)
        }
    }

    fileprivate var sprite: [String] {
        switch self {
        case .swap:
            ["..........","......#...","..#####H..","..*....#..","..........",
             "..........","..#....*..","..H#####..","...#......",".........."]
        case .bomb:
            [".......*..","....##..*.","...#..#H..","..######..","..#HH###..",
             ".##H####H.","..######..","...####...","..........",".........."]
        case .robot:
            ["..........","....HH....",".....*....","..######..","..H####H..",
             "..#*##*#..",".########.","..##HH##..","....##....",".........."]
        case .cat:
            ["..........","..H....H..","..#H..H#..","..######..","..H####H..",
             "..#*##*#..",".###HH###.","..######..","...#..#...",".........."]
        case .slime:
            ["..........","..........","....HH....","...H###...","..H#####..",
             ".##*##*##.",".###HH###.","..######..","...####...",".........."]
        case .secretTheme:
            ["..........",".....H....","....H#H...","...H###H..","..H#####H.",
             ".H###*###H","..H#####H.","...H###H..","....H#H...",".....H...."]
        case .brickTheme: ["..........",".########.",".#HHHHHH#.",".#H**HHH#.",".#HH***H#.",".#HHHHHH#.",".########.",".#...#..#.",".###...##.",".........."]
        case .trailWhite, .trailMint, .trailEmber, .trailPrism: []
        }
    }
}

struct PixelShopView: View {
    let wallet: PixelWallet
    let onSelect: (ShopProduct) -> Void
    let onClose: () -> Void

    private let gold = ArcadeSkin.amber
    private let secondary = ArcadeSkin.color(0xC8BBD4)
    private let wash = ArcadeSkin.color(0x1B1427)

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
                .background(ArcadeSkin.color(0x1C1429))
            Rectangle().fill(ArcadeSkin.seam.opacity(0.55)).frame(height: 1)
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    walletCard
                    products(L10n.content("소모품"), number: "01", detail: L10n.content("아케이드에서만 쓸 수 있어요."), items: [.swap, .bomb])
                    products(L10n.content("캐릭터"), number: "02", detail: L10n.content("한 번 해금하면 언제든 장착할 수 있어요."), items: [.robot, .cat, .slime])
                    products(L10n.content("특별 보상"), number: "03", detail: L10n.content("코인으로 테마 해금"), items: [.brickTheme, .secretTheme])
                    products(L10n.content("터치 궤적"), number: "04", detail: L10n.content("터치 조작에서만 보여요. 해금한 스킨은 무료로 다시 장착할 수 있어요."),
                             items: [.trailWhite, .trailMint, .trailEmber, .trailPrism])
                }
                .padding(.horizontal, 18)
                .padding(.top, 16)
                .padding(.bottom, 25)
                .frame(maxWidth: 465)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
        }
        .background {
            LinearGradient(colors: [wash, ArcadeSkin.backdrop], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
        }
        .foregroundStyle(ArcadeSkin.ink)
    }

    private var header: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(L10n.content("코인 상점"))
                    .font(.system(.title2, design: .monospaced, weight: .heavy))
                    .accessibilityAddTraits(.isHeader)
            }
            Spacer(minLength: 4)
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 17, weight: .bold))
                    .frame(width: 44, height: 44)
                    .background(PixelCorner(step: 2).fill(ArcadeSkin.cabinet))
                    .overlay(PixelCorner(step: 2).strokeBorder(ArcadeSkin.seam.opacity(0.65), lineWidth: 1))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L10n.content("상점 닫기"))
            .accessibilityIdentifier("shop-close")
        }
        .frame(maxWidth: 429)
        .frame(maxWidth: .infinity)
    }

    private var walletCard: some View {
        HStack(spacing: 12) {
            ZStack {
                PixelCorner(step: 2).fill(gold.opacity(0.10))
                PixelCorner(step: 2).strokeBorder(gold.opacity(0.36), lineWidth: 1)
                ShopCoinStamp(tint: gold).frame(width: 29, height: 29)
            }
            .frame(width: 48, height: 48)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(L10n.content("보유 코인")).font(.system(.footnote, design: .monospaced, weight: .semibold))
                    .foregroundStyle(secondary)
                Text(wallet.coins.formatted())
                    .font(.system(.title, design: .monospaced, weight: .black))
                    .foregroundStyle(gold)
                    .lineLimit(1).minimumScaleFactor(0.65).monospacedDigit()
            }
            Spacer(minLength: 0)
        }
        .padding(13)
        .background(PixelCorner(step: 3).fill(gold.opacity(0.055)))
        .overlay(PixelCorner(step: 3).strokeBorder(gold.opacity(0.32), lineWidth: 1))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("shop-balance")
    }

    private func products(_ title: String, number: String, detail: String, items: [ShopProduct]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 9) {
                Text(number)
                    .font(.system(size: 10, weight: .heavy, design: .monospaced))
                    .foregroundStyle(ArcadeSkin.lilac)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.system(.headline, design: .monospaced, weight: .heavy))
                    .accessibilityAddTraits(.isHeader)
                Rectangle().fill(ArcadeSkin.seam.opacity(0.5)).frame(height: 1)
                    .accessibilityHidden(true)
            }
            Text(detail)
                .font(.footnote)
                .foregroundStyle(secondary)
                .padding(.bottom, 1)
            ForEach(items) { product in productRow(product) }
        }
    }

    private func productRow(_ item: ShopProduct) -> some View {
        let state = state(for: item)
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 9) {
                productDetail(item)
                Spacer(minLength: 0)
                action(item, state)
            }
            VStack(alignment: .leading, spacing: 8) {
                productDetail(item)
                HStack { Spacer(); action(item, state) }
            }
        }
        .padding(10)
        .background(PixelCorner(step: 3).fill(state == .equipped ? item.tint.opacity(0.10) : ArcadeSkin.cabinet))
        .overlay { PixelCorner(step: 3).strokeBorder(item.tint.opacity(state == .equipped ? 0.62 : 0.27), lineWidth: 1)
            .allowsHitTesting(false) }
    }

    private func productDetail(_ item: ShopProduct) -> some View {
        HStack(spacing: 9) {
            Group {
                switch item {
                case .trailWhite, .trailMint, .trailEmber, .trailPrism:
                    TrailSwatch(skin: item.trail ?? .white)
                case .robot, .cat, .slime:
                    ShopCompanion(kind: item.rawValue, mood: .idle, tint: item.tint)
                case .secretTheme:
                    Image("SecretStation")
                        .resizable()
                        .interpolation(.none)
                        .scaledToFill()
                        .frame(width: 31, height: 31)
                        .clipped()
                default:
                    ShopStamp(rows: item.sprite, tint: item.tint)
                }
            }
                .padding(6)
                .frame(width: 43, height: 43)
                .background(PixelCorner(step: 2).fill(item.tint.opacity(0.08)))
                .overlay(PixelCorner(step: 2).strokeBorder(item.tint.opacity(0.24), lineWidth: 1))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(item.title).font(.system(.subheadline, design: .default, weight: .heavy))
                    .fixedSize(horizontal: false, vertical: true)
                Text(item.subtitle).font(.caption2).foregroundStyle(secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if let count = inventory(for: item) {
                    Text(L10n.content("보유 %lld개", Int64(count)))
                        .font(.system(.caption2, design: .monospaced, weight: .semibold))
                        .foregroundStyle(item.tint)
                }
            }
            .accessibilityElement(children: .combine)
        }
    }

    private enum ActionState: Equatable {
        case buy, insufficient, equip, equipped, themeOn, themeOff
    }

    private func state(for item: ShopProduct) -> ActionState {
        switch item {
        case .swap, .bomb:
            return wallet.coins >= item.price ? .buy : .insufficient
        case .robot:
            return wallet.equipped == item.rawValue ? .equipped : .equip
        case .cat, .slime:
            if wallet.equipped == item.rawValue { return .equipped }
            let owned = item == .cat ? wallet.catUnlocked : wallet.slimeUnlocked
            if owned { return .equip }
            return wallet.coins >= item.price ? .buy : .insufficient
        case .trailWhite, .trailMint, .trailEmber, .trailPrism:
            guard let skin = item.trail else { return .insufficient }
            if wallet.trailSkin == skin { return .equipped }
            if wallet.ownsTrail(skin) { return .equip }
            return wallet.coins >= item.price ? .buy : .insufficient
        case .brickTheme:
            if wallet.ownsBrick { return wallet.brickEquipped ? .themeOff : .themeOn }
            return wallet.coins >= item.price ? .buy : .insufficient
        case .secretTheme:
            if wallet.secretUnlocked { return wallet.secretEquipped ? .themeOff : .themeOn }
            return wallet.coins >= item.price ? .buy : .insufficient
        }
    }

    private func inventory(for item: ShopProduct) -> Int? {
        switch item {
        case .swap: wallet.swaps
        case .bomb: wallet.bombs
        default: nil
        }
    }

    private func action(_ item: ShopProduct, _ state: ActionState) -> some View {
        let visual: (title: String, icon: String)
        switch state {
        case .buy: visual = (item.price.formatted(), "circle.hexagongrid.fill")
        case .insufficient: visual = (item.price.formatted(), "lock.fill")
        case .equip: visual = (L10n.content("장착"), "plus")
        case .equipped: visual = (L10n.content("장착 중"), "checkmark")
        case .themeOn: visual = (L10n.content("적용"), "sparkle")
        case .themeOff: visual = (L10n.content("기본 테마로"), "arrow.uturn.backward")
        }
        let unavailable = state == .insufficient || state == .equipped
        return Button { onSelect(item) } label: {
            VStack(spacing: 2) {
                HStack(spacing: 4) {
                    Image(systemName: visual.icon).font(.system(size: 9, weight: .heavy))
                    Text(visual.title).font(.system(.caption, design: .monospaced, weight: .heavy)).monospacedDigit()
                }
                if state == .insufficient {
                    Text(L10n.content("코인 부족")).font(.system(size: 8, weight: .semibold))
                }
            }
            .padding(.horizontal, 8)
            .frame(minWidth: 63, minHeight: 44)
            .foregroundStyle(unavailable || state == .themeOff ? (state == .insufficient ? secondary : item.tint) : ArcadeSkin.backdrop)
            .background(PixelCorner(step: 2).fill(unavailable || state == .themeOff ? item.tint.opacity(0.08) : item.tint))
            .overlay(PixelCorner(step: 2).strokeBorder(item.tint.opacity(unavailable ? 0.22 : 0.52), lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(unavailable)
        .accessibilityLabel(accessibilityAction(item, state: state))
        .accessibilityIdentifier("shop-product-\(item.rawValue)")
    }

    private func accessibilityAction(_ item: ShopProduct, state: ActionState) -> String {
        switch state {
        case .buy: L10n.content("%@ 구매, %lld코인", item.title, Int64(item.price))
        case .insufficient: L10n.content("%@, %lld코인 필요. 코인 부족", item.title, Int64(item.price))
        case .equip: L10n.content("%@ 장착", item.title)
        case .equipped: L10n.content("%@ 장착 중", item.title)
        case .themeOn: L10n.content("%@ 적용", item.title)
        case .themeOff: L10n.content("기본 테마로 변경")
        }
    }
}

private struct ShopStamp: View {
    let rows: [String]
    let tint: Color

    var body: some View {
        Canvas { context, size in
            let pixel = min(size.width, size.height) / 10
            let ox = (size.width - 10 * pixel) / 2
            let oy = (size.height - 10 * pixel) / 2
            for (y, row) in rows.enumerated() {
                for (x, cell) in row.enumerated() where cell != "." {
                    let rect = CGRect(x: ox + Double(x) * pixel, y: oy + Double(y) * pixel, width: pixel, height: pixel)
                    let ink = cell == "*" ? ArcadeSkin.well : cell == "H" ? tint.opacity(0.52) : tint
                    context.fill(Path(rect), with: .color(ink))
                }
            }
        }
        .allowsHitTesting(false)
    }
}

private struct ShopCoinStamp: View {
    let tint: Color
    var body: some View {
        ShopStamp(rows: ["..........","...####...","..HHHH##..",".#H####H#.",".#H#**#H#.",
                         ".#H#**#H#.",".#H####H#.","..##HH##..","...####...",".........."], tint: tint)
    }
}
