package main

import (
	"testing"
	"time"
)

func TestTutorialTeachesExactlyOneLineThenKeepsClassicBoard(t *testing.T) {
	now := time.Unix(500, 0)
	g := newTutorialGame()
	if g.mode != classicMode || g.current.id != 1 || g.board[boardHeight-1][tutorialGapColumn] != 0 {
		t.Fatal("the tutorial must start with an I piece and one highlighted gap")
	}
	for x, cell := range g.board[boardHeight-1] {
		if x != tutorialGapColumn && cell == 0 {
			t.Fatal("unexpected second gap")
		}
	}
	if !g.moveTouchSide(1, now) || !g.rotate() {
		t.Fatal("could not carry out right and rotate")
	}
	g.step(now, true)
	g.beginDrop(now)
	now = now.Add(g.touchDropDuration())
	g.advanceDropAfter(now, g.touchDropDuration())
	if !g.advanceLock(now.Add(lockDelay)) || g.clearCount != 1 {
		t.Fatal("first guided drop did not make one line")
	}
	for i := 0; i <= boardWidth/2; i++ {
		g.advanceClear(now.Add(lockDelay + time.Second))
	}
	if g.lines != 1 || g.clearCount != 0 || g.score < 100 {
		t.Fatal("the line was not actually cleared and scored")
	}
	if g.board[boardHeight-1][tutorialGapColumn] != 1 {
		t.Fatal("remaining blocks should carry into Classic")
	}
	if g.next == 1 {
		t.Fatal("the scripted first piece must respect the first seven-bag")
	}
}
