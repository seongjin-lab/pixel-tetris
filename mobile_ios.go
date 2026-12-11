package main

import "C"

import (
	"encoding/json"
	"strconv"
	"strings"
	"time"
)

var mobileGame *game
var mobileTutorial bool
var mobileFall, mobileReward time.Time
var mobileStores [modeCount]runStore

//export PTSetSavePath
func PTSetSavePath(slot C.int, path *C.char) {
	if slot < 0 || slot >= C.int(modeCount) {
		return
	}
	mode := gameMode(slot)
	if value := C.GoString(path); value != mobileStores[mode].path {
		mobileStores[mode] = runStore{mode: mode, path: value}
	}
}

//export PTCanResume
func PTCanResume(slot C.int) C.int {
	if slot < 0 || slot >= C.int(modeCount) {
		return 0
	}
	if g, _ := mobileStores[gameMode(slot)].load(time.Now()); g != nil {
		return 1
	}
	return 0
}

type mobileFrame struct {
	TutorialGap *int   `json:"tutorialGap,omitempty"`
	Feedback    string `json:"feedback"`
	Mixed       bool   `json:"mixed"`

	Cells          [boardHeight * boardWidth]int `json:"cells"`
	EndingBlocks   []endingBlock                 `json:"endingBlocks,omitempty"`
	ActiveCells    []int                         `json:"activeCells,omitempty"`
	NextPower      int                           `json:"nextPower,omitempty"`
	NextTiles      []int                         `json:"nextTiles"`
	Next           []int                         `json:"next"`
	Score          int                           `json:"score"`
	Lines          int                           `json:"lines"`
	Level          int                           `json:"level"`
	LevelProgress  int                           `json:"levelProgress"`
	LevelGoal      int                           `json:"levelGoal"`
	LevelMax       bool                          `json:"levelMax"`
	Paused         bool                          `json:"paused"`
	Over           bool                          `json:"over"`
	Danger         bool                          `json:"danger"`
	Combo          int                           `json:"combo"`
	ComboPoints    int                           `json:"comboPoints"`
	Multi          int                           `json:"multi"`
	LinePoints     int                           `json:"linePoints"`
	Bright         bool                          `json:"bright"`
	Sounds         []string                      `json:"sounds"`
	Impact         *arcadeImpact                 `json:"impact,omitempty"`
	CoinCells      []int                         `json:"coinCells,omitempty"`
	CoinPickups    []int                         `json:"coinPickups,omitempty"`
	CoinsEarned    int                           `json:"coinsEarned,omitempty"`
	CoinRunID      string                        `json:"coinRunID,omitempty"`
	ItemSwapReady  bool                          `json:"itemSwapReady,omitempty"`
	ItemBombReady  bool                          `json:"itemBombReady,omitempty"`
	ItemUsed       string                        `json:"itemUsed,omitempty"`
	ItemBombCenter *[2]int                       `json:"itemBombCenter,omitempty"`
	Versus         *versusRun                    `json:"versus,omitempty"`
	Challenge      *challengeFrame               `json:"challenge,omitempty"`
	Drop           *mobileDrop                   `json:"drop,omitempty"`
}

type mobileDrop struct {
	ID        int      `json:"id"`
	Cells     [][2]int `json:"cells"`
	Tiles     []int    `json:"tiles"`
	Offset    float64  `json:"offset"`
	CoinIndex *int     `json:"coinIndex,omitempty"`
}

func saveMobileRun(g *game, now time.Time) {
	if !mobileTutorial && g != nil && g.challenge == nil && g.versus == nil {
		_ = mobileStores[g.mode].save(g, now, mobileFall)
	}
}

//export PTGame
func PTGame(input *C.char) *C.char {
	action := C.GoString(input)
	now := time.Now()
	if stage, ok := strings.CutPrefix(action, "challenge:"); ok {
		id, err := strconv.Atoi(stage)
		if err != nil {
			return nil
		}
		next := newChallenge(id)
		if next == nil {
			return nil
		}
		mobileGame = next
		mobileFall = now.Add(next.interval(now))
		mobileReward = time.Time{}
		action = "startedChallenge"
	} else if seed, ok := strings.CutPrefix(action, "versus:"); ok {
		id, err := strconv.ParseUint(seed, 10, 64)
		if err != nil {
			return nil
		}
		mobileGame = newVersusGame(id)
		mobileFall = now.Add(mobileGame.interval(now))
		mobileReward = time.Time{}
		action = "startedVersus"
	} else if rows, ok := strings.CutPrefix(action, "versusAttack:"); ok {
		count, err := strconv.Atoi(rows)
		if err != nil || mobileGame == nil || !mobileGame.queueVersusAttack(count) {
			return nil
		}
		action = "receivedVersusAttack"
	} else if action == "startedChallenge" || action == "startedVersus" || action == "receivedVersusAttack" {
		return nil
	}
	switch action {
	case "start", "startMix", "restart", "startTutorial":
		mobileTutorial = action == "startTutorial"
		if action == "restart" && mobileGame != nil && mobileGame.versus != nil {
			return nil
		}
		mode := classicMode
		if action == "startMix" {
			mode = mixMode
		}
		if action == "restart" && mobileGame != nil {
			mode = mobileGame.mode
		}
		if action == "restart" && mobileGame != nil && mobileGame.challenge != nil {
			mobileGame = newChallenge(mobileGame.challenge.stage)
		} else if mobileTutorial {
			mobileGame = newTutorialGame()
		} else {
			mobileGame = newGameInMode(mode)
		}
		mobileFall = now.Add(mobileGame.interval(now))
		mobileReward = time.Time{}
	case "finishTutorial":
		if !mobileTutorial || mobileGame == nil {
			return nil
		}
		mobileTutorial = false
		mobileFall = now.Add(mobileGame.touchInterval(now))
	case "resume", "resumeMix":
		mobileTutorial = false
		mode := classicMode
		if action == "resumeMix" {
			mode = mixMode
		}
		g, delay := mobileStores[mode].load(now)
		if g == nil {
			return nil
		}
		mobileGame = g
		mobileFall = now.Add(delay)
		mobileReward = time.Time{}
	case "menu":
		saveMobileRun(mobileGame, now)
		mobileGame = nil
		mobileTutorial = false
		return nil
	}
	g := mobileGame
	if g == nil {
		return nil
	}
	if g.versus == nil {
		g.enableEconomy()
	}
	g.coinPickups = g.coinPickups[:0]
	var itemUsed string
	var itemCenter *[2]int
	var sounds []string
	feedback := ""
	locked := false
	clearCompleted := false
	switch action {
	case "itemSwap":
		if !g.useItemSwap(now) {
			return nil
		}
		itemUsed = "swap"
	case "itemBomb":
		center, ok := g.useItemBomb(now)
		if !ok {
			return nil
		}
		itemUsed, itemCenter = "bomb", &center
		oldLock := g.lockAt
		g.updateGrounding(now)
		if oldLock != g.lockAt {
			mobileFall = now.Add(g.touchInterval(now))
		}
	case "pause", "background":
		if g.over || g.versus != nil {
			return nil
		}
		if action == "background" && g.paused {
			saveMobileRun(g, now)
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
				g.advanceDropAfter(now, g.touchDropDuration())
			case g.clearCount > 0:
				clearCompleted = g.advanceClear(now)
				if clearCompleted && g.clearCount > 0 {
					if g.clearCount > 1 {
						sounds = append(sounds, "multi")
					} else {
						sounds = append(sounds, "clear")
					}
				}
				if clearCompleted && g.reward.visible() {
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
			mobileFall = now.Add(g.touchInterval(now))
		}
		if !redraw {
			return nil
		}
	case "start", "startMix", "resume", "resumeMix", "restart", "startTutorial", "finishTutorial", "startedChallenge", "startedVersus", "receivedVersusAttack":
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
			if g.moveTouchSide(-1, now) {
				feedback = "move"
			}
		case "right":
			if g.moveTouchSide(1, now) {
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
			g.beginDrop(now)
			if g.dropping() {
				feedback = "drop"
			}
		default:
			return nil
		}
		g.updateGrounding(now)
		if locked || g.dropping() || previous != g.lockAt {
			mobileFall = now.Add(g.touchInterval(now))
		}
	}
	if locked {
		mobileFall = now.Add(g.touchInterval(now))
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
	saveMobileRun(g, now)
	frame := g.mobileFrame(sounds, now)
	frame.Feedback = feedback
	if mobileTutorial {
		x := tutorialGapColumn
		frame.TutorialGap = &x
	}
	frame.ItemUsed, frame.ItemBombCenter = itemUsed, itemCenter
	frame.CoinPickups = g.coinPickups
	if locked || clearCompleted || itemCenter != nil {
		frame.Impact = g.impact
	}
	data, err := json.Marshal(frame)
	if err != nil {
		return nil
	}
	return C.CString(string(data))
}

func (g *game) mobileFrame(sounds []string, now time.Time) mobileFrame {
	progress, goal := g.levelProgress()
	frame := mobileFrame{
		LevelProgress: progress, LevelGoal: goal, LevelMax: g.level() >= maxLevel,
		Mixed: g.mode == mixMode, Score: g.lines, Lines: g.lines, Level: g.level(), Paused: g.paused, Over: g.over,
		EndingBlocks: g.endingBlocks(),
		Versus:       g.versus, Challenge: g.challenge.frame(g.lines), Next: []int{g.next}, NextPower: g.nextPower.resolved(g.next).Kind, Sounds: sounds,
	}
	if g.economy != nil {
		frame.CoinsEarned, frame.CoinRunID = g.economy.Earned, g.economy.ID
		frame.ItemSwapReady = g.canUseItem(now) && g.next != 0
	}
	if reward := g.reward; reward.visible() {
		// On iOS, each cleared row counts as exactly one point, independently of combo or drop.
		frame.Multi, frame.LinePoints = reward.lines, reward.lines
		frame.Bright = reward.frame == 0 || reward.frame == 2
	}
	if g.next == 0 {
		frame.NextTiles = []int{}
	} else {
		for i, cell := range shapes[g.next-1][:pieceSize(g.next)] {
			frame.Next = append(frame.Next, cell.x, cell.y)
			frame.NextTiles = append(frame.NextTiles, g.nextPower.tileID(g.next, i))
		}
	}
	for y, row := range g.board {
		for x, id := range row {
			if id != 0 && frame.ItemSwapReady {
				frame.ItemBombReady = true
			}
			if y < 7 && id != 0 && !g.clearing[y] {
				frame.Danger = true
			}
			if g.clearing[y] && id != bombID {
				switch {
				case g.clearFrame == 0:
					id = clearFlashID
				case x < g.clearFrame || x >= boardWidth-g.clearFrame:
					id = 0
				default:
					id = clearDimID
				}
			}
			idx := y*boardWidth + x
			frame.Cells[idx] = id
			if g.economy != nil && g.economy.Coins[y][x] && (id != 0 || g.clearing[y]) {
				frame.CoinCells = append(frame.CoinCells, idx)
			}
		}
	}
	if !g.over && g.clearCount == 0 && g.spawnAt.IsZero() {
		p := g.current
		var drop *mobileDrop
		if g.dropping() {
			drop = &mobileDrop{ID: p.id, Offset: g.touchDropOffset(now)}
			frame.Drop = drop
		}
		for i, cell := range p.points() {
			id := g.currentPower.tileID(p.id, i)
			x, y := p.origin.x+cell.x, p.origin.y+cell.y
			tagged := g.economy != nil && g.economy.Active == i+1
			if drop != nil {
				if tagged {
					drop.CoinIndex = &i
				}
				drop.Cells = append(drop.Cells, [2]int{x, y})
				drop.Tiles = append(drop.Tiles, id)
			} else if y >= 0 {
				index := y*boardWidth + x
				frame.Cells[index] = id
				frame.ActiveCells = append(frame.ActiveCells, index)
				if tagged {
					frame.CoinCells = append(frame.CoinCells, index)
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
	if g == nil || (mobileTutorial && !g.dropping() && g.lockAt.IsZero() && g.clearCount == 0) {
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
