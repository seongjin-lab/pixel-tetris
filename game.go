package main

import (
	"math/rand/v2"
	"sort"
	"time"
)

const (
	boardWidth      = 10
	boardHeight     = 20
	clearTick       = 45 * time.Millisecond
	dropTick        = 16 * time.Millisecond
	dropDuration    = 105 * time.Millisecond
	lockDelay       = 450 * time.Millisecond
	touchSideBuffer = 150 * time.Millisecond
	spawnDelay      = 450 * time.Millisecond
	comboWindow     = 2
	rewardTick      = 140 * time.Millisecond
	rewardFrames    = 6
	maxLevel        = 10
)

type point struct{ x, y int }

type piece struct {
	id     int
	origin point
	cells  [6]point
}

type clearReward struct {
	lines       int
	linePoints  int
	streak      int
	comboPoints int
	frame       int
}

func (r clearReward) visible() bool {
	return r.frame < rewardFrames && (r.lines > 1 || r.comboPoints > 0)
}

type gameMode uint8

const (
	classicMode gameMode = iota
	mixMode
	modeCount
)

const (
	classicShapes                 = 7
	dotID                         = 8
	brickID                       = 9
	cupID                         = 10
	bombID                        = 11 // tile marker, and a legacy single-cell drop
	sandID                        = 12 // settled sand, and a legacy single-cell drop
	armorID                       = 13 // Versus permanent wall; normalize legacy Arcade saves
	crackedID                     = 14 // saved games only; normalized on read
	clearFlashID                  = 15
	clearDimID                    = 16
	firstNewShapeID               = 17
	arcadeShapeCount              = 30
	lastShapeID                   = firstNewShapeID + arcadeShapeCount - cupID - 1
	legacySpecialCount            = 6
	legacyClassicsBetweenSpecials = 4
)

func pieceSize(id int) int {
	if id < 1 || id > lastShapeID {
		return 0
	}
	return catalogue.sizes[id]
}

func (p piece) points() []point { return p.cells[:pieceSize(p.id)] }

func isArcadeShape(id int) bool {
	return id >= 1 && id <= cupID || id >= firstNewShapeID && id <= lastShapeID
}

func (m gameMode) validPieceID(id int) bool {
	if m == mixMode {
		return isArcadeShape(id) || id >= bombID && id <= armorID
	}
	return id >= 1 && id <= classicShapes
}

func (m gameMode) validCellID(id int) bool {
	if m == mixMode && id >= armorID && id <= crackedID {
		return true // legacy saved board
	}
	return id == 0 || m.validPieceID(id)
}

// Cell is an index in the shape, so the marking follows that same cell on turns.
// Zero-value power is a normal piece; sand covers every cell.
type piecePower struct {
	Kind int `json:"kind,omitempty"`
	Cell int `json:"cell,omitempty"`
}

func (b piecePower) valid(mode gameMode, shape int) bool {
	if b.Kind == 0 {
		return b.Cell == 0
	}
	if mode != mixMode || !isArcadeShape(shape) {
		return false
	}
	switch b.Kind {
	case sandID:
		return b.Cell == 0
	case bombID:
		return b.Cell >= 0 && b.Cell < pieceSize(shape)
	}
	return false
}

func (b piecePower) resolved(shape int) piecePower {
	if b.Kind == 0 && shape >= bombID && shape <= sandID {
		// Saves from the previous build may already have a single-cell power queued.
		return piecePower{Kind: shape}
	}
	return b
}

func (b piecePower) tileID(shape, index int) int {
	b = b.resolved(shape)
	if b.Kind == sandID || b.Kind != 0 && b.Cell == index {
		return b.Kind
	}
	return shape
}

type arcadeImpact struct {
	Kind   int         `json:"kind"`
	Cells  [][2]int    `json:"cells"`
	Trails [][][2]int  `json:"trails,omitempty"`
	Bombs  []bombBurst `json:"bombs,omitempty"`
}

type bombBurst struct {
	Center [2]int   `json:"center"`
	Wave   int      `json:"wave"`
	Cells  [][2]int `json:"cells"`
	Debris [][3]int `json:"debris"`
}

var baseShapes = [...][6]point{
	{{0, 1}, {1, 1}, {2, 1}, {3, 1}},
	{{0, 0}, {0, 1}, {1, 1}, {2, 1}},
	{{2, 0}, {0, 1}, {1, 1}, {2, 1}},
	{{1, 0}, {2, 0}, {1, 1}, {2, 1}},
	{{1, 0}, {2, 0}, {0, 1}, {1, 1}},
	{{1, 0}, {0, 1}, {1, 1}, {2, 1}},
	{{0, 0}, {1, 0}, {1, 1}, {2, 1}},
	{{1, 1}},
	{{0, 0}, {1, 0}, {0, 1}, {1, 1}, {0, 2}, {1, 2}},
	{{0, 0}, {2, 0}, {0, 1}, {1, 1}, {2, 1}},
	{{1, 1}}, // bomb
	{{1, 1}}, // legacy single-cell sand
	{{1, 1}}, // legacy armor
}

type shapeCatalogue struct {
	cells     [lastShapeID][6]point
	sizes     [lastShapeID + 1]int
	pivots    [lastShapeID + 1]int
	arcadeIDs [arcadeShapeCount]int
}

var catalogue = buildShapeCatalogue()
var shapes = catalogue.cells

// Translation and rotation are equivalent, but mirrors are not, matching
// the separate S/Z and J/L pieces in the standard set. The 25-bit key uses
// a 5×5 lattice and fixes the ID ordering across all launches.
func canonicalShape(cells []point) (uint32, []point) {
	candidate := append([]point(nil), cells...)
	bestKey := ^uint32(0)
	best := make([]point, len(candidate))
	for turn := 0; turn < 4; turn++ {
		minX, minY := candidate[0].x, candidate[0].y
		for _, p := range candidate {
			minX, minY = min(minX, p.x), min(minY, p.y)
		}
		var key uint32
		for i, p := range candidate {
			p.x, p.y = p.x-minX, p.y-minY
			candidate[i] = p
			key |= 1 << (5*p.y + p.x)
		}
		if key < bestKey {
			bestKey = key
			copy(best, candidate)
		}
		for i, p := range candidate {
			candidate[i] = point{-p.y, p.x}
		}
	}
	sort.Slice(best, func(i, j int) bool { return 5*best[i].y+best[i].x < 5*best[j].y+best[j].x })
	return bestKey, best
}

func buildShapeCatalogue() shapeCatalogue {
	var c shapeCatalogue
	copy(c.cells[:], baseShapes[:])
	sizes := [...]int{0, 4, 4, 4, 4, 4, 4, 4, 1, 6, 5, 1, 1, 1}
	copy(c.sizes[:], sizes[:])
	for id := 1; id <= cupID; id++ {
		c.arcadeIDs[id-1] = id
		c.pivots[id] = 2
	}
	c.pivots[1] = 3
	var existing [6]map[uint32]bool
	for n := 1; n <= 5; n++ {
		existing[n] = make(map[uint32]bool)
	}
	for id := 1; id <= cupID; id++ {
		n := c.sizes[id]
		if n <= 5 {
			key, _ := canonicalShape(c.cells[id-1][:n])
			existing[n][key] = true
		}
	}
	previous := map[uint32][]point{1: {{0, 0}}}
	id := firstNewShapeID
	for n := 2; n <= 5; n++ {
		current := make(map[uint32][]point)
		for _, shape := range previous {
			for _, p := range shape {
				for _, d := range [...]point{{1, 0}, {-1, 0}, {0, 1}, {0, -1}} {
					added := point{p.x + d.x, p.y + d.y}
					found := false
					for _, q := range shape {
						if q == added {
							found = true
							break
						}
					}
					if found {
						continue
					}
					key, canonical := canonicalShape(append(append([]point(nil), shape...), added))
					current[key] = canonical
				}
			}
		}
		keys := make([]uint32, 0, len(current))
		for key := range current {
			if !existing[n][key] {
				keys = append(keys, key)
			}
		}
		sort.Slice(keys, func(i, j int) bool { return keys[i] < keys[j] })
		for _, k := range keys {
			shape := current[k]
			w, h := 0, 0
			for _, p := range shape {
				w, h = max(w, p.x+1), max(h, p.y+1)
			}
			span := max(w, h)
			for i, p := range shape {
				c.cells[id-1][i] = point{p.x + (span-w)/2, p.y + (span-h)/2}
			}
			c.sizes[id], c.pivots[id] = n, span-1
			c.arcadeIDs[cupID+id-firstNewShapeID] = id
			id++
		}
		previous = current
	}
	if id != lastShapeID+1 {
		panic("wrong Arcade shape count")
	}
	return c
}

type game struct {
	mode                gameMode
	challenge           *challengeRun
	versus              *versusRun
	economy             *runEconomy
	coinPickups         []int // transient positions of awarded coins before row compaction
	board               [boardHeight][boardWidth]int
	current             piece
	currentPower        piecePower
	next                int
	nextPower           piecePower
	bag                 []int
	score               int
	lines               int
	streak              int
	comboMisses         int
	reward              clearReward
	impact              *arcadeImpact
	paused              bool
	over                bool
	endedAtTop          bool // display only; never part of a saved run
	clearing            [boardHeight]bool
	clearCount          int
	clearFrame          int
	dropStarted         time.Time
	dropDistance        int
	lockAt              time.Time
	touchSideBufferUsed bool
	spawnAt             time.Time
	pausedAt            time.Time
}

func newGame() *game { return newGameInMode(classicMode) }

// The guided right / rotate / lower / drop uses the normal I piece and SRS.
const tutorialGapColumn = 6

func newTutorialGame() *game {
	g := &game{mode: classicMode, next: 1}
	for _, id := range rand.Perm(classicShapes) {
		if id != 0 {
			g.bag = append(g.bag, id)
		}
	}
	g.spawn()
	for x := range g.board[boardHeight-1] {
		if x != tutorialGapColumn {
			g.board[boardHeight-1][x] = 2 + (x/2)%3
		}
	}
	return g
}

func newGameInMode(mode gameMode) *game {
	g := &game{mode: mode}
	g.queueNext()
	g.spawn()
	return g
}

func (g *game) drawPiece() int {
	if g.mode == mixMode {
		return catalogue.arcadeIDs[rand.IntN(len(catalogue.arcadeIDs))]
	}
	if len(g.bag) == 0 {
		if g.versus != nil {
			g.bag = g.versus.rng.Perm(classicShapes)
		} else {
			g.bag = rand.Perm(classicShapes)
		}
	}
	id := g.bag[0] + 1
	g.bag = g.bag[1:]
	return id
}

func (g *game) queueNext() {
	if g.challenge != nil {
		g.next, g.nextPower = g.challenge.nextPiece(), piecePower{}
		return
	}
	g.next, g.nextPower = g.drawPiece(), piecePower{}
	// Independent of the shape roll, so powers never skew the 30-shape odds.
	if g.mode == mixMode && rand.IntN(5) == 0 {
		g.nextPower.Kind = bombID + rand.IntN(2)
		if g.nextPower.Kind == bombID {
			g.nextPower.Cell = rand.IntN(pieceSize(g.next))
		}
	}
}

func (g *game) spawn() {
	g.spawnAt = time.Time{}
	g.touchSideBufferUsed = false
	if g.next == 0 {
		g.over = true
		if g.challenge != nil {
			g.challenge.lost = true
		}
		return
	}
	g.current = piece{g.next, point{3, 0}, shapes[g.next-1]}
	if g.next >= firstNewShapeID {
		minX, maxX, minY := 5, 0, 5
		for _, p := range g.current.points() {
			minX, maxX, minY = min(minX, p.x), max(maxX, p.x), min(minY, p.y)
		}
		g.current.origin = point{(boardWidth-(maxX-minX+1))/2 - minX, -minY}
	}
	g.currentPower = g.nextPower
	if g.challenge != nil {
		g.next, g.nextPower = 0, piecePower{}
		if next := g.challenge.used + 1; next < len(g.challenge.rules.pieces) {
			g.next = g.challenge.rules.pieces[next]
		}
	} else {
		g.queueNext()
	}
	g.over = !g.fits(g.current)
	g.endedAtTop = g.over
	if !g.over {
		g.tagActiveCoin()
	}
	if g.over && g.challenge != nil {
		g.challenge.lost = true
	}
}

func (g *game) advanceSpawn(now time.Time) bool {
	if g.over || g.clearCount != 0 || g.spawnAt.IsZero() || now.Before(g.spawnAt) {
		return false
	}
	g.applyVersusAttack()
	if g.over {
		g.spawnAt = time.Time{}
		return true
	}
	g.spawn()
	return true
}

func (g *game) fits(p piece) bool {
	if pieceSize(p.id) == 0 {
		return false
	}
	for _, cell := range p.points() {
		x, y := p.origin.x+cell.x, p.origin.y+cell.y
		if x < 0 || x >= boardWidth || y >= boardHeight {
			return false
		}
		if y >= 0 && g.board[y][x] != 0 {
			return false
		}
	}
	return true
}

func (g *game) move(dx, dy int) bool {
	p := g.current
	p.origin.x += dx
	p.origin.y += dy
	if !g.fits(p) {
		return false
	}
	g.current = p
	return true
}

// Ordered SRS tests for clockwise turns 0→R, R→2, 2→L, L→0.
// Board coordinates increase downward, unlike the published kick table.
var classicKicks = [4][5]point{
	{{0, 0}, {-1, 0}, {-1, -1}, {0, 2}, {-1, 2}},
	{{0, 0}, {1, 0}, {1, 1}, {0, -2}, {1, -2}},
	{{0, 0}, {1, 0}, {1, -1}, {0, 2}, {1, 2}},
	{{0, 0}, {-1, 0}, {-1, 1}, {0, -2}, {-1, -2}},
}

var lineKicks = [4][5]point{
	{{0, 0}, {-2, 0}, {1, 0}, {-2, 1}, {1, -2}},
	{{0, 0}, {-1, 0}, {2, 0}, {-1, -2}, {2, 1}},
	{{0, 0}, {2, 0}, {-1, 0}, {2, -1}, {-1, 2}},
	{{0, 0}, {1, 0}, {-2, 0}, {1, 2}, {-2, -1}},
}

var expandedKicks = [...]point{{0, 0}, {-1, 0}, {1, 0}, {-2, 0}, {2, 0}, {-3, 0}, {3, 0}, {-4, 0}, {4, 0}, {0, -1}, {-1, -1}, {1, -1}, {0, -2}, {-1, -2}, {1, -2}, {0, -3}, {0, -4}}

var specialKicks = [...]point{{0, 0}, {-1, 0}, {1, 0}, {-2, 0}, {2, 0}, {0, -1}, {0, -2}}

func (p piece) turned() piece {
	last := catalogue.pivots[p.id]
	for i, cell := range p.points() {
		p.cells[i] = point{last - cell.y, cell.x}
	}
	return p
}

func (p piece) rotationState() int {
	mask := func(q piece) uint16 {
		var m uint16
		for _, c := range q.points() {
			m |= 1 << (c.y*4 + c.x)
		}
		return m
	}
	// The four SRS poses already match the saved local cell coordinates.
	// Derive the pose so existing saves don't need a new field or version.
	want := mask(p)
	q := piece{id: p.id, cells: shapes[p.id-1]}
	for state := 0; state < 4; state++ {
		if mask(q) == want {
			return state
		}
		q = q.turned()
	}
	return -1
}

func (g *game) rotate() bool {
	p := g.current
	if p.id == 4 || pieceSize(p.id) < 2 {
		return false
	}
	if p.id >= firstNewShapeID {
		return g.tryRotation(p.turned(), expandedKicks[:])
	}
	if p.id > classicShapes {
		return g.tryRotation(p.turned(), specialKicks[:])
	}
	state := p.rotationState()
	if state < 0 {
		return false
	}
	if p.id == 1 {
		return g.tryRotation(p.turned(), lineKicks[state][:])
	}
	return g.tryRotation(p.turned(), classicKicks[state][:])
}

func (g *game) tryRotation(p piece, kicks []point) bool {
	origin := p.origin
	for _, kick := range kicks {
		p.origin = point{origin.x + kick.x, origin.y + kick.y}
		if g.fits(p) {
			g.current = p
			return true
		}
	}
	return false
}

func (g *game) landing() piece {
	p := g.current
	p.origin.y++
	for g.fits(p) {
		p.origin.y++
	}
	p.origin.y--
	return p
}

func (g *game) beginDrop(now time.Time) bool {
	g.dropDistance = g.landing().origin.y - g.current.origin.y
	if g.dropDistance == 0 {
		g.finishDrop(now)
		return false
	}
	// An animated drop is a real descent, not another same-height adjustment.
	g.lockAt = time.Time{}
	g.dropStarted = now
	return false
}

func (g *game) dropping() bool {
	return !g.dropStarted.IsZero()
}

func (g *game) dropProgress(now time.Time, duration time.Duration) float64 {
	if g.paused {
		now = g.pausedAt
	}
	return min(1, max(0, float64(now.Sub(g.dropStarted))/float64(duration)))
}

func (g *game) dropOffset(now time.Time) float64 {
	progress := g.dropProgress(now, dropDuration)
	return float64(g.dropDistance) * progress * progress
}

func (g *game) advanceDrop(now time.Time) bool {
	return g.advanceDropAfter(now, dropDuration)
}

func (g *game) advanceDropAfter(now time.Time, duration time.Duration) bool {
	if now.Sub(g.dropStarted) < duration {
		return false
	}
	g.finishDrop(now)
	return true
}

func (g *game) touchDropDuration() time.Duration {
	return min(dropDuration, time.Duration(16+12*g.dropDistance)*time.Millisecond)
}

func (g *game) touchDropOffset(now time.Time) float64 {
	duration := g.touchDropDuration()
	if duration == dropDuration {
		return g.dropOffset(now)
	}
	progress := g.dropProgress(now, duration)
	// A short hop should start moving right away rather than slowly easing in.
	return float64(g.dropDistance) * progress * (0.65 + 0.35*progress)
}

func (g *game) touchInterval(now time.Time) time.Duration {
	if g.dropping() {
		return min(dropTick, max(0, g.dropStarted.Add(g.touchDropDuration()).Sub(now)))
	}
	return g.interval(now)
}

func (g *game) finishDrop(now time.Time) {
	g.dropStarted = time.Time{}
	p := g.landing()
	g.score += 2 * (p.origin.y - g.current.origin.y)
	g.current = p
	g.updateGrounding(now)
}

func (g *game) step(now time.Time, soft bool) {
	if g.move(0, 1) {
		g.lockAt = time.Time{}
		if soft {
			g.score++
		}
	}
	g.updateGrounding(now)
}

// Give touch controls one extra nudge window per piece. Its deadline is
// extended by a fixed amount, never reset on every repeated input.
func (g *game) moveTouchSide(dx int, now time.Time) bool {
	wasGrounded := !g.lockAt.IsZero() && now.Before(g.lockAt) && g.grounded()
	if !g.move(dx, 0) {
		return false
	}
	if wasGrounded && g.grounded() && !g.touchSideBufferUsed {
		g.lockAt = g.lockAt.Add(touchSideBuffer)
		g.touchSideBufferUsed = true
	}
	return true
}

func (g *game) maxLockDelay() time.Duration {
	if g.touchSideBufferUsed {
		return lockDelay + touchSideBuffer
	}
	return lockDelay
}

func (g *game) grounded() bool {
	below := g.current
	below.origin.y++
	return !g.fits(below)
}

func (g *game) updateGrounding(now time.Time) {
	if g.dropping() || g.clearCount != 0 || !g.spawnAt.IsZero() || g.over {
		return
	}
	// Moving sideways off a ledge must not restart the same-height deadline.
	if g.lockAt.IsZero() && g.grounded() {
		g.lockAt = now.Add(lockDelay)
	}
}

func (g *game) advanceLock(now time.Time) bool {
	if g.lockAt.IsZero() || now.Before(g.lockAt) {
		return false
	}
	if !g.grounded() {
		// The player moved into a gap. Continue falling rather than locking in midair.
		g.step(now, false)
		return false
	}
	g.lock(now)
	return true
}

func (g *game) togglePause(now time.Time) {
	g.paused = !g.paused
	if g.paused {
		g.pausedAt = now
		return
	}
	elapsed := now.Sub(g.pausedAt)
	if !g.lockAt.IsZero() {
		g.lockAt = g.lockAt.Add(elapsed)
	}
	if !g.spawnAt.IsZero() {
		g.spawnAt = g.spawnAt.Add(elapsed)
	}
	if g.dropping() {
		g.dropStarted = g.dropStarted.Add(elapsed)
	}
}

func (g *game) lock(now time.Time) {
	g.lockAt = time.Time{}
	g.impact = nil
	if g.challenge != nil {
		g.challenge.used++
	}
	for _, cell := range g.current.points() {
		if g.current.origin.y+cell.y < 0 {
			g.over = true
			g.endedAtTop = true
			if g.challenge != nil {
				g.challenge.lost = true
			}
			return
		}
	}
	p := g.current
	power := g.currentPower.resolved(p.id)
	for i, cell := range p.points() {
		x, y := p.origin.x+cell.x, p.origin.y+cell.y
		g.board[y][x] = power.tileID(p.id, i)
		if g.economy != nil && g.economy.Active == i+1 {
			g.economy.Coins[y][x] = true
		}
	}
	if g.economy != nil {
		g.economy.Active = 0
	}
	if g.mode == mixMode {
		g.settleBoardSand()
	}
	g.markFullRows()
	g.resolveChallenge()
	if g.clearCount == 0 && !g.over {
		if g.streak > 0 {
			g.comboMisses++
			if g.comboMisses == comboWindow {
				g.streak, g.comboMisses = 0, 0
			}
		}
		g.spawnAt = now.Add(spawnDelay)
	}
}

func (g *game) markFullRows() {
	for y, row := range g.board {
		full := true
		for _, id := range row {
			if id == 0 || g.versus != nil && id == armorID {
				full = false
				break
			}
		}
		if full {
			g.clearing[y] = true
			g.clearCount++
		}
	}
}

// Resolve explosions before compaction so the footprint matches the board the
// player saw. Mark all clearing-row seeds before a breadth-first chain reaction.
func (g *game) detonateClearingBombs() {
	var seeds [][2]int
	for y, clearing := range g.clearing {
		if !clearing {
			continue
		}
		for x, tile := range g.board[y] {
			if tile == bombID {
				seeds = append(seeds, [2]int{x, y})
			}
		}
	}
	g.detonateBombs(seeds)
}

func (g *game) detonateBombs(seeds [][2]int) {
	var queued [boardHeight][boardWidth]bool
	var bursts []bombBurst
	enqueue := func(x, y, wave int) {
		if queued[y][x] {
			return
		}
		queued[y][x] = true
		bursts = append(bursts, bombBurst{Center: [2]int{x, y}, Wave: wave, Debris: [][3]int{}})
	}
	for _, center := range seeds {
		enqueue(center[0], center[1], 0)
	}
	for i := 0; i < len(bursts); i++ {
		hit := bursts[i]
		x, y := hit.Center[0], hit.Center[1]
		for row := max(0, y-2); row <= min(boardHeight-1, y+2); row++ {
			for col := max(0, x-2); col <= min(boardWidth-1, x+2); col++ {
				hit.Cells = append(hit.Cells, [2]int{col, row})
				if id := g.board[row][col]; id != 0 {
					if id == bombID {
						enqueue(col, row, hit.Wave+1)
					}
					hit.Debris = append(hit.Debris, [3]int{col, row, id})
					g.board[row][col] = 0
					if g.economy != nil {
						g.economy.Coins[row][col] = false
					}
				}
			}
		}
		bursts[i] = hit
	}
	if len(bursts) != 0 {
		g.impact = &arcadeImpact{Kind: bombID, Bombs: bursts}
	}
}

// Sand fills the lowest empty cells in its own column, even if ordinary
// blocks cover that gap. Bottom-first processing moves each grain just once.
func (g *game) settleBoardSand() {
	for y := boardHeight - 2; y >= 0; y-- {
		for x, id := range g.board[y] {
			if id != sandID {
				continue
			}
			landing := boardHeight - 1
			for landing > y && g.board[landing][x] != 0 {
				landing--
			}
			if landing == y {
				continue
			}
			g.board[y][x], g.board[landing][x] = 0, sandID
			if g.impact == nil {
				g.impact = &arcadeImpact{Kind: sandID}
			}
			trail := make([][2]int, 0, landing-y+1)
			for row := y; row <= landing; row++ {
				trail = append(trail, [2]int{x, row})
			}
			g.impact.Trails = append(g.impact.Trails, trail)
			if g.impact.Kind == sandID {
				g.impact.Cells = append(g.impact.Cells, [2]int{x, landing})
			}
		}
	}
}

func (g *game) advanceClear(now time.Time) bool {
	g.clearFrame++
	if g.clearFrame <= boardWidth/2 {
		return false
	}

	g.impact = nil
	if g.mode == mixMode {
		g.detonateClearingBombs()
	}
	write := boardHeight - 1
	for read := boardHeight - 1; read >= 0; read-- {
		if !g.clearing[read] {
			g.board[write] = g.board[read]
			if g.economy != nil {
				g.economy.Coins[write] = g.economy.Coins[read]
			}
			write--
		} else if g.economy != nil {
			for x, tagged := range g.economy.Coins[read] {
				if tagged {
					g.economy.Earned++
					g.coinPickups = append(g.coinPickups, read*boardWidth+x)
				}
			}
		}
	}
	for ; write >= 0; write-- {
		g.board[write] = [boardWidth]int{}
		if g.economy != nil {
			g.economy.Coins[write] = [boardWidth]bool{}
		}
	}
	g.streak++
	g.comboMisses = 0
	linePoints := 800*(g.clearCount/4) + [...]int{0, 100, 300, 500}[g.clearCount%4]
	g.reward = clearReward{
		lines:       g.clearCount,
		linePoints:  linePoints,
		streak:      g.streak,
		comboPoints: 50 * (g.streak - 1),
	}
	g.score += g.reward.linePoints + g.reward.comboPoints
	g.lines += g.clearCount
	g.clearing = [boardHeight]bool{}
	g.clearCount, g.clearFrame = 0, 0
	if g.mode == mixMode {
		g.settleBoardSand()
		g.markFullRows()
	}
	g.resolveChallenge()
	if g.clearCount == 0 && !g.over {
		g.spawnAt = now.Add(spawnDelay)
	}
	return true
}

const linesPerLevel = 10

func (g *game) levelProgress() (int, int) {
	if g.level() >= maxLevel {
		return linesPerLevel, linesPerLevel
	}
	return g.lines % linesPerLevel, linesPerLevel
}

func (g *game) level() int {
	return min(maxLevel, 1+g.lines/linesPerLevel)
}

func (g *game) interval(now time.Time) time.Duration {
	if g.dropping() {
		return dropTick
	}
	if g.clearCount != 0 {
		return clearTick
	}
	if !g.lockAt.IsZero() {
		return max(0, g.lockAt.Sub(now))
	}
	if !g.spawnAt.IsZero() {
		return max(0, g.spawnAt.Sub(now))
	}
	if g.challenge != nil {
		return g.challenge.fallInterval()
	}
	delay := 900 - 50*(g.level()-1)
	return time.Duration(delay) * time.Millisecond
}
