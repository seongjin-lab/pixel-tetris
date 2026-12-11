package main

// endingBlock describes visual feedback, never a landed block.
type endingBlock struct {
	Index   int  `json:"index"`
	Tile    int  `json:"tile"`
	Blocked bool `json:"blocked"`
}

func (g *game) endingBlocks() []endingBlock {
	if !g.over || !g.endedAtTop || pieceSize(g.current.id) == 0 {
		return nil
	}
	p := g.current
	result := make([]endingBlock, 0, pieceSize(p.id))
	for i, cell := range p.points() {
		x, y := p.origin.x+cell.x, p.origin.y+cell.y
		if x < 0 || x >= boardWidth || y < 0 || y >= boardHeight {
			continue
		}
		result = append(result, endingBlock{y*boardWidth + x, g.currentPower.tileID(p.id, i), g.board[y][x] != 0})
	}
	return result
}
