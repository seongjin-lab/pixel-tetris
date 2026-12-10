# Pixel Tetris shop

Ship an offline, gameplay-only economy. No real-money currency, networking, or changes to desktop play. The existing iOS player records remain valid.

1. Use an iOS-enabled per-run coin ledger. Earn a coin only when the marked square's row resolves. Cap production per run, preserve markings and credited totals through save/continue. A cleared challenge stage awards coins once; higher themes and later stages pay more.
2. Add two consumables, priced 4 and 8 coins. Charge inventory only on accepted engine actions. The swap changes only the upcoming piece. The bomb travels into the stack, then plays the existing pixel explosion; no gameplay input during the short flight. Keep consumables out of challenge so authored puzzles stay fair.
3. Add an offline shop with character previews, unlocked/equipped states, and a hidden station theme. The theme unlocks a fourth set of ten challenge stages and can also be selected as the regular-game background.
4. Verify wallet reconciliation, challenge rewards and legacy progress, inventory and unlocks, the Go action rules and save round trips, and UI in all three modes. Build and check installation on the paired iPhone; do not publish or alter remote history.

## Regression checks

- `go test ./... -count=1` and `go vet ./...`: engine, coin conservation and save/resume, inventory commands, and verified solution runs for all 40 challenge stages.
- `swiftc ios/PixelWallet.swift ios/Tests/PixelWalletChecks.swift -o /tmp/pixel-wallet-check && /tmp/pixel-wallet-check`: model-level transactions and idempotence.
- Add `ios/Tests/ShopUITests.swift` to an Xcode UI-test target that launches the app, and run on a fresh iPhone simulator. The test uses launch defaults to exercise migration with previously completed stages without adding debug-only gameplay commands to the shipped app.
