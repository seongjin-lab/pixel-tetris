package main

import (
	"fmt"
	"testing"
	"time"
)

func TestTouchHardDropAnimatesAndAllowsAdjustment(t *testing.T) {
	for _, tc := range []struct {
		rows int
		want time.Duration
	}{{1, 28 * time.Millisecond}, {2, 40 * time.Millisecond}, {3, 52 * time.Millisecond}, {18, dropDuration}} {
		t.Run(fmt.Sprintf("%d rows", tc.rows), func(t *testing.T) {
			g := newGame()
			g.current = piece{4, point{3, boardHeight - 2 - tc.rows}, shapes[3]}
			now := time.Unix(1, 0)
			g.beginDrop(now)
			duration := g.touchDropDuration()
			half := now.Add(duration / 2)
			if !g.dropping() || duration != tc.want ||
				g.touchDropOffset(half) <= 0 || g.touchDropOffset(half) >= float64(tc.rows) ||
				g.advanceDropAfter(half, duration) || g.score != 0 {
				t.Fatal("expected in-flight animation with no touchdown before its deadline")
			}
			landing := now.Add(duration)
			if !g.advanceDropAfter(landing, duration) || !g.lockAt.Equal(landing.Add(lockDelay)) || g.score != 2*tc.rows {
				t.Fatal("touchdown should start the normal adjustment window")
			}
			if g.board[boardHeight-1][4] != 0 || !g.move(1, 0) {
				t.Fatal("the landed piece should still be movable")
			}
			g.updateGrounding(landing.Add(100 * time.Millisecond))
			if !g.advanceLock(landing.Add(lockDelay)) || g.board[boardHeight-1][6] != 4 {
				t.Fatal("the moved piece should lock in the new column")
			}
		})
	}
}

func TestTouchHardDropAtGroundPreservesAdjustmentDeadline(t *testing.T) {
	g := newGame()
	g.current = piece{4, point{3, boardHeight - 2}, shapes[3]}
	now := time.Unix(1, 0)
	g.updateGrounding(now)
	g.beginDrop(now.Add(time.Millisecond))
	if g.dropping() || !g.lockAt.Equal(now.Add(lockDelay)) || !g.move(1, 0) {
		t.Fatal("a grounded flick should not lock or extend the adjustment window")
	}
}
