extends RefCounted
## One plain sentence for the last hint, shown under "Why?" in the help sheet. Wraps the
## reason from ai.gd (DESIGN §Core loop). Pure and static; never mutates its inputs.

const AI = preload("res://scripts/ai.gd")
const FALLBACK := "It is the best move Odile can see."


static func reason(board: Array, side: int, cell: int) -> String:
	var text := str(AI.best_move_reason(board, side, cell)).strip_edges()
	return text if text != "" else FALLBACK
