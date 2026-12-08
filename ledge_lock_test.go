package main

import (
	"testing"
	"time"
)

func ledgeGame() *game {
	g := newGame()
	g.board[16][4] = 2
	g.current = piece{4, point{3, 14}, shapes[3]}
	return g
}

func TestLedgeShufflePreservesOriginalLockDeadline(t *testing.T) {
	g := ledgeGame()
	now := time.Unix(1, 0)
	g.updateGrounding(now)
	deadline := now.Add(lockDelay)
	for i := 1; i <= 10; i++ {
		dx := 1
		if i%2 == 0 {
			dx = -1
		}
		if !g.move(dx, 0) {
			t.Fatal("shuffle must be legal")
		}
		g.updateGrounding(now.Add(time.Duration(i) * 40 * time.Millisecond))
		if !g.lockAt.Equal(deadline) {
			t.Fatal("same-height adjustment must not reset a previously started deadline")
		}
	}
	if !g.advanceLock(deadline) || g.board[15][4] != 4 {
		t.Fatal("a supported piece should lock at its original deadline")
	}
}

func TestMoveOffLedgeContinuesFallingRatherThanLockingInAir(t *testing.T) {
	g := ledgeGame()
	now := time.Unix(1, 0)
	g.updateGrounding(now)
	if !g.move(1, 0) {
		t.Fatal("expected move into the gap")
	}
	g.updateGrounding(now.Add(300 * time.Millisecond))
	if g.advanceLock(now.Add(lockDelay)) || g.current.origin.y != 15 || !g.lockAt.IsZero() || g.board[15][5] != 0 {
		t.Fatal("deadline off the ledge should move down a cell rather than lock in air")
	}
}

func TestHardDropOffLedgeKeepsSaveCompatible(t *testing.T) {
	g := ledgeGame()
	now := time.Unix(1, 0)
	g.updateGrounding(now)
	g.move(1, 0)
	g.beginDrop(now.Add(time.Millisecond))
	if !g.dropping() || !g.lockAt.IsZero() ||
		g.snapshot(now.Add(time.Millisecond), now.Add(dropTick)).restore(now) == nil {
		t.Fatal("a real hard drop should clear the old deadline and remain loadable")
	}
}
