extends RefCounted
## Plain-language notes for what one move changed on the board. Pure: it compares
## a before and an after board dictionary and never mutates either of them.
## Each event is {"kind": String, "text": String}, most important first.

const Codes = preload("res://scripts/codes.gd")
const Giants = preload("res://scripts/giants.gd")


## Events for the move that turned before into after. Empty for a quiet move.
static func describe(before: Dictionary, after: Dictionary) -> Array:
	var had_player: bool = Giants.player_index(before) >= 0
	var has_player: bool = Giants.player_index(after) >= 0
	var power_before: int = _player_power(before)
	var power_after: int = _player_power(after)
	var defeated: int = int(after["wild_defeated"]) - int(before["wild_defeated"])
	var wild_arrived: int = _wild_count(after) - _wild_count(before) + defeated
	var hatch: bool = not had_player and has_player
	var fight_won: bool = defeated > 0
	var power_up: bool = had_player and has_player and defeated == 0 and power_after > power_before
	var rubble_before: int = _count_code(before["cells"], Codes.RUBBLE)
	var rubble_after: int = _count_code(after["cells"], Codes.RUBBLE)
	var score_gain: int = int(after["score"]) - int(before["score"])
	var first_skyscraper: bool = _max_tier(before["cells"]) < Codes.MAX_TIER \
		and _max_tier(after["cells"]) == Codes.MAX_TIER \
		and not hatch
	var rubble_cleared: bool = rubble_after < rubble_before \
		and score_gain >= Codes.RUBBLE_VANISH_SCORE \
		and not hatch and not power_up and not fight_won

	var out: Array = []
	if hatch:
		out.append(_event("hatch", "Your Giant hatched. Power %d." % power_after))
	if fight_won:
		if has_player:
			out.append(_event("fight_won", "Your Giant won the fight. Power %d." % power_after))
		else:
			out.append(_event("fight_won", "A Wild Giant was defeated."))
	if had_player and not has_player:
		out.append(_event("giant_fell", "Your Giant fell. Keep building, two Skyscrapers hatch a new one."))
	if wild_arrived > 0:
		out.append(_event("wild_arrived", "A Wild Giant arrived. Power %d." % _last_wild_power(after)))
	if power_up:
		out.append(_event("power_up", "Your Giant crushed a Skyscraper. Power %d." % power_after))
	if first_skyscraper:
		out.append(_event("first_skyscraper", "A Skyscraper rises. Merge two to hatch your Giant."))
	if rubble_cleared:
		out.append(_event("rubble_cleared", "Rubble cleared. Plus %d points." % Codes.RUBBLE_VANISH_SCORE))
	return out


## The first event's text, or "" when the move was quiet.
static func headline(events: Array) -> String:
	if events.is_empty():
		return ""
	return str((events[0] as Dictionary)["text"])


static func _event(kind: String, text: String) -> Dictionary:
	return {"kind": kind, "text": text}


static func _player_power(st: Dictionary) -> int:
	var k: int = Giants.player_index(st)
	if k < 0:
		return 0
	return int((st["giants"] as Array)[k]["power"])


static func _wild_count(st: Dictionary) -> int:
	var n: int = 0
	for g: Dictionary in st["giants"]:
		if bool(g["wild"]):
			n += 1
	return n


## Power of the newest (last listed) Wild Giant, or 0 when there is none.
static func _last_wild_power(st: Dictionary) -> int:
	var power: int = 0
	for g: Dictionary in st["giants"]:
		if bool(g["wild"]):
			power = int(g["power"])
	return power


static func _count_code(cells: Array, code: int) -> int:
	var n: int = 0
	for v in cells:
		if int(v) == code:
			n += 1
	return n


## Highest building tier on the board, or 0 when there are no buildings.
static func _max_tier(cells: Array) -> int:
	var best: int = 0
	for v in cells:
		var code: int = int(v)
		if Codes.is_building(code) and code > best:
			best = code
	return best
