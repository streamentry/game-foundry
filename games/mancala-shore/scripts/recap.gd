extends RefCounted
## Recap helpers for Mancala Shore: the result card line about your best capture and
## extra turns, the next neighbour after a win, and the record line in the Menu.
## Pure static functions; main.gd and sheets.gd call them.


static func recap_line(best_capture: int, extra_turns: int) -> String:
	if best_capture <= 0 and extra_turns <= 0:
		return "No captures or extra turns this time."
	return "Your best capture: %d · Extra turns: %d" % [best_capture, extra_turns]


## The neighbour to offer next: the one after the opponent when you won and there is one.
static func next_neighbour(opponent: int, winner: int) -> int:
	if winner == 0 and opponent < 2:
		return opponent + 1
	return -1


static func record_line(name: String, w: int, l: int, d: int, margin: int) -> String:
	var best := ""
	if margin > 0:
		best = ", biggest win by %d" % margin
	return "Your record vs %s: %s%s." % [name, record_summary(w, l, d), best]


static func record_summary(w: int, l: int, d: int) -> String:
	return "%d %s, %d %s, %d %s" % [w, "win" if w == 1 else "wins", l, "loss" if l == 1 else "losses", d, "draw" if d == 1 else "draws"]
