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
