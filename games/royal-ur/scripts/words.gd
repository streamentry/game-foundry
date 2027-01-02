extends RefCounted
## Every sentence that is made from game facts: the names of the sides and of the computer
## players, what a throw or a move did, and why the hint points at a piece. Each sentence says
## only what the engine reports. "Best move" is never claimed.

const I18n = preload("res://scripts/i18n.gd")


## Sentences put side by side. Chinese and Japanese end each with their own full stop and
## put no space after it.
static func join(parts: PackedStringArray) -> String:
	var locale := TranslationServer.get_locale()
	return ("" if locale.begins_with("zh") or locale.begins_with("ja") else " ").join(parts)


## Side 0 is the person against the computer; with two people the sides are Ivory and Stone.
static func side_name(side: int, level: int) -> String:
	if level >= 0:
		return I18n.t("You") if side == 0 else I18n.t("Computer")
	return I18n.t("Ivory") if side == 0 else I18n.t("Stone")


static func is_you(side: int, level: int) -> bool:
	return level >= 0 and side == 0


static func level_name(level: int) -> String:
	match level:
		0:
			return I18n.t("Easy")
		1:
			return I18n.t("Steady")
		2:
			return I18n.t("Sharp")
	return I18n.t("Two people")


static func your_throw(side: int, level: int) -> String:
	if is_you(side, level):
		return I18n.t("Your throw.")
	return I18n.t("%s to throw.") % side_name(side, level)


static func threw(side: int, level: int, value: int) -> String:
	if is_you(side, level):
		return I18n.t("You threw %d.") % value
	return I18n.t("%s threw %d.") % [side_name(side, level), value]


static func no_move(side: int, level: int, value: int) -> String:
	if is_you(side, level):
		return I18n.t("You threw %d: no move.") % value
	return I18n.t("%s threw %d: no move.") % [side_name(side, level), value]


## What the last move did, from its events: capture first, then rosette, then home.
static func news(events: Array, level: int) -> String:
	var said := PackedStringArray()
	var side := -1
	var captured := false
	var rosette := false
	var off := false
	var moved := false
	for e: Dictionary in events:
		side = int(e.get("side", side))
		match str(e.get("type")):
			"capture":
				captured = true
			"rosette":
				rosette = true
			"off":
				off = true
				moved = true
			"move", "enter":
				moved = true
	if side < 0 or not moved:
		return ""
	var you := is_you(side, level)
	var who := side_name(side, level)
	if captured:
		said.append(I18n.t("You sent a piece back.") if you else I18n.t("%s sent a piece back.") % who)
	if off:
		said.append(I18n.t("You brought a piece home.") if you else I18n.t("%s brought a piece home.") % who)
	if rosette:
		said.append(I18n.t("Rosette: you throw again.") if you else I18n.t("Rosette: %s throws again.") % who)
	if said.is_empty() and not you and level >= 0:
		said.append(I18n.t("%s moved.") % who)
	return join(said)


## The hint's reason in one sentence; "" for a reason the engine did not give.
static func reason(hint: Dictionary) -> String:
	var args: Dictionary = hint.get("reason_args", {})
	match str(hint.get("reason_key", "")):
		"off":
			return I18n.t("This takes a piece off the board.")
		"capture":
			return I18n.t("This sends a rival piece back to the start.")
		"rosette":
			return I18n.t("This lands on a rosette, so you throw again.")
		"escape":
			return I18n.t("The chance of this piece being hit falls from %d in 16 to %d in 16.") % [int(args.get("before", 0)), int(args.get("after", 0))]
		"safe":
			return I18n.t("This lands where the next throw cannot hit it.")
		"forward":
			return I18n.t("This moves a piece forward.")
	return ""
