package main

import (
	"encoding/json"
	"os"
	"path/filepath"
	"testing"
	"time"

	"github.com/gdamore/tcell/v2"
)

func TestArcadeCatalogueIsCompleteAndClassicKeepsItsBag(t *testing.T) {
	var counts [7]int
	var keys = make(map[uint32]int)
	for _, id := range catalogue.arcadeIDs {
		if !isArcadeShape(id) {
			t.Fatalf("illegal arcade draw %d", id)
		}
		shape := rotationFixture(id, 0, point{})
		n := pieceSize(id)
		counts[n]++
		queue := []point{shape.cells[0]}
		seen := map[point]bool{shape.cells[0]: true}
		for i := 0; i < len(queue); i++ {
			for _, p := range shape.points() {
				if !seen[p] && ((p.x == queue[i].x && (p.y == queue[i].y-1 || p.y == queue[i].y+1)) ||
					(p.y == queue[i].y && (p.x == queue[i].x-1 || p.x == queue[i].x+1))) {
					seen[p] = true
					queue = append(queue, p)
				}
			}
		}
		if len(seen) != n {
			t.Fatalf("disconnected shape %d", id)
		}
		if n <= 5 {
			key, _ := canonicalShape(shape.points())
			if other := keys[key]; other != 0 {
				t.Fatalf("rotation duplicate %d and %d", id, other)
			}
			keys[key] = id
		}
	}
	if counts != ([7]int{0, 1, 1, 2, 7, 18, 1}) {
		t.Fatalf("wrong one-sided polyomino counts: %v", counts)
	}
	arcade := &game{mode: mixMode}
	var draws [lastShapeID + 1]int
	for i := 0; i < 30000; i++ {
		draws[arcade.drawPiece()]++
	}
	for _, id := range catalogue.arcadeIDs {
		if draws[id] < 750 || draws[id] > 1250 {
			t.Fatalf("shape %d has suspicious draw count %d", id, draws[id])
		}
	}
	classic := &game{}
	for i := 0; i < 20; i++ {
		var seen [classicShapes + 1]bool
		for j := 0; j < classicShapes; j++ {
			id := classic.drawPiece()
			if id < 1 || id > classicShapes || seen[id] {
				t.Fatalf("classic bag unexpectedly received %d twice or out of range", id)
			}
			seen[id] = true
		}
	}
}

func TestExpandedShapesRotateAndResumeAcrossAllPoses(t *testing.T) {
	now := time.Now()
	for id := firstNewShapeID; id <= lastShapeID; id++ {
		var g = game{mode: mixMode, next: id, current: rotationFixture(id, 0, point{3, 3}),
			currentPower: piecePower{Kind: bombID, Cell: pieceSize(id) - 1}}
		first := g.current
		for i := 0; i < 4; i++ {
			if !g.rotate() {
				t.Fatalf("rotation %d blocked for %d on empty board", i, id)
			}
			got := g.snapshot(now, now).restore(now)
			if got == nil || got.current != g.current || got.currentPower != g.currentPower {
				t.Fatalf("pose %d of shape %d or its bomb cell did not survive save/load", i, id)
			}
		}
		if g.current != first {
			t.Fatalf("four turns changed shape %d", id)
		}
	}
}

func TestSpecialPiecesRotateAndClearRealCellsOnly(t *testing.T) {
	now := time.Now()
	for _, id := range []int{dotID, brickID, cupID} {
		g := newGameInMode(mixMode)
		g.currentPower = piecePower{}
		g.current = piece{id: id, origin: point{3, 0}, cells: shapes[id-1]}
		original := g.current
		if id == dotID {
			if g.rotate() {
				t.Fatal("a single block should stay still")
			}
		} else {
			for i := 0; i < 4; i++ {
				if !g.rotate() {
					t.Fatalf("unable to rotate %d", id)
				}
			}
			if g.current != original {
				t.Fatalf("shape %d changed after four turns", id)
			}
		}
		g.current = g.landing()
		g.lock(now)
		n := 0
		for _, row := range g.board {
			for _, cell := range row {
				if cell == id {
					n++
				}
			}
		}
		if n != pieceSize(id) {
			t.Fatalf("locked %d cells, want %d", n, pieceSize(id))
		}
	}
	g := newGameInMode(mixMode)
	g.currentPower = piecePower{}
	g.current = piece{brickID, point{3, boardHeight - 3}, shapes[brickID-1]}
	for y := boardHeight - 3; y < boardHeight; y++ {
		for x := 0; x < boardWidth; x++ {
			if x != 3 && x != 4 {
				g.board[y][x] = 1
			}
		}
	}
	g.lock(now)
	if g.clearCount != 3 {
		t.Fatal("the upright brick should clear three rows")
	}
	for g.clearCount > 0 {
		g.advanceClear(now)
	}
	if g.lines != 3 || g.score != 500 {
		t.Fatalf("unexpected lines/score: %d %d", g.lines, g.score)
	}
}

func TestClassicLegacySaveAndMixedRunAreIndependent(t *testing.T) {
	now := time.Now()
	dir := t.TempDir()
	classic := runStore{path: filepath.Join(dir, "classic.json")}
	mix := runStore{mode: mixMode, path: filepath.Join(dir, "mix.json")}
	old := newGame()
	old.score = 123
	legacy, err := json.Marshal(old.snapshot(now, now.Add(time.Millisecond)))
	if err != nil {
		t.Fatal(err)
	}
	var raw map[string]json.RawMessage
	if err := json.Unmarshal(legacy, &raw); err != nil {
		t.Fatal(err)
	}
	for _, key := range []string{"Mode", "SpecialBag", "DrawnClassics"} {
		delete(raw, key)
	}
	legacy, err = json.Marshal(raw)
	if err != nil {
		t.Fatal(err)
	}
	if err = os.WriteFile(classic.path, legacy, 0600); err != nil {
		t.Fatal(err)
	}
	g := newGameInMode(mixMode)
	g.currentPower = piecePower{}
	g.current = piece{brickID, point{3, 1}, shapes[brickID-1]}
	g.score = 999
	g.next = cupID
	g.nextPower = piecePower{Kind: sandID}
	if !g.rotate() {
		t.Fatal("brick should rotate")
	}
	if err = mix.save(g, now, now.Add(time.Millisecond)); err != nil {
		t.Fatal(err)
	}
	got, _ := mix.load(now.Add(time.Hour))
	if got == nil || got.current != g.current || got.next != g.next || got.score != 999 || got.nextPower != g.nextPower {
		t.Fatalf("mixed game did not resume accurately: %+v", got)
	}
	if got, _ = (runStore{path: mix.path}).load(now); got != nil {
		t.Fatal("classic must not load a mixed save")
	}
	g.over = true
	if err = mix.save(g, now, now); err != nil {
		t.Fatal(err)
	}
	if got, _ = mix.load(now); got != nil {
		t.Fatal("mixed game over left a save")
	}
	if got, _ = classic.load(now); got == nil || got.score != 123 || got.mode != classicMode {
		t.Fatal("legacy classic save did not survive")
	}
}

func TestModeMenuCommands(t *testing.T) {
	screen := tcell.NewSimulationScreen("UTF-8")
	if err := screen.Init(); err != nil {
		t.Fatal(err)
	}
	defer screen.Fini()
	screen.SetSize(viewWidth, viewHeight)
	key := func(r rune) tcell.Event { return tcell.NewEventKey(tcell.KeyRune, r, tcell.ModNone) }
	enter := tcell.NewEventKey(tcell.KeyEnter, 0, tcell.ModNone)
	saved := [modeCount]bool{true, false}
	if startChoice(screen, key('3'), saved) != 2 || startChoice(screen, key('4'), saved) != -1 || startChoice(screen, enter, saved) != 1 {
		t.Fatal("unexpected menu behavior")
	}
	saved[mixMode] = true
	if startChoice(screen, key('4'), saved) != 3 {
		t.Fatal("mixed resume was not offered")
	}
}

func TestArcadeModeDisplayName(t *testing.T) {
	screen := tcell.NewSimulationScreen("UTF-8")
	if err := screen.Init(); err != nil {
		t.Fatal(err)
	}
	defer screen.Fini()
	screen.SetSize(viewWidth, viewHeight)
	assertText := func(x, y int, want string) {
		t.Helper()
		for _, r := range want {
			got, _, _, width := screen.GetContent(x, y)
			if got != r {
				t.Fatalf("label %q at (%d,%d): got %q, want %q", want, x, y, got, r)
			}
			x += width
		}
	}
	best := [modeCount]int{1024, 4096}
	saved := [modeCount]bool{true, true}
	draw(screen, nil, nil, best, saved)
	assertText(menuCards.x+2, menuCards.row(2)+1, "3  아케이드 새 게임")
	assertText(menuCards.x+2, menuCards.row(3)+1, "4  아케이드 이어하기")
	draw(screen, newGameInMode(mixMode), nil, best, saved)
	assertText(0, 1, "아케이드 모드")
}

func TestExpandedShapesCanKickAtAnEmptyBoardCorner(t *testing.T) {
	now := time.Now()
	for id := firstNewShapeID; id <= lastShapeID; id++ {
		for turn := 0; turn < 4; turn++ {
			for _, right := range []bool{false, true} {
				p := rotationFixture(id, turn, point{})
				minX, maxX, maxY := 5, 0, 0
				for _, cell := range p.points() {
					minX, maxX, maxY = min(minX, cell.x), max(maxX, cell.x), max(maxY, cell.y)
				}
				p.origin = point{-minX, boardHeight - 1 - maxY}
				if right {
					p.origin.x = boardWidth - 1 - maxX
				}
				g := game{mode: mixMode, current: p, next: dotID}
				if !g.rotate() || !g.fits(g.current) {
					t.Fatalf("shape %d, turn %d, right %t failed to kick at an empty floor corner", id, turn, right)
				}
				if got := g.snapshot(now, now).restore(now); got == nil || got.current != g.current {
					t.Fatalf("shape %d, turn %d, right %t failed to restore at the corner", id, turn, right)
				}
			}
		}
	}
}
