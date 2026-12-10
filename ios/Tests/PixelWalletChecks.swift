import Foundation

@main
enum PixelWalletChecks {
    static func main() throws {
        var wallet = PixelWallet()
        precondition(wallet.coins == 0 && wallet.equipped == "robot")
        precondition(!wallet.buy(.swap, cost: 4), "Cannot buy on an empty balance")
        precondition(wallet.collect(run: "classic-a", total: 3, mixed: false) == 3)
        precondition(wallet.collect(run: "classic-a", total: 3, mixed: false) == 0)
        precondition(wallet.collect(run: "classic-a", total: 1, mixed: false) == 0)
        precondition(wallet.collect(run: "arcade-a", total: 2, mixed: true) == 2)
        let saved = try JSONEncoder().encode(wallet)
        wallet = try JSONDecoder().decode(PixelWallet.self, from: saved)
        precondition(wallet.collect(run: "classic-a", total: 4, mixed: false) == 1)
        precondition(wallet.collect(run: "classic-b", total: 0, mixed: false) == 0)
        precondition(wallet.collect(run: "classic-b", total: 2, mixed: false) == 2)
        precondition(wallet.buy(.swap, cost: 4) && wallet.swaps == 1)
        precondition(wallet.use(.swap) && wallet.swaps == 0 && !wallet.use(.swap))
        precondition(wallet.grantChallenge(stage: 0) > 0 && wallet.grantChallenge(stage: 0) == 0)
        precondition(PixelWallet.challengeReward(stage: 30) > PixelWallet.challengeReward(stage: 20))
        precondition(wallet.grantChallenge(stage: 40) == 0)
        precondition(wallet.grantExistingChallenges(progress: 0x0351) > 0)
        let firstBalance = wallet.coins
        precondition(wallet.grantExistingChallenges(progress: 0x0351) == 0)
        precondition(firstBalance == wallet.coins)
        precondition(wallet.buy(.cat, cost: 24) && wallet.catUnlocked && wallet.equipped == "cat")
        let catBalance = wallet.coins
        precondition(wallet.buy(.robot, cost: 0) && wallet.equipped == "robot")
        precondition(wallet.buy(.cat, cost: 24) && wallet.coins == catBalance)
        precondition(wallet.buy(.secretTheme, cost: 55) && wallet.secretUnlocked && wallet.secretEquipped)
        let unlockedBalance = wallet.coins
        precondition(wallet.buy(.secretTheme, cost: 55) && !wallet.secretEquipped && wallet.coins == unlockedBalance)
        precondition(wallet.buy(.bomb, cost: 8) && wallet.bombs == 1 && wallet.use(.bomb))
        precondition(wallet.collect(run: "arcade-b", total: -1, mixed: true) == 0)
        print("Wallet checks passed: resume, idempotence, challenge migration, purchases and equips")
    }
}
