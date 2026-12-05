package main

import "C"

import (
	"encoding/json"
	"time"
)

var mobileGame *game
var mobileFall, mobileReward time.Time
var mobileStore runStore

//export PTSetSavePath
func PTSetSavePath(path *C.char) {
	if value := C.GoString(path); value != mobileStore.path {
		mobileStore = runStore{path: value}
	}
}

//export PTCanResume
func PTCanResume() C.int {
	if g, _ := mobileStore.load(time.Now()); g != nil {
		return 1
	}
	return 0
}

type mobileFrame struct {
	Feedback string `json:"feedback"`

	Cells       [boardHeight * boardWidth]int `json:"cells"`
	Next        []int                         `json:"next"`
	Score       int                           `json:"score"`
	Lines       int                           `json:"lines"`
	Level       int                           `json:"level"`
	Paused      bool                          `json:"paused"`
	Over        bool                          `json:"over"`
	Combo       int                           `json:"combo"`
	ComboPoints int                           `json:"comboPoints"`
	Multi       int                           `json:"multi"`
	LinePoints  int                           `json:"linePoints"`
	Bright      bool                          `json:"bright"`
	Sounds      []string                      `json:"sounds"`
	Drop        *mobileDrop                   `json:"drop,omitempty"`
}

type mobileDrop struct {
	ID     int       `json:"id"`
	Cells  [4][2]int `json:"cells"`
	Offset float64   `json:"offset"`
}

//export PTGame
func PTGame(input *C.char) *C.char {
	action := C.GoString(input)
	now := time.Now()
	switch action {
	case "start", "restart":
		mobileGame = newGame()
		mobileFall = now.Add(mobileGame.interval(now))
		mobileReward = time.Time{}
	case "resume":
		g, delay := mobileStore.load(now)
		if g == nil {
			return nil
		}
		mobileGame = g
		mobileFall = now.Add(delay)
		mobileReward = time.Time{}
	case "menu":
		_ = mobileStore.save(mobileGame, now, mobileFall)
		mobileGame = nil
		return nil
	}
	g := mobileGame
	if g == nil {
		return nil
	}
	var sounds []string
	feedback := ""
	locked := false
	switch action {
	case "pause", "background":
		if g.over {
			return nil
		}
		if action == "background" && g.paused {
			_ = mobileStore.save(g, now, mobileFall)
			return nil
		}
		remaining := max(0, mobileFall.Sub(g.pausedAt))
		g.togglePause(now)
		if !g.paused {
			mobileFall = now.Add(remaining)
		}
	case "tick":
		redraw := false
		if g.reward.visible() && !now.Before(mobileReward) {
			g.reward.frame++
			mobileReward = now.Add(rewardTick)
			redraw = true
		}
		if !g.paused && !g.over && !now.Before(mobileFall) {
			redraw = true
			switch {
			case g.dropping():
				g.advanceDrop(now)
			case g.clearCount > 0:
				if g.advanceClear(now) && g.reward.visible() {
					mobileReward = now.Add(rewardTick)
					if g.reward.comboPoints > 0 {
						sounds = append(sounds, "combo")
					}
				}
			case !g.spawnAt.IsZero():
				if g.advanceSpawn(now) && g.over {
					sounds = append(sounds, "over")
				}
			case !g.lockAt.IsZero():
				locked = g.advanceLock(now)
			default:
				g.step(now, false)
			}
			g.updateGrounding(now)
			mobileFall = now.Add(g.interval(now))
		}
		if !redraw {
			return nil
		}
	case "start", "resume", "restart":
	default:
		if g.paused || g.over || g.clearCount != 0 || g.dropping() || !g.spawnAt.IsZero() {
			return nil
		}
		if !g.lockAt.IsZero() && !now.Before(g.lockAt) {
			return nil
		}
		previous := g.lockAt
		switch action {
		case "left":
			if g.move(-1, 0) {
				feedback = "move"
			}
		case "right":
			if g.move(1, 0) {
				feedback = "move"
			}
		case "rotate":
			if g.rotate() {
				sounds = append(sounds, "rotate")
			}
		case "down":
			before := g.current.origin.y
			g.step(now, true)
			if g.current.origin.y != before {
				feedback = "move"
			}
		case "drop":
			locked = g.beginDrop(now)
			if g.dropping() {
				feedback = "drop"
			}
		default:
			return nil
		}
		g.updateGrounding(now)
		if locked || g.dropping() || previous != g.lockAt {
			mobileFall = now.Add(g.interval(now))
		}
	}
	if locked {
		mobileFall = now.Add(g.interval(now))
		switch {
		case g.over:
			sounds = append(sounds, "over")
		case g.clearCount > 1:
			sounds = append(sounds, "multi")
		case g.clearCount == 1:
			sounds = append(sounds, "clear")
		default:
			sounds = append(sounds, "lock")
		}
	}
	_ = mobileStore.save(g, now, mobileFall)
	frame := g.mobileFrame(sounds, now)
	frame.Feedback = feedback
	data, err := json.Marshal(frame)
	if err != nil {
		return nil
	}
	return C.CString(string(data))
}

func (g *game) mobileFrame(sounds []string, now time.Time) mobileFrame {
	frame := mobileFrame{
		Score: g.score, Lines: g.lines, Level: g.level(), Paused: g.paused, Over: g.over,
		Next: []int{g.next}, Sounds: sounds,
	}
	if reward := g.reward; reward.visible() {
		frame.Combo, frame.ComboPoints = reward.streak, reward.comboPoints
		frame.Multi, frame.LinePoints = reward.lines, reward.linePoints
		frame.Bright = reward.frame == 0 || reward.frame == 2
	}
	for _, cell := range shapes[g.next-1] {
		frame.Next = append(frame.Next, cell.x, cell.y)
	}
	for y, row := range g.board {
		for x, id := range row {
			if g.clearing[y] {
				switch {
				case g.clearFrame == 0:
					id = 8
				case x < g.clearFrame || x >= boardWidth-g.clearFrame:
					id = 0
				default:
					id = 9
				}
			}
			frame.Cells[y*boardWidth+x] = id
		}
	}
	if !g.over && g.clearCount == 0 && g.spawnAt.IsZero() {
		for i, p := range [...]piece{g.landing(), g.current} {
			id := p.id
			if i == 0 {
				id = -id
			}
			var drop *mobileDrop
			if i == 1 && g.dropping() {
				drop = &mobileDrop{ID: id, Offset: g.dropOffset(now)}
				frame.Drop = drop
			}
			for index, cell := range p.cells {
				x, y := p.origin.x+cell.x, p.origin.y+cell.y
				if drop != nil {
					drop.Cells[index] = [2]int{x, y}
				} else if y >= 0 {
					frame.Cells[y*boardWidth+x] = id
				}
			}
		}
	}
	return frame
}

func main() {}

//export PTNextTick
func PTNextTick() C.double {
	g := mobileGame
	if g == nil {
		return -1
	}
	now := time.Now()
	delay := time.Duration(-1)
	if !g.paused && !g.over {
		delay = max(0, mobileFall.Sub(now))
	}
	if g.reward.visible() {
		rewardDelay := max(0, mobileReward.Sub(now))
		if delay < 0 || rewardDelay < delay {
			delay = rewardDelay
		}
	}
	if delay < 0 {
		return -1
	}
	return C.double(delay.Seconds())
}
