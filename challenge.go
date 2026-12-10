package main

import (
	"math/rand/v2"
	"time"
)

// Each theme sets its opening tempo and its own per-stage acceleration.
// A stage's gravity stays stable while solving its fixed board.
var challengeGravity = [...]struct{ baseMS, stepMS int }{
	{900, 8}, // Harbor
	{820, 8}, // Desert
	{740, 8}, // Snow
	{660, 7}, // Secret station
}

func (c *challengeRun) fallInterval() time.Duration {
	tuning := challengeGravity[c.stage/10]
	return time.Duration(tuning.baseMS-c.stage%10*tuning.stepMS) * time.Millisecond
}

type challengeStage struct {
	board  [boardHeight][boardWidth]int
	pieces []int
	target int
}

type challengeRun struct {
	stage int
	rules challengeStage
	used  int
	won   bool
	lost  bool
}

type challengeFrame struct {
	Stage     int    `json:"stage"`
	Remaining int    `json:"remaining"`
	Target    int    `json:"target"`
	Cleared   int    `json:"cleared"`
	Status    string `json:"status"`
}

func (c *challengeRun) frame(lines int) *challengeFrame {
	if c == nil {
		return nil
	}
	status := "playing"
	if c.won {
		status = "won"
	} else if c.lost {
		status = "lost"
	}
	return &challengeFrame{Stage: c.stage, Remaining: len(c.rules.pieces) - c.used, Target: c.rules.target, Cleared: lines, Status: status}
}

func (c *challengeRun) nextPiece() int {
	if c.used >= len(c.rules.pieces) {
		return 0
	}
	return c.rules.pieces[c.used]
}

func (g *game) resolveChallenge() {
	if c := g.challenge; c != nil && g.clearCount == 0 {
		c.won = g.lines >= c.rules.target
		c.lost = !c.won && c.used >= len(c.rules.pieces)
		g.over = c.won || c.lost
	}
}

func newChallenge(id int) *game {
	stage, ok := buildChallenge(id)
	if !ok {
		return nil
	}
	g := &game{mode: classicMode, board: stage.board, challenge: &challengeRun{stage: id, rules: stage}}
	g.queueNext()
	g.spawn()
	return g
}

var challengeTargets = [...]int{
	6, 7, 8, 9, 10, 11, 12, 13, 14, 15,
	12, 13, 14, 15, 16, 17, 18, 19, 20, 21,
	19, 20, 21, 22, 23, 24, 25, 26, 27, 28,
	25, 26, 27, 28, 29, 30, 31, 32, 33, 34,
}

// Terrain describes heights only, never holes cut to suit a solution.
var challengeTerrain = [...][boardWidth]int{
	{4, 5, 3, 4, 2, 1, 4, 5, 3, 2},
	{2, 4, 6, 4, 3, 5, 4, 2, 1, 3},
	{1, 3, 4, 6, 5, 2, 4, 5, 3, 3},
	{5, 5, 3, 2, 4, 6, 4, 1, 3, 4},
	{4, 2, 3, 4, 6, 6, 2, 4, 5, 3},
	{2, 5, 3, 5, 6, 3, 2, 4, 6, 4},
	{3, 5, 5, 2, 4, 3, 6, 6, 4, 2},
	{5, 3, 2, 5, 4, 3, 5, 2, 4, 6},
	{3, 5, 4, 1, 2, 5, 6, 3, 4, 5},
	{4, 2, 6, 4, 3, 6, 2, 3, 5, 4},
}

// Distinct station profiles, from offset platforms to twin sidings. No
// pre-completed rows or sculpted holes prescribe a particular opening piece.
var stationTerrain = [...][boardWidth]int{
	{3, 4, 4, 5, 6, 5, 3, 0, 0, 1}, // Platform edge
	{0, 0, 2, 3, 5, 6, 7, 5, 3, 2}, // Ramp from the left
	{6, 7, 6, 3, 0, 0, 2, 4, 6, 5}, // Central track
	{2, 3, 5, 7, 8, 5, 0, 0, 3, 4}, // Signal tower
	{7, 6, 4, 2, 0, 0, 3, 4, 6, 7}, // Paired platforms
	{4, 5, 6, 3, 0, 1, 5, 7, 8, 6}, // Offset transfer
	{0, 0, 4, 6, 7, 8, 7, 5, 5, 3}, // Terminal ramp
	{8, 7, 5, 4, 7, 8, 5, 3, 0, 0}, // Switchback
	{6, 7, 8, 5, 2, 0, 0, 2, 7, 8}, // High viaduct
	{0, 0, 5, 9, 8, 5, 3, 7, 9, 8}, // Last departure
}

// Checked with normal placements; later stages leave fewer recovery pieces
// along a known clear, rather than giving the same error margin throughout.
var challengePieceBudgets = [...]int{
	33, 31, 32, 39, 44, 43, 40, 48, 39, 48,
	44, 46, 46, 50, 53, 53, 53, 52, 62, 61,
	59, 64, 62, 64, 61, 69, 70, 75, 74, 66,
	70, 74, 71, 77, 74, 76, 80, 77, 83, 81,
}

// Terrain seeds calibrated against the independent piece queues.
var challengeTerrainOffsets = [40]uint64{0: 1, 5: 2, 23: 1, 28: 1, 32: 8, 33: 1, 34: 28, 36: 4, 37: 341, 38: 10, 39: 5}

func buildChallenge(id int) (stage challengeStage, ok bool) {
	if id < 0 || id >= len(challengeTargets) {
		return stage, false
	}
	theme, step := id/10, id%10
	stage.target = challengeTargets[id]
	if id >= 30 {
		heights := stationTerrain[step]
		limitChallengePeak(&heights, 7+step/3)
		makeChallengeTerrain(&stage, heights, theme, 3+step,
			rand.New(rand.NewPCG(0x5a710+uint64(step)+challengeTerrainOffsets[id], 0xc4a113)))
		stage.pieces = challengeQueue(0x57a710+3433*uint64(step), challengePieceBudgets[id])
		return stage, true
	}
	terrainSeed := uint64(id) + 20261208 + challengeTerrainOffsets[id]
	switch id {
	case 16:
		terrainSeed += 1119
	case 25:
		terrainSeed += 8327
	}
	terrainRNG := rand.New(rand.NewPCG(terrainSeed, 0xc4a113))
	shift := (id * 7) % boardWidth
	valley := (id*3 + 4) % boardWidth
	heights := [boardWidth]int{}
	for col := 0; col < boardWidth; col++ {
		src := (col + shift) % boardWidth
		if theme%2 != 0 {
			src = boardWidth - 1 - src
		}
		h := challengeTerrain[step][src] + theme + step/4 + terrainRNG.IntN(3) - 1
		if col == valley || col == (valley+1)%boardWidth {
			h = min(h, terrainRNG.IntN(2))
			if col == valley {
				h = 0
			}
		}
		heights[col] = max(0, h)
	}
	limitChallengePeak(&heights, 5+theme+step/3)
	makeChallengeTerrain(&stage, heights, theme, 2+theme+step, terrainRNG)
	// A separate seed means the seven-bag never depends on the obstacle shape.
	queueSeed := 0x51b9e + uint64(id)*1337
	if id == 25 {
		queueSeed += 137
	}
	stage.pieces = challengeQueue(queueSeed, challengePieceBudgets[id])
	return stage, true
}

// Control the highest obstacle independently of the uneven silhouette.
func limitChallengePeak(heights *[boardWidth]int, peak int) {
	tallest := 0
	for x, h := range heights {
		if h > heights[tallest] {
			tallest = x
		}
	}
	for x, h := range heights {
		heights[x] = min(peak, h)
	}
	heights[tallest] = peak
}

// Leave at least two tiles above every gap and preserve open working columns.
func makeChallengeTerrain(stage *challengeStage, heights [boardWidth]int, theme, gaps int, rng *rand.Rand) {
	type cell struct{ x, y int }
	var buried []cell
	for x, height := range heights {
		for depth := 0; depth < height; depth++ {
			y := boardHeight - 1 - depth
			stage.board[y][x] = 1 + (theme+depth/2+x/3)%classicShapes
			if depth < height-2 {
				buried = append(buried, cell{x, y})
			}
		}
	}
	rng.Shuffle(len(buried), func(i, j int) { buried[i], buried[j] = buried[j], buried[i] })
	for _, at := range buried[:min(gaps, len(buried))] {
		stage.board[at.y][at.x] = 0
	}
}

func challengeQueue(seed uint64, budget int) []int {
	queueRNG := rand.New(rand.NewPCG(seed, 0x88f927))
	pieces := make([]int, 0, budget)
	for len(pieces) < budget {
		bag := queueRNG.Perm(classicShapes)
		for _, index := range bag {
			if len(pieces) == budget {
				break
			}
			pieces = append(pieces, index+1)
		}
	}
	return pieces
}
