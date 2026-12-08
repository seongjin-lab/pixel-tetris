package main

import (
	"slices"
	"testing"
	"time"
)

func TestArcadeBombArmsThenDetonatesDuringRowRemoval(t *testing.T) {
	now := time.Now()
	g := game{mode: mixMode, current: rotationFixture(bombID, 0, point{-1, 18}), next: 2}
	g.board[17][2], g.board[17][3], g.board[16][0] = 5, 3, 7
	g.lock(now)
	if g.board[19][0] != bombID || g.board[17][2] != 5 || g.impact != nil || g.clearCount != 0 {
		t.Fatal("locking should only arm the bomb")
	}
	resumed := g.snapshot(now, now).restore(now)
	if resumed == nil || resumed.board[19][0] != bombID {
		t.Fatal("armed marker did not survive resume")
	}
	g = *resumed
	g.spawnAt = time.Time{} // Start a new clear phase after intervening turns.
	for x := 1; x < boardWidth; x++ {
		g.board[19][x] = 4
	}
	g.markFullRows()
	for i := 0; i < boardWidth/2; i++ {
		if g.advanceClear(now) || g.impact != nil || g.board[17][2] != 5 {
			t.Fatal("bomb fired before its row was removed")
		}
	}
	resumed = g.snapshot(now, now).restore(now)
	if resumed == nil || !resumed.advanceClear(now) || resumed.impact == nil || resumed.impact.Kind != bombID || len(resumed.impact.Bombs) != 1 {
		t.Fatal("pending bomb clear did not survive resume")
	}
	burst := resumed.impact.Bombs[0]
	if burst.Center != ([2]int{0, 19}) || burst.Wave != 0 || len(burst.Cells) != 9 ||
		!slices.Equal(burst.Debris, [][3]int{{2, 17, 5}, {0, 19, bombID}, {1, 19, 4}, {2, 19, 4}}) {
		t.Fatalf("wrong clipped footprint or debris: %+v", burst)
	}
	for i, cell := range burst.Cells {
		if cell != ([2]int{i % 3, 17 + i/3}) {
			t.Fatalf("wrong cell at %d: %v", i, cell)
		}
	}
	if resumed.board[18][3] != 3 || resumed.board[17][0] != 7 || resumed.board[18][2] != 0 ||
		resumed.lines != 1 || resumed.score != 100 || resumed.clearCount != 0 {
		t.Fatal("explosion exceeded its bounds or changed line scoring")
	}
}

func TestArcadeBombsChainInWavesWithoutDuplicateDebris(t *testing.T) {
	now := time.Now()
	g := game{mode: mixMode}
	for x := range g.board[19] {
		g.board[18][x], g.board[19][x] = 1, 2
	}
	g.board[18][2], g.board[19][4] = bombID, bombID
	g.board[17][6], g.board[15][8], g.board[12][8] = bombID, bombID, bombID
	g.board[15][7], g.board[14][6], g.board[16][4] = 6, 5, 3
	g.markFullRows()
	for g.clearCount > 0 {
		g.advanceClear(now)
	}
	if g.impact == nil || len(g.impact.Bombs) != 4 {
		t.Fatalf("both seeds and both linked bombs must fire: %+v", g.impact)
	}
	want := [][3]int{{2, 18, 0}, {4, 19, 0}, {6, 17, 1}, {8, 15, 2}}
	seen := map[[2]int]bool{}
	for i, hit := range g.impact.Bombs {
		if ([3]int{hit.Center[0], hit.Center[1], hit.Wave}) != want[i] {
			t.Fatalf("unexpected chain at %d: %+v", i, hit)
		}
		for _, debris := range hit.Debris {
			cell := [2]int{debris[0], debris[1]}
			if seen[cell] {
				t.Fatalf("duplicate debris at %v", cell)
			}
			seen[cell] = true
		}
	}
	if len(g.impact.Bombs[2].Cells) != 25 || !seen[[2]int{8, 15}] ||
		!seen[[2]int{6, 14}] || g.board[14][8] != bombID || g.lines != 2 || g.score != 300 {
		t.Fatal("wrong chain reach, remote bomb survival, or normal score")
	}
}

func TestArcadeSandSettlesOnlyInItsOriginalColumns(t *testing.T) {
	now := time.Now()
	g := game{mode: mixMode, current: rotationFixture(4, 0, point{3, 14}),
		currentPower: piecePower{Kind: sandID}, next: 2}
	g.board[16][4] = 1
	g.lock(now)
	if g.impact == nil || g.impact.Kind != sandID || len(g.impact.Trails) != 4 {
		t.Fatalf("all four O grains should fill their original columns: %v", g.impact)
	}
	want := [boardHeight][boardWidth]int{
		16: {4: 1},
		18: {4: sandID, 5: sandID}, 19: {4: sandID, 5: sandID},
	}
	if g.board != want {
		t.Fatalf("sand should fill its columns without erasing the covered ledge: %v", g.impact.Cells)
	}
	for _, trail := range g.impact.Trails {
		for i, cell := range trail {
			if cell[0] != trail[0][0] || cell[1] != trail[0][1]+i {
				t.Fatalf("animated grain path is not straight down: %v", trail)
			}
		}
	}
	if resumed := g.snapshot(now, now).restore(now); resumed == nil || resumed.board != g.board {
		t.Fatal("settled sand must survive resume as ordinary solid cells")
	}
}

func TestArcadeSandCanTriggerLineClear(t *testing.T) {
	now := time.Now()
	g := game{mode: mixMode, current: rotationFixture(1, 0, point{3, 17}),
		currentPower: piecePower{Kind: sandID}, next: 2}
	for x := range g.board[19] {
		if x < 3 || x > 6 {
			g.board[19][x] = 3
		}
	}
	g.lock(now)
	if !g.clearing[19] || g.clearCount != 1 {
		t.Fatal("line completed by falling grains did not enter the normal clear path")
	}
}

func TestArcadeBombMarksExactlyOneRotatingCell(t *testing.T) {
	now := time.Now()
	g := game{mode: mixMode, current: rotationFixture(6, 0, point{3, 10}),
		currentPower: piecePower{Kind: bombID, Cell: 0}, next: 6, nextPower: piecePower{Kind: sandID}}
	before := g.current.cells[0]
	if !g.rotate() || g.current.cells[0] == before {
		t.Fatal("could not rotate the marked T cell")
	}
	g.current = g.landing()
	saved := g.snapshot(now, now).restore(now)
	if saved == nil || saved.currentPower != g.currentPower || saved.nextPower != g.nextPower || saved.current != g.current {
		t.Fatal("rotation or resume lost the marked cell or the queued power")
	}
	saved.lock(now)
	for i, c := range g.current.points() {
		want := g.current.id
		if i == g.currentPower.Cell {
			want = bombID
		}
		if got := saved.board[g.current.origin.y+c.y][g.current.origin.x+c.x]; got != want {
			t.Fatalf("bomb cell %d: got %d, want %d", i, got, want)
		}
	}
	if saved.impact != nil {
		t.Fatal("marked bomb should wait for a clear")
	}
}

func TestArcadePowersCanBeDealtOnEveryShape(t *testing.T) {
	var seen [lastShapeID + 1][3]bool
	var g = game{mode: mixMode}
	for i := 0; i < 20000; i++ {
		g.queueNext()
		if !g.nextPower.valid(g.mode, g.next) {
			t.Fatal("queued invalid power")
		}
		k := g.nextPower.Kind
		idx := 0
		switch k {
		case bombID:
			idx = 1
		case sandID:
			idx = 2
		}
		seen[g.next][idx] = true
		var painted int
		if k == 0 {
			continue
		}
		for j := 0; j < pieceSize(g.next); j++ {
			if g.nextPower.tileID(g.next, j) == k {
				painted++
			}
		}
		want := 1
		if k == sandID {
			want = pieceSize(g.next)
		}
		if painted != want {
			t.Fatalf("%d painted %d of shape %d; want %d", k, painted, g.next, want)
		}
	}
	for _, id := range catalogue.arcadeIDs {
		if seen[id] != [3]bool{true, true, true} {
			t.Fatalf("shape %d was missing a power state: %v", id, seen[id])
		}
	}
}

func TestArcadeLegacyArmorBecomesNormalAndClearsOnce(t *testing.T) {
	now := time.Now()
	g := game{mode: mixMode, current: rotationFixture(1, 0, point{3, 18}),
		currentPower: piecePower{Kind: armorID, Cell: 1}, next: armorID, score: 1234}
	for x := range g.board[19] {
		if x < 3 || x > 6 {
			g.board[19][x] = armorID
		}
	}
	g.board[19][9] = crackedID
	old := g.snapshot(now, now)
	old.SpecialBag, old.DrawnClassics = []int{5, 0, 2}, 4
	restored := old.restore(now)
	if restored == nil || restored.score != 1234 || restored.currentPower.Kind != 0 || restored.next != dotID ||
		restored.board[19][0] != dotID || restored.board[19][9] != dotID {
		t.Fatalf("old run didn't resume without armor: %+v", restored)
	}
	restored.lock(now)
	for restored.clearCount > 0 {
		restored.advanceClear(now)
	}
	if restored.lines != 1 || restored.board[19] != ([boardWidth]int{}) {
		t.Fatal("a former armor cell survived a line")
	}
}

func TestArcadeLegacySingleBombAndSandResumeUnchanged(t *testing.T) {
	now := time.Now()
	for _, id := range []int{bombID, sandID} {
		g := game{mode: mixMode, current: rotationFixture(id, 0, point{3, 3}), next: id}
		got := g.snapshot(now, now).restore(now)
		if got == nil || got.current.id != id || got.next != id || got.currentPower.resolved(id).Kind != id {
			t.Fatalf("legacy %d power wasn't retained", id)
		}
	}
}

func TestArcadeSettledSandFallsAfterBombWithoutLosingBlast(t *testing.T) {
	now := time.Now()
	g := game{mode: mixMode}
	g.board[13][3], g.board[14][3], g.board[18][3] = sandID, sandID, 2
	for x := range g.board[19] {
		g.board[19][x] = 3
	}
	g.board[19][1], g.board[18][7] = bombID, 6
	g.markFullRows()
	for g.clearCount > 0 {
		g.advanceClear(now)
	}
	if g.impact == nil || g.impact.Kind != bombID || len(g.impact.Bombs) != 1 || len(g.impact.Trails) != 2 {
		t.Fatalf("expected one blast and two falling grains, got %+v", g.impact)
	}
	for _, trail := range g.impact.Trails {
		for _, p := range trail {
			if p[0] != 3 {
				t.Fatalf("sand left its column: %v", trail)
			}
		}
	}
	if g.board[14][3] != 0 || g.board[15][3] != 0 || g.board[19][7] != 6 ||
		g.board[18][3] != sandID || g.board[19][3] != sandID {
		t.Fatal("settled grains did not fall to the new bottom cells")
	}
}

func TestArcadeSandFillsScreenshotGapBelowTwoSolidTiles(t *testing.T) {
	now := time.Now()
	g := game{mode: mixMode, current: rotationFixture(dotID, 0, point{2, 13}), next: 2}
	g.board[16] = [boardWidth]int{0, 4, 0, 0, 0, 0, 0, sandID, 0, 4}
	g.board[17] = [boardWidth]int{4, 4, 0, 0, 0, 0, 0, 7, sandID, 4}
	g.board[18] = [boardWidth]int{4, 4, 2, 0, 0, 0, 7, 7, sandID, 4}
	g.board[19] = [boardWidth]int{4, 4, 2, 2, 2, 7, 7, 0, sandID, 4}
	g.lock(now)
	if g.clearCount != 1 || !g.clearing[19] ||
		g.board[16][7] != 0 || g.board[17][7] != 7 || g.board[18][7] != 7 || g.board[19][7] != sandID ||
		g.impact == nil || len(g.impact.Trails) != 1 {
		t.Fatalf("screenshot pocket did not fill in place: clear %d, effect %+v", g.clearCount, g.impact)
	}
	if resumed := g.snapshot(now, now).restore(now); resumed == nil || !resumed.clearing[19] {
		t.Fatal("cannot resume while the filled row is clearing")
	}
	for i := 0; i < boardWidth/2+1; i++ {
		g.advanceClear(now)
	}
	if g.lines != 1 || g.score != 100 || g.clearCount != 0 || g.spawnAt.IsZero() {
		t.Fatal("filled row must clear and score normally")
	}
}

func TestArcadeSandNeverMovesToAnAdjacentColumn(t *testing.T) {
	g := game{mode: mixMode}
	g.board[17][7], g.board[18][7], g.board[19][7] = sandID, 7, 7
	g.settleBoardSand()
	if g.board[17][7] != sandID || g.board[19][6] != 0 || g.board[19][8] != 0 || g.impact != nil {
		t.Fatal("sideways gaps must remain empty")
	}
}
