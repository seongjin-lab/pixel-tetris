package main

import (
	"fmt"
	"testing"
	"time"
)

func TestChallengesAreLongerAndStillPlayable(t *testing.T) {
	if len(challengeTargets) != 40 {
		t.Fatalf("expected 40 challenge stages, got %d", len(challengeTargets))
	}
	seen := map[[boardHeight][boardWidth]bool]bool{}
	firstBag := map[[classicShapes]int]int{}
	for id := range challengeTargets {
		t.Run(fmt.Sprintf("%02d", id+1), func(t *testing.T) {
			stage, ok := buildChallenge(id)
			g := newChallenge(id)
			if !ok || g == nil || g.over || g.challenge.frame(g.lines).Status != "playing" {
				t.Fatal("expected playable start")
			}
			var occupancy [boardHeight][boardWidth]bool
			count := 0
			for y, row := range stage.board {
				occupied := 0
				for x, v := range row {
					occupancy[y][x] = v != 0
					if v != 0 {
						occupied++
						count++
					}
				}
				if occupied == boardWidth {
					t.Fatal("full row before playing")
				}
			}
			if count < 18 || seen[occupancy] || stage.target < 6 || len(stage.pieces) < 20 {
				t.Fatalf("expected a distinct, prefilled multi-piece board, tiles=%d target=%d pieces=%d", count, stage.target, len(stage.pieces))
			}
			seen[occupancy] = true
			for idx := 0; idx+classicShapes <= len(stage.pieces); idx += classicShapes {
				bits := 0
				for _, shape := range stage.pieces[idx : idx+classicShapes] {
					bits |= 1 << (shape - 1)
				}
				if bits != 1<<classicShapes-1 {
					t.Fatal("expected independent full seven-piece bags")
				}
			}
			if id >= 30 {
				if stage.target < 24 || len(stage.pieces) > (stage.target*5+1)/2+12 {
					t.Fatalf("secret stage needs a substantial target on a tighter budget: %d lines / %d pieces", stage.target, len(stage.pieces))
				}
				one := chooseChallengePlacement(g)
				if one == nil || one.challenge.won {
					t.Fatal("secret stage must have a legal but non-winning first drop")
				}
			}
			bag := [classicShapes]int(stage.pieces[:classicShapes])
			if other, exists := firstBag[bag]; exists && id >= 30 {
				t.Fatalf("secret stage first bag duplicates stage %d", other)
			}
			firstBag[bag] = id
			again := newChallenge(id)
			if again.board != g.board || again.current.id != g.current.id || again.next != g.next {
				t.Fatal("restart should reproduce the board and queue")
			}
			for step := 0; step < len(stage.pieces) && !g.over; step++ {
				old := g
				g = chooseChallengePlacement(g)
				if g == nil {
					t.Fatalf("no legal placement after %d pieces and %d of %d lines", step, old.lines, stage.target)
				}
			}
			f := g.challenge.frame(g.lines)
			if !f.StatusIsWonForTest() {
				t.Fatalf("solver did not clear board: %+v", f)
			}
			wantSpare := 13 - id%10
			if id >= 30 {
				wantSpare = max(4, 12-id%10)
			}
			if f.Remaining != wantSpare {
				t.Fatalf("stage %d fixed solution leaves %d spare pieces; want %d", id, f.Remaining, wantSpare)
			}
			if id >= 30 {
				if f.Remaining < 4 || f.Remaining > 12 {
					t.Fatalf("secret stage should reward efficient placement while leaving recovery room: %+v", f)
				}
				t.Logf("secret stage cleared %d lines with %d of %d pieces left", f.Cleared, f.Remaining, len(stage.pieces))
			}
		})
	}
	if newChallenge(-1) != nil || newChallenge(40) != nil {
		t.Fatal("out of range stage accepted")
	}
}

func (f *challengeFrame) StatusIsWonForTest() bool {
	return f.Status == "won" && f.Cleared >= f.Target
}

// Runs normal rotations, horizontal input, and drops, not direct grid edits.
func chooseChallengePlacement(g *game) *game {
	var best *game
	bestValue := -1e9
	now := time.Unix(7, 0).Add(time.Duration(g.challenge.used) * time.Second)
	for rotations := 0; rotations < 4; rotations++ {
		for dx := -8; dx <= 8; dx++ {
			candidate := *g
			run := *g.challenge
			candidate.challenge = &run
			ok := true
			for range rotations {
				ok = ok && candidate.rotate()
			}
			direction := 1
			if dx < 0 {
				direction = -1
			}
			for step := 0; step != dx && ok; step += direction {
				ok = candidate.move(direction, 0)
			}
			if !ok {
				continue
			}
			candidate.current = candidate.landing()
			candidate.lock(now)
			for candidate.clearCount > 0 {
				candidate.advanceClear(now)
			}
			if candidate.challenge.won {
				return &candidate
			}
			if !candidate.over {
				candidate.advanceSpawn(now.Add(spawnDelay))
			}
			score := challengePlacementValue(&candidate, candidate.lines-g.lines)
			if best == nil || score > bestValue {
				best, bestValue = &candidate, score
			}
		}
	}
	return best
}

func challengePlacementValue(g *game, cleared int) float64 {
	var heights [boardWidth]int
	holes, depthCost, total, bump, peak := 0, 0, 0, 0, 0
	for x := range heights {
		covered := 0
		for y := 0; y < boardHeight; y++ {
			if g.board[y][x] != 0 {
				if heights[x] == 0 {
					heights[x] = boardHeight - y
				}
				covered++
			} else if covered > 0 {
				holes++
				depthCost += covered
			}
		}
		total += heights[x]
		peak = max(peak, heights[x])
		if x > 0 {
			bump += max(heights[x], heights[x-1]) - min(heights[x], heights[x-1])
		}
	}
	val := float64(cleared)*17 - float64(holes)*23 - float64(depthCost)*1.2 - float64(total)*2.2 - float64(bump)*2.1 - float64(peak*peak)*0.33
	if g.over {
		return val - 100000
	}
	return val
}

func TestChallengeLosesWhenPieceBudgetRunsOut(t *testing.T) {
	now := time.Unix(1, 0)
	g := newChallenge(0)
	g.challenge.rules.pieces = g.challenge.rules.pieces[:1]
	g.next = 0
	g.current = g.landing()
	g.lock(now)
	for g.clearCount > 0 {
		g.advanceClear(now)
	}
	f := g.challenge.frame(g.lines)
	if !g.over || f.Status != "lost" || f.Remaining != 0 || f.Cleared >= f.Target || g.next != 0 || !g.spawnAt.IsZero() {
		t.Fatalf("exhausted run should not spawn again: %+v", f)
	}
	if g.advanceSpawn(now.Add(time.Hour)) {
		t.Fatal("late timer spawned a piece")
	}
}
