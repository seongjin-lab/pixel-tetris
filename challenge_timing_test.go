package main

import (
	"testing"
	"time"
)

func TestChallengeStageGravity(t *testing.T) {
	now := time.Unix(0, 0)
	themes := [][2]int{{900, 828}, {820, 748}, {740, 668}, {660, 597}}
	previous := time.Second
	for id := range challengeTargets {
		g := newChallenge(id)
		value := g.interval(now)
		if value >= previous {
			t.Errorf("stage %d gravity = %v; previous = %v, want a faster stage", id, value, previous)
		}
		previous = value
		step := id % 10
		if step == 0 || step == 9 {
			want := time.Duration(themes[id/10][step/9]) * time.Millisecond
			if value != want {
				t.Errorf("stage %d gravity = %v, want %v", id, value, want)
			}
		}
		g.lines = 20
		if actual := g.touchInterval(now); actual != value {
			t.Errorf("stage %d gravity changed mid-stage: %v to %v", id, value, actual)
		}
		fresh := newChallenge(id)
		fresh.lockAt = now.Add(320 * time.Millisecond)
		if actual := fresh.touchInterval(now); actual != 320*time.Millisecond {
			t.Errorf("stage %d lock delay changed: %v", id, actual)
		}
	}
}

func TestOrdinaryGravityStillUsesLines(t *testing.T) {
	for _, mode := range []gameMode{classicMode, mixMode} {
		g := newGameInMode(mode)
		for _, check := range []struct{ lines, ms int }{{0, 900}, {10, 850}, {20, 800}, {100, 450}} {
			g.lines = check.lines
			if actual := g.interval(time.Unix(0, 0)); actual != time.Duration(check.ms)*time.Millisecond {
				t.Errorf("mode %d after %d lines: %v", mode, check.lines, actual)
			}
		}
	}
}
