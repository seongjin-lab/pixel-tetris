package main

import (
	"os"
	"path/filepath"
	"reflect"
	"testing"
	"time"
)

func TestSaveRestoresClassicRunAndFreezesTimers(t *testing.T) {
	now := time.Now()
	path := filepath.Join(t.TempDir(), "save", "run.json")
	g := newGame()
	g.board[19][0] = 3
	g.score, g.lines, g.streak, g.comboMisses = 843, 12, 2, 1
	g.rotate()
	g.move(-1, 0)
	g.move(0, 1)
	g.togglePause(now)
	fall := now.Add(280 * time.Millisecond)
	store := runStore{path: path}
	if err := store.save(g, now.Add(time.Hour), fall); err != nil {
		t.Fatal(err)
	}
	restored, delay := (runStore{path: path}).load(now.Add(24 * time.Hour))
	if restored == nil {
		t.Fatal("saved run did not load")
	}
	if delay != 280*time.Millisecond || restored.paused || restored.board != g.board ||
		restored.current != g.current || restored.next != g.next || !reflect.DeepEqual(restored.bag, g.bag) ||
		restored.score != 843 || restored.lines != 12 || restored.streak != 2 || restored.comboMisses != 1 {
		t.Fatalf("game or remaining time changed on relaunch: %+v / %v", restored, delay)
	}
	restored.over = true
	if err := store.save(restored, now, fall); err != nil {
		t.Fatal(err)
	}
	if g, _ := store.load(now); g != nil {
		t.Fatal("game over left a resumable run")
	}
}

func TestSaveRestoresMidDropAndMidClear(t *testing.T) {
	now := time.Now()
	later := now.Add(time.Hour)
	g := newGame()
	g.beginDrop(now)
	s := g.snapshot(now.Add(45*time.Millisecond), now.Add(48*time.Millisecond))
	drop := s.restore(later)
	if drop == nil || !drop.dropping() || drop.dropDistance != g.dropDistance ||
		drop.advanceDrop(later.Add(59*time.Millisecond)) || !drop.advanceDrop(later.Add(60*time.Millisecond)) {
		t.Fatal("drop did not resume at the recorded point")
	}
	g = newGame()
	for x := 0; x < boardWidth; x++ {
		g.board[19][x] = 1
	}
	g.clearing[19] = true
	g.clearFrame, g.clearCount = 3, 1
	g.score = 5
	after := g.snapshot(now, now.Add(clearTick)).restore(later)
	if after == nil || after.clearFrame != 3 || after.clearCount != 1 {
		t.Fatal("clear animation lost")
	}
	for i := 0; i < 3; i++ {
		after.advanceClear(later)
	}
	if after.lines != 1 || after.score != 105 || after.clearCount != 0 || after.spawnAt.IsZero() {
		t.Fatal("resumed clear did not score exactly once")
	}
	spawn := after.snapshot(later, after.spawnAt).restore(later.Add(time.Hour))
	if spawn == nil || spawn.advanceSpawn(later.Add(time.Hour)) || !spawn.advanceSpawn(later.Add(time.Hour+spawnDelay)) {
		t.Fatal("next piece did not spawn after the saved delay")
	}
}

func TestBadOrOldSaveIsNotOffered(t *testing.T) {
	path := filepath.Join(t.TempDir(), "run.json")
	store := runStore{path: path}
	for _, contents := range []string{"not a save", `{"Version":0}`, `{"Version":1,"ID":100}`} {
		if err := os.WriteFile(path, []byte(contents), 0600); err != nil {
			t.Fatal(err)
		}
		if g, _ := store.load(time.Now()); g != nil {
			t.Fatalf("loaded invalid save: %s", contents)
		}
	}
}
