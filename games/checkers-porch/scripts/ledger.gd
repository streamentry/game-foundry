extends RefCounted
## Porch ledger (DESIGN §Porch ledger): quiet milestones worked out from the records.
## Pure and static: reads the win counts and the best kings count, never changes them.

const IDS := ["first_win", "beat_june", "beat_walt", "beat_rosa", "three_kings", "ten_wins", "twentyfive_wins"]
const TITLES := {"first_win": "First win", "beat_june": "Beat June", "beat_walt": "Beat Walt", "beat_rosa": "Beat Rosa", "three_kings": "Three kings in one game", "ten_wins": "Ten wins", "twentyfive_wins": "Twenty-five wins"}


## Ids earned from wins per neighbour [June, Walt, Rosa] and the most kings crowned in one
## won game. Returned in IDS order.
static func earned(wins: Array, best_kings: int) -> Array:
	var total := 0
	for w in wins:
		total += int(w)
	var june := _won(wins, 0)
	var walt := _won(wins, 1)
	var rosa := _won(wins, 2)
	var got := {
		"first_win": total >= 1,
		"beat_june": june >= 1,
		"beat_walt": walt >= 1,
		"beat_rosa": rosa >= 1,
		"three_kings": best_kings >= 3,
		"ten_wins": total >= 10,
		"twentyfive_wins": total >= 25,
	}
	var out: Array = []
	for id in IDS:
		var ok: bool = got[id]
		if ok:
			out.append(id)
	return out


## Ids in `after` that are not in `before`, in `after` order.
static func newly(before: Array, after: Array) -> Array:
	var out: Array = []
	for id in after:
		if not before.has(id):
			out.append(id)
	return out


## Suggested neighbour for the next game: the next one up after a win against June or Walt,
## otherwise -1 (no suggestion).
static func next_neighbour(res: String, opponent: int) -> int:
	if res == "win" and opponent < 2:
		return opponent + 1
	return -1


static func _won(wins: Array, k: int) -> int:
	if k < wins.size():
		return int(wins[k])
	return 0
