package main

import (
	"path/filepath"
	"testing"
)

func TestClassicRecordSurvivesRestart(t *testing.T) {
	path := filepath.Join(t.TempDir(), "pixel-tetris", "classic-high-score")
	first := scoreRecord{path: path}
	concurrent := scoreRecord{path: path}
	first.observe(240)
	concurrent.observe(100)

	reopened := scoreRecord{path: path, value: readScore(path)}
	if reopened.value != 240 || concurrent.value != 240 {
		t.Fatalf("기존 최고 기록이 유지되지 않았습니다 (저장 %d, 동시 실행 %d)", reopened.value, concurrent.value)
	}
	reopened.observe(310)
	if saved := readScore(path); saved != 310 {
		t.Fatalf("새 최고 기록이 저장되지 않았습니다 (%d)", saved)
	}
}
