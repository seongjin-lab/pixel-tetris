package main

import "testing"

func TestChallengeTerrainAndTargetsProgress(t *testing.T) {
	for theme := 0; theme < 4; theme++ {
		lastTarget, lastPeak, lastGaps := 0, 0, -1
		for step := 0; step < 10; step++ {
			stage, ok := buildChallenge(theme*10 + step)
			if !ok {
				t.Fatalf("invalid theme %d stage %d", theme, step+1)
			}
			peak, gaps := 0, 0
			for x := 0; x < boardWidth; x++ {
				height := 0
				for y := 0; y < boardHeight; y++ {
					if stage.board[y][x] != 0 {
						if height == 0 {
							height = boardHeight - y
						}
					} else if height > 0 {
						gaps++
					}
				}
				peak = max(peak, height)
			}
			if stage.target <= lastTarget || peak < lastPeak || gaps <= lastGaps {
				t.Errorf("theme %d stage %d: target/peak/gaps %d/%d/%d after %d/%d/%d", theme, step+1, stage.target, peak, gaps, lastTarget, lastPeak, lastGaps)
			}
			lastTarget, lastPeak, lastGaps = stage.target, peak, gaps
		}
	}
}
