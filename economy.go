package main

import (
	cryptorand "crypto/rand"
	"encoding/binary"
	"encoding/hex"
	"slices"
	"time"
)

const coinRunCap = 8

// runEconomy is populated only by iOS for ordinary runs. The countdown and
// RNG are separate from the piece queue and checkpointed with the run.
type runEconomy struct {
	ID        string
	RNG       uint64
	Generated int
	Earned    int
	Countdown int
	Active    int // one-based index in the active shape, zero = no tag
	Coins     [boardHeight][boardWidth]bool
}

func (g *game) enableEconomy() {
	if g.challenge != nil || g.economy != nil {
		return
	}
	var seed [16]byte
	_, _ = cryptorand.Read(seed[:])
	e := &runEconomy{ID: hex.EncodeToString(seed[:]), RNG: binary.LittleEndian.Uint64(seed[:8])}
	if e.RNG == 0 {
		e.RNG = 1
	}
	e.Countdown = 5 + e.draw(5)
	g.economy = e
}

func (e *runEconomy) draw(n int) int {
	e.RNG ^= e.RNG << 13
	e.RNG ^= e.RNG >> 7
	e.RNG ^= e.RNG << 17
	return int(e.RNG % uint64(n))
}

func (g *game) tagActiveCoin() {
	e := g.economy
	if e == nil {
		return
	}
	e.Active = 0
	if e.Generated == coinRunCap {
		return
	}
	e.Countdown--
	if e.Countdown > 0 {
		return
	}
	var eligible [6]int
	n := 0
	for i := range g.current.points() {
		switch g.currentPower.tileID(g.current.id, i) {
		case bombID, sandID:
			continue
		}
		eligible[n] = i + 1
		n++
	}
	if n == 0 {
		e.Countdown = 1
		return
	}
	e.Active = eligible[e.draw(n)]
	e.Generated++
	e.Countdown = 5 + e.draw(5)
}

func (g *game) canUseItem(now time.Time) bool {
	return g.economy != nil && g.challenge == nil && !g.paused && !g.over &&
		g.clearCount == 0 && g.spawnAt.IsZero() && !g.dropping() &&
		(g.lockAt.IsZero() || now.Before(g.lockAt))
}

func (g *game) useItemSwap(now time.Time) bool {
	if !g.canUseItem(now) || g.next == 0 {
		return false
	}
	previous := g.next
	if g.mode == classicMode {
		// Preserve the unseen bag order. Move past the replaced shape if
		// it happens to occur again at the adjoining bag boundary.
		for i, id := range g.bag {
			if id+1 != previous {
				g.next, g.nextPower = id+1, piecePower{}
				g.bag = slices.Delete(g.bag, i, i+1)
				return true
			}
		}
	}
	for g.next == previous {
		g.queueNext()
	}
	return true
}

func (g *game) useItemBomb(now time.Time) ([2]int, bool) {
	if !g.canUseItem(now) {
		return [2]int{}, false
	}
	// Start in the middle and choose the highest occupied tile, preferring
	// columns near the center. Search the flanks if the center is empty.
	for _, cols := range [][]int{{5, 4, 6, 3}, {7, 2, 8, 1, 9, 0}} {
		for y, row := range g.board {
			for _, x := range cols {
				if row[x] != 0 {
					center := [2]int{x, y}
					g.detonateBombs([][2]int{center})
					// Normal lock processing settles sand and resolves any
					// resulting clears after the current piece is placed.
					return center, true
				}
			}
		}
	}
	return [2]int{}, false
}

func (g *game) economySnapshot() *runEconomy {
	if g.economy == nil {
		return nil
	}
	copy := *g.economy
	return &copy
}

func (e *runEconomy) restore(board [boardHeight][boardWidth]int, p piece, power piecePower) *runEconomy {
	if e == nil {
		return nil
	}
	id, err := hex.DecodeString(e.ID)
	if err != nil || len(id) != 16 || e.RNG == 0 || e.Generated < 0 || e.Generated > coinRunCap ||
		e.Earned < 0 || e.Earned > e.Generated || e.Countdown < 1 || e.Countdown > 9 ||
		e.Active < 0 || e.Active > pieceSize(p.id) {
		return nil
	}
	remaining := e.Active
	if e.Active > 0 {
		remaining = 1
		tile := power.tileID(p.id, e.Active-1)
		if tile == bombID || tile == sandID {
			return nil
		}
	}
	for y, row := range e.Coins {
		for x, hasCoin := range row {
			if hasCoin {
				if id := board[y][x]; id == 0 || id == bombID || id == sandID {
					return nil
				}
				remaining++
			}
		}
	}
	if e.Earned+remaining > e.Generated {
		return nil
	}
	copy := *e
	return &copy
}
