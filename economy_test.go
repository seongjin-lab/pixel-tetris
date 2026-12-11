package main

import (
	"testing"
	"time"
)

func TestCoinFollowsRotatingCellAndAwardsOnlyOnResolvedRow(t *testing.T) {
	now := time.Unix(1, 0)
	g := newGame()
	g.enableEconomy()
	g.economy.Generated, g.economy.Active = 1, 1
	id := g.economy.ID
	g.current = rotationFixture(6, 0, point{3, 10})
	if !g.rotate() {
		t.Fatal("T rotation")
	}
	g.current = g.landing()
	c := g.current.cells[g.economy.Active-1]
	x, y := g.current.origin.x+c.x, g.current.origin.y+c.y
	g.lock(now)
	if !g.economy.Coins[y][x] || g.economy.Earned != 0 {
		t.Fatal("rotated coin should settle without granting currency")
	}
	g.spawnAt = time.Time{}
	for x := range g.board[y] {
		if g.board[y][x] == 0 {
			g.board[y][x] = 4
		}
	}
	g.markFullRows()
	if g.advanceClear(now) || g.economy.Earned != 0 {
		t.Fatal("credited before row resolution")
	}
	copy := g.snapshot(now, now).restore(now)
	if copy == nil || copy.economy == nil || copy.economy.ID != id {
		t.Fatal("cannot resume pending coin clear")
	}
	if g.economy == copy.economy {
		t.Fatal("shared mutable economy")
	}
	for copy.clearCount != 0 {
		copy.advanceClear(now)
	}
	if copy.economy.Earned != 1 || copy.economy.Coins[y][x] {
		t.Fatal("line did not pay exactly once after resume")
	}
	if len(copy.coinPickups) != 1 || copy.coinPickups[0] != y*boardWidth+x {
		t.Fatalf("pickup should retain the coin's pre-clear position: %v", copy.coinPickups)
	}
}

func TestEconomyBombDestroysCoinWithoutCreditAndChains(t *testing.T) {
	now := time.Unix(1, 0)
	g := newGameInMode(mixMode)
	g.economy = &runEconomy{RNG: 1, Generated: 1, Countdown: 5}
	g.board[15][5], g.board[17][7], g.board[19][9] = 3, bombID, 6
	g.economy.Coins[15][5] = true
	center, ok := g.useItemBomb(now)
	if !ok || center != [2]int{5, 15} || g.economy.Earned != 0 || g.economy.Coins[15][5] || g.board[19][9] != 0 || len(g.impact.Bombs) != 2 {
		t.Fatalf("wrong player blast at %v, impact=%+v", center, g.impact)
	}
	if _, ok := g.useItemBomb(now); ok {
		t.Fatal("accepted an empty blast")
	}
}

func TestEconomySwapChangesOnlyPreviewAndRejectsChallenge(t *testing.T) {
	now := time.Unix(1, 0)
	g := newGameInMode(mixMode)
	g.economy = &runEconomy{RNG: 1, Countdown: 5}
	current, next := g.current, g.next
	if !g.useItemSwap(now) || current != g.current || next == g.next {
		t.Fatal("swap didn't replace only the preview")
	}
	g.paused = true
	if g.useItemSwap(now) {
		t.Fatal("swap accepted while paused")
	}
	puzzle := newChallenge(0)
	puzzle.economy = g.economy
	if puzzle.useItemSwap(now) {
		t.Fatal("swap accepted in Challenge")
	}
	if _, ok := puzzle.useItemBomb(now); ok {
		t.Fatal("bomb accepted in Challenge")
	}
}

func TestEconomyCoinCadenceCapsEachRun(t *testing.T) {
	g := newGame()
	g.economy = &runEconomy{RNG: 1, Countdown: 1}
	last := 0
	for i := 1; i < 200; i++ {
		g.spawn()
		if g.economy.Active != 0 {
			if i-last > 9 || last != 0 && i-last < 5 {
				t.Fatalf("wrong gap at placement %d", i)
			}
			last = i
		}
	}
	if g.economy.Generated != coinRunCap {
		t.Fatalf("cap not observed: %d", g.economy.Generated)
	}
}

func TestCoinMovesWithCompactionAndBombClearDoesNotPayDestroyedCoin(t *testing.T) {
	now := time.Unix(1, 0)
	g := newGameInMode(mixMode)
	g.enableEconomy()
	g.economy.Generated = 2
	g.board[17][9] = 4
	g.economy.Coins[17][9] = true
	for x := range g.board[19] {
		g.board[19][x] = 3
	}
	g.board[19][4] = bombID
	g.economy.Coins[19][5] = true
	g.markFullRows()
	for g.clearCount != 0 {
		g.advanceClear(now)
	}
	if len(g.coinPickups) != 0 {
		t.Fatal("destroyed coin must not produce a pickup effect")
	}
	if g.economy.Earned != 0 || g.economy.Coins[19][5] || g.economy.Coins[17][9] ||
		!g.economy.Coins[18][9] || g.board[18][9] != 4 {
		t.Fatalf("bomb credit or coin compaction incorrect: %+v", g.economy)
	}
}

func TestItemsOnlyAllowedInArcade(t *testing.T) {
	now := time.Unix(1, 0)
	g := newGame()
	g.enableEconomy()
	g.board[18][5] = 4
	next, board := g.next, g.board
	if g.canUseItem(now) || g.useItemSwap(now) {
		t.Fatal("Classic allowed item swap")
	}
	if _, ok := g.useItemBomb(now); ok || g.next != next || g.board != board {
		t.Fatal("Classic item use mutated the game")
	}
}

func TestLevelProgressStopsAtTen(t *testing.T) {
	g := newGame()
	for _, row := range []struct{ lines, level, progress, step int }{
		{0, 1, 0, 10}, {9, 1, 9, 10}, {10, 2, 0, 10}, {89, 9, 9, 10},
		{90, 10, 10, 10}, {100, 10, 10, 10}, {171, 10, 10, 10},
	} {
		g.lines = row.lines
		p, s := g.levelProgress()
		if g.level() != row.level || p != row.progress || s != row.step {
			t.Fatalf("lines %d: level=%d progress=%d/%d", row.lines, g.level(), p, s)
		}
	}
}
