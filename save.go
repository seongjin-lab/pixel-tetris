package main

import (
	"bytes"
	"encoding/json"
	"io"
	"os"
	"path/filepath"
	"time"
)

const saveVersion = 1

type savedGame struct {
	Version                           int
	Mode                              gameMode
	SpecialBag                        []int `json:",omitempty"`
	DrawnClassics                     int   `json:",omitempty"`
	Board                             [boardHeight][boardWidth]int
	ID                                int
	Origin                            [2]int
	Cells                             [][2]int
	Next                              int
	CurrentPower, NextPower           piecePower
	Bag                               []int
	Score, Lines, Streak, ComboMisses int
	Clearing                          [boardHeight]bool
	ClearFrame                        int
	Lock, Spawn, Drop                 *time.Duration
	TouchSideBufferUsed               bool `json:",omitempty"`
	Fall                              time.Duration
	Economy                           *runEconomy `json:",omitempty"`
}

func (g *game) snapshot(now, fallAt time.Time) savedGame {
	if g.paused {
		now = g.pausedAt
	}
	offset := func(t time.Time, limit time.Duration) *time.Duration {
		if t.IsZero() {
			return nil
		}
		d := min(limit, max(0, t.Sub(now)))
		return &d
	}
	s := savedGame{
		Version: saveVersion, Economy: g.economySnapshot(), Mode: g.mode, Board: g.board, ID: g.current.id,
		Origin: [2]int{g.current.origin.x, g.current.origin.y}, Next: g.next, Bag: g.bag, CurrentPower: g.currentPower, NextPower: g.nextPower,
		Score: g.score, Lines: g.lines, Streak: g.streak, ComboMisses: g.comboMisses,
		Clearing: g.clearing, ClearFrame: g.clearFrame, Lock: offset(g.lockAt, g.maxLockDelay()), TouchSideBufferUsed: g.touchSideBufferUsed,
		Spawn: offset(g.spawnAt, spawnDelay), Fall: min(time.Second, max(0, fallAt.Sub(now))),
	}
	if g.dropping() {
		s.Drop = offset(g.dropStarted.Add(dropDuration), dropDuration)
	}
	for _, c := range g.current.points() {
		s.Cells = append(s.Cells, [2]int{c.x, c.y})
	}
	return s
}

func (s savedGame) restore(now time.Time) *game {
	minOriginX, minOriginY, maxLocal := -3, -4, 4
	if s.ID >= firstNewShapeID {
		minOriginX, minOriginY, maxLocal = -4, -8, 5
	} else if s.ID == 1 {
		// A Classic I kick can clear a stack two rows up.
		minOriginY = -5
	}
	if s.Version != saveVersion || s.Mode >= modeCount || !s.Mode.validPieceID(s.ID) || !s.Mode.validPieceID(s.Next) ||
		len(s.Cells) != pieceSize(s.ID) || len(s.SpecialBag) >= legacySpecialCount ||
		s.DrawnClassics < 0 || s.DrawnClassics > legacyClassicsBetweenSpecials ||
		s.Mode == classicMode && (len(s.SpecialBag) > 0 || s.DrawnClassics != 0) ||
		s.Score < 0 || s.Lines < 0 || s.Streak < 0 || s.ComboMisses < 0 || s.ComboMisses >= comboWindow ||
		s.ClearFrame < 0 || s.ClearFrame > boardWidth/2 || s.Fall < 0 || s.Fall > time.Second ||
		len(s.Bag) >= classicShapes || s.Origin[0] < minOriginX || s.Origin[0] >= boardWidth ||
		s.Origin[1] < minOriginY || s.Origin[1] >= boardHeight {
		return nil
	}
	// Retain the board, timers, current piece and preview when carrying a v1
	// run forward. Retire only armor and the old future-only mixed bag.
	if s.Mode == mixMode {
		if s.ID == armorID {
			s.ID = dotID
		}
		if s.Next == armorID {
			s.Next = dotID
		}
		if s.CurrentPower.Kind == armorID {
			s.CurrentPower = piecePower{}
		}
		if s.NextPower.Kind == armorID {
			s.NextPower = piecePower{}
		}
	}
	if !s.CurrentPower.valid(s.Mode, s.ID) || !s.NextPower.valid(s.Mode, s.Next) {
		return nil
	}
	var seen [classicShapes]bool
	for _, id := range s.Bag {
		if id < 0 || id >= len(seen) || seen[id] {
			return nil
		}
		seen[id] = true
	}
	var specials [legacySpecialCount]bool
	for _, id := range s.SpecialBag {
		if id < 0 || id >= legacySpecialCount || specials[id] {
			return nil
		}
		specials[id] = true
	}
	p := piece{id: s.ID, origin: point{s.Origin[0], s.Origin[1]}}
	var used [5][5]bool
	for i, c := range s.Cells {
		if c[0] < 0 || c[0] >= maxLocal || c[1] < 0 || c[1] >= maxLocal || used[c[0]][c[1]] {
			return nil
		}
		used[c[0]][c[1]] = true
		p.cells[i] = point{c[0], c[1]}
	}
	g := &game{mode: s.Mode, board: s.Board, current: p, currentPower: s.CurrentPower, next: s.Next, nextPower: s.NextPower, bag: s.Bag, score: s.Score, lines: s.Lines,
		streak: s.Streak, comboMisses: s.ComboMisses, clearing: s.Clearing, clearFrame: s.ClearFrame}
	for y, row := range s.Board {
		for x, id := range row {
			if !s.Mode.validCellID(id) || s.Clearing[y] && id == 0 {
				return nil
			}
			if id == armorID || id == crackedID {
				g.board[y][x] = dotID
			}
		}
		if s.Clearing[y] {
			g.clearCount++
		}
	}
	g.economy = s.Economy.restore(g.board, p, g.currentPower)
	phases := 0
	if g.clearCount > 0 {
		phases++
	} else if s.ClearFrame != 0 {
		return nil
	}
	g.touchSideBufferUsed = s.TouchSideBufferUsed
	for _, pair := range []struct {
		d   *time.Duration
		max time.Duration
	}{{s.Lock, g.maxLockDelay()}, {s.Spawn, spawnDelay}, {s.Drop, dropDuration}} {
		if pair.d != nil {
			if *pair.d < 0 || *pair.d > pair.max {
				return nil
			}
			phases++
		}
	}
	if phases > 1 || (g.clearCount == 0 && s.Spawn == nil && !g.fits(p)) {
		return nil
	}
	if s.Lock != nil {
		g.lockAt = now.Add(*s.Lock)
	}
	if s.Spawn != nil {
		g.spawnAt = now.Add(*s.Spawn)
	}
	if s.Drop != nil {
		g.dropStarted = now.Add(*s.Drop - dropDuration)
		g.dropDistance = g.landing().origin.y - p.origin.y
		if g.dropDistance <= 0 {
			return nil
		}
	}
	return g
}

type runStore struct {
	mode gameMode
	path string
	data []byte
}

func defaultRunPath(mode gameMode) string {
	filename := "classic-run-v1.json"
	if mode == mixMode {
		filename = "mix-run-v1.json"
	}
	if dir, err := os.UserConfigDir(); err == nil {
		return filepath.Join(dir, "pixel-tetris", filename)
	}
	return ""
}

func (r runStore) load(now time.Time) (*game, time.Duration) {
	if r.path == "" {
		return nil, 0
	}
	f, err := os.Open(r.path)
	if err != nil {
		return nil, 0
	}
	defer f.Close()
	data, err := io.ReadAll(io.LimitReader(f, 16385))
	if err != nil || len(data) > 16384 {
		return nil, 0
	}
	var s savedGame
	if json.Unmarshal(data, &s) != nil {
		return nil, 0
	}
	g := s.restore(now)
	if g == nil || g.mode != r.mode {
		return nil, 0
	}
	return g, s.Fall
}

// The engine replaces the whole snapshot so relaunch never sees a half-written board.
func (r *runStore) save(g *game, now, fallAt time.Time) error {
	if g == nil || g.mode != r.mode || r.path == "" {
		return nil
	}
	if g.over {
		r.data = nil
		err := os.Remove(r.path)
		if os.IsNotExist(err) {
			return nil
		}
		return err
	}
	data, err := json.Marshal(g.snapshot(now, fallAt))
	if err != nil || bytes.Equal(data, r.data) {
		return err
	}
	dir := filepath.Dir(r.path)
	if err = os.MkdirAll(dir, 0700); err != nil {
		return err
	}
	temp, err := os.CreateTemp(dir, ".classic-run-*")
	if err != nil {
		return err
	}
	defer os.Remove(temp.Name())
	_, writeErr := temp.Write(data)
	closeErr := temp.Close()
	if writeErr != nil {
		return writeErr
	}
	if closeErr != nil {
		return closeErr
	}
	if err = os.Rename(temp.Name(), r.path); err != nil {
		return err
	}
	r.data = data
	return nil
}
