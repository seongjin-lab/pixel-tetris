package main

import (
	"testing"
	"time"

	"github.com/gdamore/tcell/v2"
)

func TestHardDropClearsFourLines(t *testing.T) {
	g := newGame()
	for y := 16; y < boardHeight; y++ {
		for x := range g.board[y] {
			if x != 5 {
				g.board[y][x] = 2
			}
		}
	}
	g.board[15][0] = 3
	g.current = piece{1, point{5, 0}, [6]point{{0, 0}, {0, 1}, {0, 2}, {0, 3}}}
	next := g.next
	g.finishDrop(time.Unix(1, 0))
	g.advanceLock(time.Unix(1, 0).Add(lockDelay))
	if g.clearCount != 4 || g.lines != 0 || g.score != 32 || g.board[19][5] != 1 {
		t.Fatal("점수와 줄은 애니메이션이 끝날 때까지 반영하지 않아야 합니다")
	}

	screen := tcell.NewSimulationScreen("UTF-8")
	if err := screen.Init(); err != nil {
		t.Fatal(err)
	}
	t.Cleanup(screen.Fini)
	screen.SetSize(viewWidth, viewHeight)
	draw(screen, g, nil, [modeCount]int{}, [modeCount]bool{})
	_, _, flash, _ := screen.GetContent(1, 22)
	if _, background, _ := flash.Decompose(); background != textColor {
		t.Fatal("채운 줄의 첫 화면에 반짝임이 표시되지 않았습니다")
	}

	for frame := 1; frame <= boardWidth/2; frame++ {
		g.advanceClear(time.Unix(1, 0))
		if g.clearFrame != frame || g.clearCount != 4 || g.next != next {
			t.Fatalf("애니메이션 %d번째 화면에서 다음 블록이 너무 일찍 나왔습니다", frame)
		}
		draw(screen, g, nil, [modeCount]int{}, [modeCount]bool{})
		left, _, _, _ := screen.GetContent(2*frame-1, 22)
		right, _, _, _ := screen.GetContent(2*(boardWidth-frame)+1, 22)
		if left != '·' || right != '·' {
			t.Fatalf("애니메이션 %d번째 화면에서 양옆의 블록이 사라지지 않았습니다", frame)
		}
	}
	g.advanceClear(time.Unix(1, 0))
	if g.lines != 4 || g.score != 832 || g.board[19][0] != 3 || g.board[15] != ([boardWidth]int{}) {
		t.Fatalf("줄 삭제 후 상태가 다릅니다 (줄 %d, 점수 %d, 마지막 줄 %v)", g.lines, g.score, g.board[19])
	}
	if g.advanceSpawn(time.Unix(1, 0).Add(spawnDelay - time.Millisecond)) {
		t.Fatal("줄 삭제 뒤 다음 블록이 너무 일찍 나왔습니다")
	}
	if !g.advanceSpawn(time.Unix(1, 0).Add(spawnDelay)) || g.current.id != next || g.over {
		t.Fatal("다음 블록이 정상적으로 나오지 않았습니다")
	}
}

func TestRotationAtWall(t *testing.T) {
	g := newGame()
	g.current = piece{1, point{7, 2}, [6]point{{2, 0}, {2, 1}, {2, 2}, {2, 3}}}
	g.rotate()
	if g.current.origin.x != 6 || !g.fits(g.current) {
		t.Fatalf("오른쪽 벽에서 회전할 공간을 찾지 못했습니다 (%+v)", g.current)
	}
	if g.move(1, 0) {
		t.Fatal("블록이 벽을 통과했습니다")
	}
}

func TestComboBonusAndMultiLineReward(t *testing.T) {
	g := newGame()
	g.lines = 8
	dropForLines := func(lines int) {
		g.spawnAt = time.Time{}
		g.board = [boardHeight][boardWidth]int{}
		for y := boardHeight - lines; y < boardHeight; y++ {
			for x := range g.board[y] {
				if x != 5 {
					g.board[y][x] = 2
				}
			}
		}
		g.current = piece{1, point{5, boardHeight - 4}, [6]point{{0, 0}, {0, 1}, {0, 2}, {0, 3}}}
		g.finishDrop(time.Unix(1, 0))
		g.advanceLock(time.Unix(1, 0).Add(lockDelay))
		for g.clearCount > 0 {
			g.advanceClear(time.Unix(1, 0))
		}
	}

	dropForLines(1)
	if g.score != 100 || g.streak != 1 || g.reward.visible() {
		t.Fatalf("첫 줄 삭제에 콤보가 적용되었습니다 (점수 %d, 연속 %d)", g.score, g.streak)
	}

	dropForLines(2)
	if g.score != 450 || g.level() != 2 || g.reward != (clearReward{lines: 2, linePoints: 300, streak: 2, comboPoints: 50}) {
		t.Fatalf("두 줄 삭제와 콤보 점수가 다릅니다 (점수 %d, 연출 %+v)", g.score, g.reward)
	}

	screen := tcell.NewSimulationScreen("UTF-8")
	if err := screen.Init(); err != nil {
		t.Fatal(err)
	}
	t.Cleanup(screen.Fini)
	screen.SetSize(viewWidth, viewHeight)
	draw(screen, g, nil, [modeCount]int{}, [modeCount]bool{})
	_, _, blank, _ := screen.GetContent(23, 8)
	_, blankBG, _ := blank.Decompose()
	for _, phase := range []struct {
		frame        int
		combo, multi tcell.Color
	}{{0, accentColor, rewardGold}, {1, wellColor, wellColor}, {2, accentColor, rewardGold}, {rewardFrames, blankBG, blankBG}} {
		g.reward.frame = phase.frame
		draw(screen, g, nil, [modeCount]int{}, [modeCount]bool{})
		_, _, combo, _ := screen.GetContent(24, 8)
		_, _, multi, _ := screen.GetContent(24, 15)
		_, comboBG, _ := combo.Decompose()
		_, multiBG, _ := multi.Decompose()
		if comboBG != phase.combo || multiBG != phase.multi {
			t.Fatalf("연출의 %d번째 화면에 표시된 색상이 다릅니다", phase.frame)
		}
	}

	dropForLines(1)
	if g.score != 650 || g.reward.linePoints != 100 || g.reward.comboPoints != 100 || g.streak != 3 {
		t.Fatalf("레벨 2의 세 번째 콤보 점수가 다릅니다 (점수 %d, 연출 %+v)", g.score, g.reward)
	}

	dropForLines(0)
	dropForLines(1)
	if g.score != 900 || g.streak != 4 || g.reward.comboPoints != 150 {
		t.Fatalf("한 블록을 건너뛴 뒤 콤보가 이어지지 않았습니다 (점수 %d, 연속 %d)", g.score, g.streak)
	}
	dropForLines(0)
	dropForLines(0)
	dropForLines(1)
	if g.score != 1000 || g.streak != 1 || g.reward.visible() {
		t.Fatalf("두 블록을 건너뛴 뒤 콤보가 초기화되지 않았습니다 (점수 %d, 연속 %d)", g.score, g.streak)
	}
}

func TestDrawShowsActiveBlockWithoutLandingPreview(t *testing.T) {
	g := newGame()
	g.current = piece{4, point{3, 8}, shapes[3]}
	landing := g.landing()
	screen := tcell.NewSimulationScreen("UTF-8")
	if err := screen.Init(); err != nil {
		t.Fatal(err)
	}
	t.Cleanup(screen.Fini)
	screen.SetSize(viewWidth, viewHeight)
	draw(screen, g, nil, [modeCount]int{}, [modeCount]bool{})

	for _, cell := range g.current.points() {
		for column := range 2 {
			x := 1 + 2*(g.current.origin.x+cell.x) + column
			currentRow := 3 + g.current.origin.y + cell.y
			landingRow := 3 + landing.origin.y + cell.y
			active, _, activeStyle, _ := screen.GetContent(x, currentRow)
			atLanding, _, landingStyle, _ := screen.GetContent(x, landingRow)
			_, activeBackground, _ := activeStyle.Decompose()
			_, landingBackground, _ := landingStyle.Decompose()
			if (column == 0 && active == atLanding) || activeBackground != tcell.NewHexColor(blockColors[3]) || landingBackground != wellColor {
				t.Fatalf("expected an active block and an empty landing cell at column %d, row %d", x, landingRow)
			}
		}
	}
}

func TestAnimatedDropScoresOnlyOnLanding(t *testing.T) {
	g := newGame()
	g.current = piece{4, point{3, 0}, shapes[3]}
	start := time.Unix(1, 0)
	landing := g.landing()
	distance := landing.origin.y - g.current.origin.y
	if g.beginDrop(start) || !g.dropping() || g.interval(start) != dropTick {
		t.Fatal("즉시 낙하의 애니메이션이 시작되지 않았습니다")
	}
	half := start.Add(dropDuration / 2)
	if offset := g.dropOffset(half); offset != float64(distance)/4 {
		t.Fatalf("낙하 중간 위치가 다릅니다 (%f)", offset)
	}
	if g.advanceDrop(half) || g.score != 0 || g.board[boardHeight-1][4] != 0 {
		t.Fatal("착지 전에 점수 또는 보드가 바뀌었습니다")
	}
	touchdown := start.Add(dropDuration)
	if !g.advanceDrop(touchdown) || g.dropping() || g.score != 2*distance ||
		g.board[boardHeight-1][4] != 0 || g.lockAt != touchdown.Add(lockDelay) {
		t.Fatal("즉시 낙하가 끝난 뒤 0.45초의 이동 시간이 주어져야 합니다")
	}
	if !g.move(1, 0) {
		t.Fatal("착지 후 좌우 이동 실패")
	}
	g.updateGrounding(touchdown.Add(100 * time.Millisecond))
	if g.advanceLock(touchdown.Add(lockDelay-time.Millisecond)) || !g.advanceLock(touchdown.Add(lockDelay)) || g.board[boardHeight-1][6] != 4 {
		t.Fatal("옮긴 위치에서 시간이 지난 뒤 고정되어야 합니다")
	}
}

func TestRepeatedHardDropPreservesLandingDeadline(t *testing.T) {
	g := newGame()
	g.current = piece{4, point{3, boardHeight - 2}, shapes[3]}
	now := time.Unix(1, 0)
	g.updateGrounding(now)
	if g.beginDrop(now.Add(time.Millisecond)) || g.lockAt != now.Add(lockDelay) || g.board[boardHeight-1][4] != 0 {
		t.Fatal("즉시 낙하를 반복해도 남은 착지 시간이 유지되어야 합니다")
	}
}

func TestGravityUsesSameLockDelayAtEveryLevel(t *testing.T) {
	for _, lines := range []int{0, 140} {
		g := newGame()
		g.lines = lines
		g.current = piece{4, point{3, boardHeight - 3}, shapes[3]}
		now := time.Unix(1, 0)
		g.step(now, false)
		if g.interval(now) != lockDelay || g.board[boardHeight-1][4] != 0 {
			t.Fatalf("%d 레벨에서 착지 후 고정 시간이 다릅니다", g.level())
		}
		g.togglePause(now.Add(100 * time.Millisecond))
		g.togglePause(now.Add(time.Second))
		if remaining := g.interval(now.Add(time.Second)); remaining != lockDelay-100*time.Millisecond {
			t.Fatalf("일시정지 후 남은 고정 시간이 다릅니다 (%v)", remaining)
		}
		deadline := g.lockAt
		if !g.move(1, 0) {
			t.Fatal("일반 착지 후 좌우로 움직일 수 없습니다")
		}
		g.updateGrounding(deadline.Add(-time.Millisecond))
		if g.advanceLock(deadline.Add(-time.Millisecond)) || !g.advanceLock(deadline) ||
			g.board[boardHeight-1][4] != 0 || g.board[boardHeight-1][6] != 4 {
			t.Fatal("고정 지연이 끝난 뒤 이동한 위치에서 블록이 고정되어야 합니다")
		}
		next := g.next
		if g.interval(deadline) != spawnDelay || g.advanceSpawn(deadline.Add(spawnDelay-time.Millisecond)) ||
			!g.advanceSpawn(deadline.Add(spawnDelay)) || g.current.id != next {
			t.Fatalf("%d 레벨에서 다음 블록의 등장 간격이 다릅니다", g.level())
		}
	}
}

func TestLevelAndGravityCapAtTen(t *testing.T) {
	now := time.Unix(1, 0)
	for _, mode := range []gameMode{classicMode, mixMode} {
		g := newGameInMode(mode)
		for _, tc := range []struct {
			lines, level int
			delay        time.Duration
		}{
			{0, 1, 900 * time.Millisecond},
			{10, 2, 850 * time.Millisecond},
			{40, 5, 700 * time.Millisecond},
			{89, 9, 500 * time.Millisecond},
			{90, 10, 450 * time.Millisecond},
			{100, 10, 450 * time.Millisecond},
			{140, 10, 450 * time.Millisecond},
			{200, 10, 450 * time.Millisecond},
		} {
			g.lines = tc.lines
			if got := g.interval(now); g.level() != tc.level || got != tc.delay {
				t.Fatalf("mode %d, %d lines: level %d and delay %v; want %d and %v", mode, tc.lines, g.level(), got, tc.level, tc.delay)
			}
		}
	}
}

func TestLevelTenRunResumesAndKeepsScoring(t *testing.T) {
	now := time.Unix(1, 0)
	for _, mode := range []gameMode{classicMode, mixMode} {
		g := newGameInMode(mode)
		g.lines, g.score = 140, 2000
		g.current = piece{4, point{3, 18}, shapes[3]}
		g.currentPower = piecePower{}
		for x := range g.board[19] {
			if x != 4 && x != 5 {
				g.board[19][x] = 1
			}
		}
		g = g.snapshot(now, now).restore(now)
		if g == nil || g.level() != 10 || g.lines != 140 || g.score != 2000 {
			t.Fatalf("mode %d: old high-level run failed to resume intact", mode)
		}
		g.lock(now)
		for g.clearCount > 0 {
			g.advanceClear(now)
		}
		if g.level() != 10 || g.lines != 141 || g.score != 2100 || !g.advanceSpawn(now.Add(spawnDelay)) {
			t.Fatalf("mode %d: level ten must continue playing and scoring", mode)
		}
	}
}
