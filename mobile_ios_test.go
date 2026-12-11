package main

import (
	"encoding/json"
	"testing"
	"time"
)

func TestIOSScoreAndCoinReceiptWithoutRewardCopy(t *testing.T) {
	for _, mode := range []gameMode{classicMode, mixMode} {
		g := newGameInMode(mode)
		g.enableEconomy()
		g.score = 99 // Old drop score remains internal and must not enter the iOS HUD.
		now := time.Unix(10, 0)
		total := 0
		for _, rows := range []int{1, 4, 2} {
			for y := boardHeight - rows; y < boardHeight; y++ {
				for x := range g.board[y] {
					g.board[y][x] = 1
				}
			}
			g.economy.Coins[boardHeight-1][0] = true
			g.markFullRows()
			for g.clearCount > 0 {
				if !g.advanceClear(now) && g.clearFrame == 0 {
					t.Fatal("clear did not advance")
				}
			}
			total += rows
			frame := g.mobileFrame(nil, now)
			if frame.Score != total || frame.Lines != total || frame.CoinRunID == "" || len(g.coinPickups) == 0 {
				t.Fatalf("mode=%v rows=%d score=%d lines=%d coin tags=%v", mode, rows, frame.Score, frame.Lines, g.coinPickups)
			}
			bytes, _ := json.Marshal(frame)
			var data map[string]json.RawMessage
			if err := json.Unmarshal(bytes, &data); err != nil {
				t.Fatal(err)
			}
			for _, key := range []string{"combo", "comboPoints", "multi", "linePoints", "bright"} {
				if _, found := data[key]; found {
					t.Errorf("iOS still ships removed gameplay reward field: %s", key)
				}
			}
			g.coinPickups = nil
		}
		if g.economy.Earned != 3 {
			t.Fatalf("coins not granted for each tagged clear: %d", g.economy.Earned)
		}
	}
}
