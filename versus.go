package main

import (
	"math"
	"math/rand/v2"
)

type versusRun struct {
	Pending int `json:"pending"`
	Armored int `json:"armored"`
	rng     *rand.Rand
}

func newVersusGame(seed uint64) *game {
	g := &game{
		mode: classicMode,
		versus: &versusRun{
			rng: rand.New(rand.NewPCG(seed, seed^0x9e3779b97f4a7c15)),
		},
	}
	g.queueNext()
	g.spawn()
	return g
}

func (g *game) queueVersusAttack(rows int) bool {
	v := g.versus
	if v == nil || g.over || rows < 1 || rows > boardHeight || v.Pending > math.MaxInt-rows {
		return false
	}
	v.Pending += rows
	return true
}

// Apply incoming rows only at the final spawn boundary, when neither an
// active piece nor a pending line-clear animation can intersect the stack.
func (g *game) applyVersusAttack() {
	v := g.versus
	if v == nil || v.Pending == 0 {
		return
	}
	rows := v.Pending
	v.Pending = 0
	if rows > boardHeight {
		g.over = true
		return
	}
	for y := 0; y < rows; y++ {
		for _, tile := range g.board[y] {
			if tile != 0 {
				g.over = true
				return
			}
		}
	}
	copy(g.board[:], g.board[rows:])
	var armor [boardWidth]int
	for x := range armor {
		armor[x] = armorID
	}
	for y := boardHeight - rows; y < boardHeight; y++ {
		g.board[y] = armor
	}
	v.Armored += rows
}
