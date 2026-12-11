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

func TestTouchSideMoveAddsOneBoundedFloorBuffer(t *testing.T) {
	now := time.Unix(1, 0)
	g := newGame()
	g.current = piece{4, point{3, 18}, shapes[3]}
	g.current = g.landing()
	g.updateGrounding(now)
	original := g.lockAt
	if !g.moveTouchSide(1, now.Add(320*time.Millisecond)) {
		t.Fatal("expected a legal bottom adjustment")
	}
	want := original.Add(150 * time.Millisecond)
	if !g.lockAt.Equal(want) {
		t.Fatalf("deadline = %v; want %v", g.lockAt, want)
	}
	for i := 0; i < 6; i++ {
		dx := -1
		if i%2 != 0 {
			dx = 1
		}
		if !g.moveTouchSide(dx, now.Add(time.Duration(350+i*25)*time.Millisecond)) || !g.lockAt.Equal(want) {
			t.Fatal("held sideways input must not extend the floor deadline a second time")
		}
	}
	savedAt := now.Add(480 * time.Millisecond)
	copy := g.snapshot(savedAt, savedAt).restore(savedAt)
	if copy == nil || !copy.moveTouchSide(-1, savedAt.Add(time.Millisecond)) || !copy.lockAt.Equal(want) {
		t.Fatal("resume must preserve the deadline and not grant a second buffer")
	}
	if copy.advanceLock(want.Add(-time.Millisecond)) || !copy.advanceLock(want) {
		t.Fatal("block did not lock at the bounded deadline")
	}
}

func TestTouchSideMoveOffLedgeKeepsExistingDeadline(t *testing.T) {
	now := time.Unix(1, 0)
	g := ledgeGame()
	g.updateGrounding(now)
	original := g.lockAt
	if !g.moveTouchSide(1, now.Add(250*time.Millisecond)) || !g.lockAt.Equal(original) {
		t.Fatal("moving into air should not extend the grounding deadline")
	}
}
