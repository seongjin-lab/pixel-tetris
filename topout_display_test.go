package main

import (
	"testing"
	"time"
)

func TestEndingPieceShowsInBoardOnSpawnCollision(t *testing.T) {
	g := &game{mode: classicMode, next: 1}
	g.board[1][4] = 5
	before := g.board
	g.spawn()
	if !g.over {
		t.Fatal("fixture did not collide")
	}
	marks := g.endingBlocks()
	if len(marks) != 4 {
		t.Fatalf("wanted all four attempt positions, got %#v", marks)
	}
	blocked := 0
	for _, b := range marks {
		if b.Tile != 1 {
			t.Fatalf("wrong piece represented: %#v", b)
		}
		if b.Blocked {
			blocked++
			if b.Index != boardWidth+4 {
				t.Fatalf("incorrect contact marked: %#v", b)
			}
		}
	}
	if blocked != 1 || g.board != before {
		t.Fatal("the display must outline the contact, not overwrite the stack")
	}
}

func TestEndingPieceShowsOnlyVisibleCellsWhenLockingAboveTop(t *testing.T) {
	g := &game{mode: classicMode}
	g.current = piece{1, point{3, -2}, [6]point{{0, 0}, {0, 1}, {0, 2}, {0, 3}}}
	g.lock(time.Unix(1, 0))
	marks := g.endingBlocks()
	if !g.over || len(marks) != 2 || marks[0].Index != 3 || marks[1].Index != boardWidth+3 || marks[0].Blocked || marks[1].Blocked {
		t.Fatalf("only the two in-board cells should remain visible, got %#v", marks)
	}
}

func TestOtherGameOverDoesNotInventAnEndingPiece(t *testing.T) {
	g := newGame()
	g.over = true
	if len(g.endingBlocks()) != 0 {
		t.Fatal("only top-of-board collisions should retain the piece")
	}
}
