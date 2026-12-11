import Foundation

enum WalletProduct: String {
    case swap, bomb, robot, cat, slime, secretTheme, brickTheme
    case trailWhite, trailMint, trailEmber, trailPrism

    var trail: TrailSkin? { TrailSkin(rawValue: rawValue) }
}

enum TrailSkin: String, CaseIterable, Codable {
    case white = "trailWhite", mint = "trailMint", ember = "trailEmber", prism = "trailPrism"

    var price: Int {
        switch self {
        case .white: 0
        case .mint: 12
        case .ember: 20
        case .prism: 30
        }
    }
}

/// Saved as a single versioned value. Each classic/arcade save has its own
/// cumulative receipt so reloading a run cannot pay for the same coin twice.
struct PixelWallet: Codable, Equatable {
    private struct Receipt: Codable, Equatable {
        var run: String
        var total: Int
    }

    private(set) var coins = 0
    private(set) var swaps = 0
    private(set) var bombs = 0
    private(set) var catUnlocked = false
    private(set) var slimeUnlocked = false
    private(set) var secretUnlocked = false
    private(set) var equipped = "robot"
    private(set) var secretEquipped = false
    private var classicReceipt: Receipt?
    private var arcadeReceipt: Receipt?
    private var challengeClaims: UInt64 = 0
    // Optional so existing wallets decode without resetting balances or unlocks.
    private var unlockedTrails: Set<TrailSkin>?
    private var selectedTrail: TrailSkin?
    private var personalBetaCoinsClaimed: Bool?

    private var purchasedBrick: Bool?
    private var selectedBrick: Bool?
    var ownsBrick: Bool { purchasedBrick == true }
    var brickEquipped: Bool { ownsBrick && selectedBrick == true }

    mutating func keepLegacyBrick() {
        guard !ownsBrick else { return }
        purchasedBrick = true
        selectTheme(.brickTheme)
    }

    @discardableResult
    mutating func setBrickEquipped(_ enabled: Bool) -> Bool {
        guard !enabled || ownsBrick else { return false }
        selectedBrick = enabled
        if enabled { secretEquipped = false }
        return true
    }

    mutating func selectTheme(_ theme: WalletProduct?) {
        switch theme {
        case .brickTheme: _ = setBrickEquipped(true)
        case .secretTheme where secretUnlocked:
            selectedBrick = false
            secretEquipped = true
        case nil:
            selectedBrick = false
            secretEquipped = false
        default: break
        }
    }

    func owns(_ product: WalletProduct) -> Bool {
        if let skin = product.trail { return ownsTrail(skin) }
        switch product {
        case .robot: return true
        case .cat: return catUnlocked
        case .slime: return slimeUnlocked
        case .secretTheme: return secretUnlocked
        case .brickTheme: return ownsBrick
        default: return false
        }
    }

    var trailSkin: TrailSkin {
        guard let selectedTrail, ownsTrail(selectedTrail) else { return .white }
        return selectedTrail
    }

    func ownsTrail(_ skin: TrailSkin) -> Bool {
        skin == .white || unlockedTrails?.contains(skin) == true
    }

    @discardableResult
    mutating func collect(run: String, total: Int, mixed: Bool) -> Int {
        guard !run.isEmpty, total >= 0 else { return 0 }
        let receipt = mixed ? arcadeReceipt : classicReceipt
        let previous = receipt?.run == run ? receipt?.total ?? 0 : 0
        guard previous <= total else { return 0 }
        let current = Receipt(run: run, total: total)
        if mixed { arcadeReceipt = current } else { classicReceipt = current }
        let added = total - previous
        coins += added
        return added
    }

    /// Used only for the owner-only internal test build. Save the receipt with the balance.
    @discardableResult
    mutating func grantPersonalBetaCoins() -> Bool {
        guard personalBetaCoinsClaimed != true else { return false }
        let (balance, overflow) = coins.addingReportingOverflow(300)
        guard !overflow else { return false }
        coins = balance
        personalBetaCoinsClaimed = true
        return true
    }

    static func challengeReward(stage: Int) -> Int {
        guard (0..<40).contains(stage) else { return 0 }
        return [5, 9, 13, 18][stage / 10] + (stage % 10) / 3
    }

    @discardableResult
    mutating func grantChallenge(stage: Int) -> Int {
        let reward = Self.challengeReward(stage: stage)
        guard reward > 0 else { return 0 }
        let bit: UInt64 = 1 << stage
        guard challengeClaims & bit == 0 else { return 0 }
        challengeClaims |= bit
        coins += reward
        return reward
    }

    /// Reconciles clears from versions before the wallet, and repairs any
    /// interruption between updating chapter progress and writing the wallet.
    @discardableResult
    mutating func grantExistingChallenges(progress: Int) -> Int {
        let oldBalance = coins
        for theme in 0..<4 where theme < 3 || secretUnlocked {
            let cleared = min(10, (progress >> (theme * 4)) & 0xF)
            for level in 0..<cleared {
                grantChallenge(stage: theme * 10 + level)
            }
        }
        return coins - oldBalance
    }

    mutating func buy(_ product: WalletProduct, cost: Int) -> Bool {
        guard cost >= 0 else { return false }
        if let skin = product.trail {
            if !ownsTrail(skin) {
                guard coins >= skin.price else { return false }
                coins -= skin.price
                var unlocked = unlockedTrails ?? []
                unlocked.insert(skin)
                unlockedTrails = unlocked
            }
            selectedTrail = skin
            return true
        }
        switch product {
        case .robot:
            equipped = product.rawValue
            return true
        case .cat where catUnlocked, .slime where slimeUnlocked:
            equipped = product.rawValue
            return true
        case .secretTheme where secretUnlocked:
            if secretEquipped { selectTheme(nil) }
            else { selectTheme(.secretTheme) }
            return true
        case .brickTheme where ownsBrick:
            if brickEquipped { selectTheme(nil) }
            else { selectTheme(.brickTheme) }
            return true
        default:
            break
        }
        guard coins >= cost else { return false }
        coins -= cost
        switch product {
        case .swap: swaps += 1
        case .bomb: bombs += 1
        case .cat: catUnlocked = true; equipped = product.rawValue
        case .slime: slimeUnlocked = true; equipped = product.rawValue
        case .secretTheme: secretUnlocked = true; selectTheme(.secretTheme)
        case .brickTheme: purchasedBrick = true; selectTheme(.brickTheme)
        case .robot, .trailWhite, .trailMint, .trailEmber, .trailPrism: break
        }
        return true
    }

    mutating func use(_ product: WalletProduct) -> Bool {
        switch product {
        case .swap where swaps > 0: swaps -= 1
        case .bomb where bombs > 0: bombs -= 1
        default: return false
        }
        return true
    }
}
