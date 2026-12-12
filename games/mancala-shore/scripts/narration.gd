extends RefCounted
## Player-visible sentences for the narration line: what was sown, captured, landed on
## and hinted. Static and pure. main.gd passes the opponent's name in, so this file never
## reads game state.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")

## Must match SWEEP_CAPTURE in main.gd.
const SWEEP_CAPTURE := 6
## Must match HINT_LEVEL in main.gd.
const HINT_LEVEL := 2


static func narrate_you(r: Dictionary, p: int, opp_name: String) -> String:
	var parts := PackedStringArray()
	var c := int(r["captured"])
	if c > 0:
		parts.append("You captured %d." % c)
		if c >= SWEEP_CAPTURE:
			parts.append("The tide turns.")
	else:
		parts.append("You sowed from pit %d." % (p + 1))
	if bool(r["extra_turn"]):
		parts.append("Again — your last stone reached your store.")
	else:
		parts.append("%s's turn." % opp_name)
	return " ".join(parts)


static func narrate_them(r: Dictionary, p: int, opp_name: String) -> String:
	var parts := PackedStringArray()
	var c := int(r["captured"])
	if c > 0:
		parts.append("%s captured %d." % [opp_name, c])
		if c >= SWEEP_CAPTURE:
			parts.append("The tide turns.")
	else:
		parts.append("%s sowed from pit %d." % [opp_name, p - 6])
	if bool(r["extra_turn"]):
		parts.append("%s goes again." % opp_name)
	else:
		parts.append("Your turn.")
	return " ".join(parts)


## The line shown while a pit is previewed, before the player taps again to sow.
static func landing_text(r: Dictionary, opp_name: String) -> String:
	var last := int(r["last"])
	if bool(r["extra_turn"]):
		return "Lands in your store. You go again. Tap again to sow."
	if int(r["captured"]) > 0:
		return "Lands in an empty pit and captures %d. Tap again to sow." % int(r["captured"])
	if last >= 7:
		return "Lands on %s's side. Tap again to sow." % opp_name
	return "Lands in pit %d. Tap again to sow." % (last + 1)


## One calm sentence on why the hinted pit is good. Reads board and pit only.
static func hint_reason(b: Array, pit: int, opp_name: String) -> String:
	var name: String = AI.NAMES[HINT_LEVEL]
	var r: Dictionary = R.sow(b, 0, pit)
	var head := "%s would sow from pit %d: " % [name, pit + 1]
	var last := int(r["last"])
	if last < 0:
		return head.trim_suffix(": ") + "."
	if bool(r["extra_turn"]):
		return head + "the last stone reaches your store, so you go again."
	if int(r["captured"]) > 0:
		return head + "the last stone lands in an empty pit and captures %d." % int(r["captured"])
	if last >= 7:
		return head + "its last stone lands on %s's side." % opp_name
	return head + "it keeps your stones moving toward your store."


## Two-player sentences. `mover` and `other` are the players' names ("Player 1",
## "Player 2"); `side` is the mover's side, so pit numbers count from that player's row.
static func pit_number(p: int, side: int) -> int:
	return p + 1 if side == 0 else p - 6


static func narrate_side(r: Dictionary, p: int, mover: String, other: String, side: int) -> String:
	var parts := PackedStringArray()
	var c := int(r["captured"])
	if c > 0:
		parts.append("%s captured %d." % [mover, c])
		if c >= SWEEP_CAPTURE:
			parts.append("The tide turns.")
	else:
		parts.append("%s sowed from pit %d." % [mover, pit_number(p, side)])
	if bool(r["extra_turn"]):
		parts.append("%s goes again." % mover)
	else:
		parts.append("%s's turn." % other)
	return " ".join(parts)


static func landing_text_side(r: Dictionary, side: int, mover: String, other: String) -> String:
	var last := int(r["last"])
	if bool(r["extra_turn"]):
		return "Lands in %s's store. %s goes again. Tap again to sow." % [mover, mover]
	if int(r["captured"]) > 0:
		return "Lands in an empty pit and captures %d. Tap again to sow." % int(r["captured"])
	if R.owns(1 - side, last):
		return "Lands on %s's side. Tap again to sow." % other
	return "Lands in pit %d. Tap again to sow." % pit_number(last, side)


## Two-player hint sentence for `side`'s best pit, spoken to the player to move.
## Pure: reads board, side and pit only.
static func hint_reason_side(b: Array, pit: int, side: int, mover: String, other: String) -> String:
	var r: Dictionary = R.sow(b, side, pit)
	var head := "%s, try pit %d: " % [mover, pit_number(pit, side)]
	var last := int(r["last"])
	if last < 0:
		return head.trim_suffix(": ") + "."
	if bool(r["extra_turn"]):
		return head + "the last stone reaches your store, so you go again."
	if int(r["captured"]) > 0:
		return head + "the last stone lands in an empty pit and captures %d." % int(r["captured"])
	if R.owns(1 - side, last):
		return head + "its last stone lands on %s's side." % other
	return head + "it keeps your stones moving toward your store."
