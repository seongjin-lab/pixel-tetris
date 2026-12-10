package main

import (
	"testing"
	"time"
)

func TestVersusSeedProducesMatchingShuffledBags(t *testing.T) {
	a, b, c := newVersusGame(42), newVersusGame(42), newVersusGame(43)
	diverged := false
	for range 15 {
		seen := [classicShapes + 1]bool{}
		for range classicShapes {
			if a.current.id != b.current.id || a.next != b.next || seen[a.current.id] {
				t.Fatal("matching seeded bags should contain every classic piece once")
			}
			seen[a.current.id] = true
			diverged = diverged || a.current.id != c.current.id
			a.spawn()
			b.spawn()
			c.spawn()
		}
	}
	if !diverged || a.economy != nil || a.challenge != nil {
		t.Fatal("versus seed or isolation broken")
	}
}

func TestVersusArmoredRowsApplyBetweenPiecesAndNeverClear(t *testing.T) {
	now := time.Unix(1, 0)
	g := newVersusGame(42)
	start := g.current
	if !g.queueVersusAttack(2) || !g.queueVersusAttack(1) || g.versus.Pending != 3 || g.current != start ||
		g.board != ([boardHeight][boardWidth]int{}) {
		t.Fatal("attacks must queue without affecting the active turn")
	}
	g.current = g.landing()
	g.lock(now)
	if g.advanceSpawn(now) || g.versus.Armored != 0 {
		t.Fatal("applied before spawn deadline")
	}
	if !g.advanceSpawn(now.Add(spawnDelay)) || g.versus.Pending != 0 || g.versus.Armored != 3 || g.over {
		t.Fatal("stacked attacks did not apply before spawn")
	}
	for y := boardHeight - 3; y < boardHeight; y++ {
		for _, id := range g.board[y] {
			if id != armorID {
				t.Fatal("permanent row has a hole")
			}
		}
	}
	for x := range g.board[boardHeight-4] {
		g.board[boardHeight-4][x] = 4
	}
	g.markFullRows()
	if g.clearCount != 1 {
		t.Fatalf("armor counted as clearable: %d", g.clearCount)
	}
	for g.clearCount != 0 {
		g.advanceClear(now)
	}
	if g.lines != 1 || g.score != 100 || g.versus.Armored != 3 {
		t.Fatal("armor contributed to score/lines")
	}
	for y := boardHeight - 3; y < boardHeight; y++ {
		for _, id := range g.board[y] {
			if id != armorID {
				t.Fatal("normal clear displaced armor")
			}
		}
	}
}

func TestVersusOverflowEndsMatchAndRejectsLateAttacks(t *testing.T) {
	now := time.Unix(1, 0)
	g := newVersusGame(3)
	g.board[1][0] = 4
	g.spawnAt = now
	if g.queueVersusAttack(0) || g.queueVersusAttack(21) || newGame().queueVersusAttack(1) ||
		!g.queueVersusAttack(2) || !g.advanceSpawn(now) || !g.over || g.queueVersusAttack(1) {
		t.Fatal("wrong overflow or attack validation")
	}
	if !g.spawnAt.IsZero() || g.versus.Pending != 0 {
		t.Fatal("stale transition after overflow")
	}
}
