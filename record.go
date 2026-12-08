package main

import (
	"os"
	"path/filepath"
	"strconv"
	"strings"
)

type scoreRecord struct {
	path  string
	value int
}

func loadScoreRecord(mode gameMode) scoreRecord {
	dir, err := os.UserConfigDir()
	if err != nil {
		return scoreRecord{}
	}
	name := "classic-high-score"
	if mode == mixMode {
		name = "mix-high-score"
	}
	path := filepath.Join(dir, "pixel-tetris", name)
	return scoreRecord{path: path, value: readScore(path)}
}

func readScore(path string) int {
	data, err := os.ReadFile(path)
	if err != nil {
		return 0
	}
	score, err := strconv.Atoi(strings.TrimSpace(string(data)))
	if err != nil || score < 0 {
		return 0
	}
	return score
}

func (r *scoreRecord) observe(score int) {
	if score <= r.value {
		return
	}
	r.value = score
	if r.path != "" {
		if saved, err := saveScore(r.path, score); err == nil {
			r.value = saved
		}
	}
}

func saveScore(path string, score int) (int, error) {
	dir := filepath.Dir(path)
	if err := os.MkdirAll(dir, 0700); err != nil {
		return 0, err
	}
	lock, err := os.OpenFile(path+".lock", os.O_CREATE|os.O_RDWR, 0600)
	if err != nil {
		return 0, err
	}
	defer lock.Close()
	unlock, err := lockScoreFile(lock)
	if err != nil {
		return 0, err
	}
	defer unlock()

	// 맥 앱과 터미널을 동시에 실행해도 더 높은 기록을 보존한다.
	if saved := readScore(path); saved >= score {
		return saved, nil
	}
	temp, err := os.CreateTemp(dir, ".classic-score-*")
	if err != nil {
		return 0, err
	}
	defer os.Remove(temp.Name())
	_, writeErr := temp.WriteString(strconv.Itoa(score) + "\n")
	closeErr := temp.Close()
	if writeErr != nil {
		return 0, writeErr
	}
	if closeErr != nil {
		return 0, closeErr
	}
	return score, os.Rename(temp.Name(), path)
}
