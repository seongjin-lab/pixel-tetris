package main

import (
	"testing"
	"time"
)

func rotationFixture(id, turns int, origin point) piece {
	p := piece{id: id, origin: origin, cells: shapes[id-1]}
	for i := 0; i < turns; i++ {
		p = p.turned()
	}
	return p
}

func TestSRSKickPositions(t *testing.T) {
	for _, tc := range []struct {
		name         string
		id, state    int
		origin, want point
	}{
		{"I kicks up two and right at the floor", 1, 0, point{3, 18}, point{4, 16}},
		{"T kicks up one and left at the floor", 6, 0, point{3, 18}, point{2, 17}},
		{"I turns flat at the floor without a kick", 1, 1, point{3, 16}, point{3, 16}},
		{"I rotates away from the right wall", 1, 1, point{7, 5}, point{6, 5}},
		{"I rotates away from the left wall", 1, 3, point{-1, 5}, point{0, 5}},
	} {
		for mode, name := range []string{"classic", "mix"} {
			t.Run(name+"/"+tc.name, func(t *testing.T) {
				g := game{mode: gameMode(mode), current: rotationFixture(tc.id, tc.state, tc.origin)}
				if !g.fits(g.current) {
					t.Fatal("starting piece doesn't fit")
				}
				want := rotationFixture(tc.id, (tc.state+1)%4, tc.want)
				if !g.rotate() || g.current != want {
					t.Fatalf("got %#v, want %#v", g.current, want)
				}
			})
		}
	}
}

func TestClassicSRSBlockedRotationLeavesPieceAndLockUnchanged(t *testing.T) {
	now := time.Now()
	start := rotationFixture(1, 1, point{3, 16})
	g := game{current: start, lockAt: now.Add(lockDelay)}
	for y := 15; y < boardHeight; y++ {
		for x := 0; x < boardWidth; x++ {
			if x != 5 {
				g.board[y][x] = 2
			}
		}
	}
	if !g.fits(start) {
		t.Fatal("starting piece doesn't fit the well")
	}
	if g.rotate() || g.current != start || g.lockAt != now.Add(lockDelay) {
		t.Fatal("blocked rotation changed position, direction, or lock timing")
	}
}

func TestClassicSRSRestoredPieceUsesSameKick(t *testing.T) {
	now := time.Now()
	g := game{current: rotationFixture(1, 1, point{3, 16}), next: 2}
	g.board[18][3], g.board[18][6] = 2, 2
	saved := g.snapshot(now, now)
	// The on-disk cells describe a set; their order need not encode the pose.
	saved.Cells[0], saved.Cells[3] = saved.Cells[3], saved.Cells[0]
	restored := saved.restore(now)
	if restored == nil || !restored.rotate() || restored.current.origin != (point{2, 14}) || restored.current.rotationState() != 2 {
		t.Fatalf("resumed I didn't take the expected kick: %#v", restored)
	}
}

func TestMixSpecialPiecesKeepExistingRotation(t *testing.T) {
	dot := rotationFixture(dotID, 0, point{3, 18})
	g := game{mode: mixMode, current: dot}
	if g.rotate() || g.current != dot {
		t.Fatal("single cell rotation changed")
	}
	g.current = rotationFixture(brickID, 0, point{3, 17})
	g.board[17][5] = 2
	if !g.rotate() || g.current != rotationFixture(brickID, 1, point{2, 17}) {
		t.Fatalf("brick's sideways kick changed: %#v", g.current)
	}
	g.board[17][5] = 0
	g.current = rotationFixture(cupID, 0, point{3, 18})
	if !g.rotate() || g.current != rotationFixture(cupID, 1, point{3, 17}) {
		t.Fatalf("cup's floor kick changed: %#v", g.current)
	}
}

func TestSRSHighKickCanBeSaved(t *testing.T) {
	now := time.Now()
	for _, mode := range []gameMode{classicMode, mixMode} {
		g := game{mode: mode, current: rotationFixture(1, 0, point{3, -3}), next: 2}
		// Block all three in-place/sideways landings and the downward kick.
		for _, x := range []int{3, 5, 6} {
			g.board[0][x] = 2
		}
		if !g.rotate() || g.current.origin.y != -5 {
			t.Fatalf("expected a high kick, got %#v", g.current)
		}
		if resumed := g.snapshot(now, now).restore(now); resumed == nil || resumed.current != g.current {
			t.Fatal("classic save lost a legal SRS pose above the board")
		}
	}
}
