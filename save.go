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
	Board                             [boardHeight][boardWidth]int
	ID                                int
	Origin                            [2]int
	Cells                             [4][2]int
	Next                              int
	Bag                               []int
	Score, Lines, Streak, ComboMisses int
	Clearing                          [boardHeight]bool
	ClearFrame                        int
	Lock, Spawn, Drop                 *time.Duration
	Fall                              time.Duration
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
		Version: saveVersion, Board: g.board, ID: g.current.id,
		Origin: [2]int{g.current.origin.x, g.current.origin.y}, Next: g.next, Bag: g.bag,
		Score: g.score, Lines: g.lines, Streak: g.streak, ComboMisses: g.comboMisses,
		Clearing: g.clearing, ClearFrame: g.clearFrame, Lock: offset(g.lockAt, lockDelay),
		Spawn: offset(g.spawnAt, spawnDelay), Fall: min(time.Second, max(0, fallAt.Sub(now))),
	}
	if g.dropping() {
		s.Drop = offset(g.dropStarted.Add(dropDuration), dropDuration)
	}
	for i, c := range g.current.cells {
		s.Cells[i] = [2]int{c.x, c.y}
	}
	return s
}

func (s savedGame) restore(now time.Time) *game {
	validID := func(id int) bool { return id >= 1 && id <= len(shapes) }
	if s.Version != saveVersion || !validID(s.ID) || !validID(s.Next) ||
		s.Score < 0 || s.Lines < 0 || s.Streak < 0 || s.ComboMisses < 0 || s.ComboMisses >= comboWindow ||
		s.ClearFrame < 0 || s.ClearFrame > boardWidth/2 || s.Fall < 0 || s.Fall > time.Second ||
		len(s.Bag) >= len(shapes) || s.Origin[0] < -3 || s.Origin[0] >= boardWidth || s.Origin[1] < -4 || s.Origin[1] >= boardHeight {
		return nil
	}
	var seen [len(shapes)]bool
	for _, id := range s.Bag {
		if id < 0 || id >= len(seen) || seen[id] {
			return nil
		}
		seen[id] = true
	}
	p := piece{id: s.ID, origin: point{s.Origin[0], s.Origin[1]}}
	var used [4][4]bool
	for i, c := range s.Cells {
		if c[0] < 0 || c[0] >= 4 || c[1] < 0 || c[1] >= 4 || used[c[0]][c[1]] {
			return nil
		}
		used[c[0]][c[1]] = true
		p.cells[i] = point{c[0], c[1]}
	}
	g := &game{board: s.Board, current: p, next: s.Next, bag: s.Bag, score: s.Score, lines: s.Lines,
		streak: s.Streak, comboMisses: s.ComboMisses, clearing: s.Clearing, clearFrame: s.ClearFrame}
	for y, row := range s.Board {
		for _, id := range row {
			if id < 0 || id > len(shapes) || s.Clearing[y] && id == 0 {
				return nil
			}
		}
		if s.Clearing[y] {
			g.clearCount++
		}
	}
	phases := 0
	if g.clearCount > 0 {
		phases++
	} else if s.ClearFrame != 0 {
		return nil
	}
	for _, pair := range []struct {
		d   *time.Duration
		max time.Duration
	}{{s.Lock, lockDelay}, {s.Spawn, spawnDelay}, {s.Drop, dropDuration}} {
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
	path string
	data []byte
}

func defaultRunPath() string {
	if dir, err := os.UserConfigDir(); err == nil {
		return filepath.Join(dir, "pixel-tetris", "classic-run-v1.json")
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
	if g == nil {
		return nil, 0
	}
	return g, s.Fall
}

// The engine replaces the whole snapshot so relaunch never sees a half-written board.
func (r *runStore) save(g *game, now, fallAt time.Time) error {
	if g == nil || r.path == "" {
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
