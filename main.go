package main

import (
	"fmt"
	"os"
	"os/signal"
	"syscall"
	"time"

	"github.com/gdamore/tcell/v2"
)

func main() {
	if err := run(); err != nil {
		fmt.Fprintf(os.Stderr, "터미널을 열 수 없습니다 (%v)\n", err)
		os.Exit(1)
	}
}

func run() error {
	if len(os.Args) == 2 && os.Args[1] == "--window" {
		return runScreen(&windowScreen{
			SimulationScreen: tcell.NewSimulationScreen("UTF-8"),
		})
	}
	screen, err := tcell.NewScreen()
	if err != nil {
		return err
	}
	return runScreen(screen)
}

func runScreen(screen tcell.Screen) error {
	if err := screen.Init(); err != nil {
		return err
	}
	defer screen.Fini()
	screen.HideCursor()
	screen.EnableMouse(tcell.MouseButtonEvents)

	audio := newSoundPlayer()
	defer audio.close()

	events := make(chan tcell.Event)
	done := make(chan struct{})
	defer close(done)
	go screen.ChannelEvents(events, done)

	signals := make(chan os.Signal, 1)
	signal.Notify(signals, os.Interrupt, syscall.SIGTERM, syscall.SIGHUP)
	defer signal.Stop(signals)

	var g *game
	store := runStore{path: defaultRunPath()}
	savedGame, _ := store.load(time.Now())
	saved := savedGame != nil
	record := loadScoreRecord()
	fall := time.NewTimer(time.Hour)
	fall.Stop()
	defer fall.Stop()
	rewardTimer := time.NewTimer(time.Hour)
	rewardTimer.Stop()
	defer rewardTimer.Stop()
	var fallAt time.Time
	scheduleFall := func(delay time.Duration) {
		fallAt = time.Now().Add(delay)
		resetTimer(fall, delay)
	}

	for {
		if g != nil {
			record.observe(g.score)
			if store.save(g, time.Now(), fallAt) == nil {
				saved = !g.over && store.path != ""
			}
		}
		draw(screen, g, audio, record.value, saved)
		select {
		case <-signals:
			_ = store.save(g, time.Now(), fallAt)
			return nil
		case <-rewardTimer.C:
			if g == nil {
				continue
			}
			g.reward.frame++
			if g.reward.visible() {
				rewardTimer.Reset(rewardTick)
			}
		case <-fall.C:
			if g == nil || g.paused || g.over {
				continue
			}
			width, height := screen.Size()
			if width < viewWidth || height < viewHeight {
				scheduleFall(100 * time.Millisecond)
				continue
			}
			now := time.Now()
			switch {
			case g.dropping():
				g.advanceDrop(now)
			case g.clearCount != 0:
				if g.advanceClear(now) && g.reward.visible() {
					resetTimer(rewardTimer, rewardTick)
					if g.reward.comboPoints > 0 {
						audio.play("combo")
					}
				}
			case !g.spawnAt.IsZero():
				if g.advanceSpawn(now) && g.over {
					audio.play("over")
				}
			case !g.lockAt.IsZero():
				if g.advanceLock(now) {
					audio.playLock(g)
				}
			default:
				g.step(now, false)
			}
			g.updateGrounding(now)
			if !g.over {
				scheduleFall(g.interval(time.Now()))
			}
		case event, ok := <-events:
			if !ok {
				return nil
			}
			if g == nil {
				now := time.Now()
				var delay time.Duration
				switch startChoice(screen, event, saved) {
				case 0:
					g = newGame()
					delay = g.interval(now)
				case 1:
					g, delay = store.load(now)
					saved = g != nil
				}
				if g != nil {
					screen.DisableMouse()
					scheduleFall(delay)
					continue
				}
			}
			switch event := event.(type) {
			case *tcell.EventResize:
				screen.Sync()
			case *tcell.EventKey:
				switch {
				case event.Key() == tcell.KeyCtrlC || event.Rune() == 'q':
					_ = store.save(g, time.Now(), fallAt)
					return nil
				case event.Key() == tcell.KeyEscape:
					if g == nil {
						return nil
					}
					_ = store.save(g, time.Now(), fallAt)
					g = nil
					stopTimer(fall)
					stopTimer(rewardTimer)
					screen.EnableMouse(tcell.MouseButtonEvents)
				case event.Rune() == 'm':
					audio.toggle()
				case g == nil:
				case event.Rune() == 'r':
					g = newGame()
					screen.DisableMouse()
					stopTimer(rewardTimer)
					scheduleFall(g.interval(time.Now()))
				case event.Rune() == 'p' && !g.over:
					now := time.Now()
					remaining := max(0, fallAt.Sub(g.pausedAt))
					g.togglePause(now)
					if g.paused {
						stopTimer(fall)
					} else {
						scheduleFall(remaining)
					}
				case !g.paused && !g.over && g.clearCount == 0 && g.spawnAt.IsZero() && !g.dropping():
					width, height := screen.Size()
					if width >= viewWidth && height >= viewHeight {
						now := time.Now()
						previousLock := g.lockAt
						if previousLock.IsZero() || now.Before(previousLock) {
							locked := playKey(g, event, audio, now)
							if locked {
								audio.playLock(g)
							}
							g.updateGrounding(now)
							if locked || g.dropping() || g.lockAt != previousLock {
								scheduleFall(g.interval(now))
							}
						}
					}
				}
			}
		}
	}
}

func startChoice(screen tcell.Screen, event tcell.Event, saved bool) int {
	width, height := screen.Size()
	if width < viewWidth || height < viewHeight {
		return -1
	}
	if key, ok := event.(*tcell.EventKey); ok && key.Key() == tcell.KeyEnter {
		if saved {
			return 1
		}
		return 0
	}
	cards := menuCards
	if !saved {
		cards.count = 1
	}
	return cards.choice(screen, event)
}

func (card cardLayout) choice(screen tcell.Screen, event tcell.Event) int {
	width, height := screen.Size()
	if width < viewWidth || height < viewHeight {
		return -1
	}
	switch event := event.(type) {
	case *tcell.EventKey:
		index := int(event.Rune() - '1')
		if index >= 0 && index < card.count {
			return index
		}
	case *tcell.EventMouse:
		x, y := event.Position()
		x -= (width - viewWidth) / 2
		y -= (height - viewHeight) / 2
		if event.Buttons()&tcell.Button1 != 0 && x >= card.x && x < card.x+card.width {
			for i := 0; i < card.count; i++ {
				top := card.row(i)
				if y >= top && y < top+card.height {
					return i
				}
			}
		}
	}
	return -1
}

func resetTimer(timer *time.Timer, delay time.Duration) {
	stopTimer(timer)
	timer.Reset(delay)
}

func stopTimer(timer *time.Timer) {
	// 이전 방식의 타이머에서도 이미 도착한 신호를 비운다.
	if !timer.Stop() {
		select {
		case <-timer.C:
		default:
		}
	}
}

func playKey(g *game, event *tcell.EventKey, audio *soundPlayer, now time.Time) bool {
	switch {
	case event.Key() == tcell.KeyLeft || event.Rune() == 'a':
		g.move(-1, 0)
	case event.Key() == tcell.KeyRight || event.Rune() == 'd':
		g.move(1, 0)
	case event.Key() == tcell.KeyUp || event.Rune() == 'w':
		if g.rotate() {
			audio.play("rotate")
		}
	case event.Key() == tcell.KeyDown || event.Rune() == 's':
		g.step(now, true)
	case event.Rune() == ' ':
		return g.beginDrop(now)
	}
	return false
}
