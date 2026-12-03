extends RefCounted
## Save file I/O and validation for Yatzy Veranda. Every loaded field is checked; a
## corrupt or old save yields {} so the game starts fresh. Rules: rules.gd.

const R = preload("res://scripts/rules.gd")
const P = preload("res://scripts/palette.gd")

static func read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() > 65536:
		return {}
	var v: Variant = JSON.parse_string(f.get_as_text())
	if not (v is Dictionary and v.get("version") == 1 and v.get("state") is Dictionary):
		return {}
	return v["state"]


static func write(path: String, v: Dictionary) -> bool:
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("Save failed: %s" % FileAccess.get_open_error())
		return false
	f.store_string(JSON.stringify({"version": 1, "state": v}))
	f.flush()
	f.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(path + ".tmp"), ProjectSettings.globalize_path(path)) == OK


## Validates a loaded state. Returns {} when an essential field is wrong, so the
## game starts fresh; optional fields fall back to their defaults.
static func parse_state(s: Dictionary) -> Dictionary:
	var st := int_of(s.get("style"), 0, 1)
	var md := int_of(s.get("mode"), 0, 2)
	var tn := int_of(s.get("turn"), 0, 1)
	var rn := int_of(s.get("round"), 0, 100000)
	var hd := int_of(s.get("held"), 0, 31)
	var rl := int_of(s.get("rolls"), 0, 3)
	if st < 0 or md < 0 or tn < 0 or rn < 0 or hd < 0 or rl < 0:
		return {}
	var card_list: Variant = s.get("cards")
	if not card_list is Array or card_list.size() != 2:
		return {}
	var cards_out: Array = []
	for c in card_list:
		var card: Variant = int_card(c, st)
		if card == null:
			return {}
		cards_out.append(card)
	var dice_out: Variant = int_dice(s.get("dice"))
	if dice_out == null or (dice_out.is_empty() and (hd != 0 or rl != 0)) or (not dice_out.is_empty() and rl < 1):
		return {}
	var out := {"style": st, "mode": md, "cards": cards_out, "turn": tn, "round": rn, "dice": dice_out,
		"held": hd, "rolls": rl}
	var last: Variant = int_dice(s.get("last_dice"))
	out["last_dice"] = last if last != null else []
	out["names"] = clean_names(s.get("names"))
	out["undo"] = clean_undo(s.get("undo"), st)
	out["best"] = [maxi(int_of(_at(s.get("best"), 0), 0, 100000), 0), maxi(int_of(_at(s.get("best"), 1), 0, 100000), 0)]
	out["games"] = maxi(int_of(s.get("games"), 0, 100000), 0)
	out["wins"] = maxi(int_of(s.get("wins"), 0, 100000), 0)
	out["losses"] = maxi(int_of(s.get("losses"), 0, 100000), 0)
	out["coach"] = clampi(int_of(s.get("coach"), 0, P.COACH.size()), 0, P.COACH.size())
	out["reduced_motion"] = s.get("reduced_motion") == true
	return out


static func int_of(v: Variant, lo: int, hi: int) -> int:
	if (v is int or v is float) and v == int(v) and v >= lo and v <= hi:
		return int(v)
	return -1


static func _at(v: Variant, i: int) -> Variant:
	return v[i] if v is Array and v.size() > i else null


## A card with integer values for this style, or null when it is not valid.
static func int_card(c: Variant, st: int) -> Variant:
	if not c is Dictionary:
		return null
	var out := {}
	for k in c:
		var v: Variant = int_of(c[k], 0, 100000)
		if v < 0:
			return null
		out[k] = v
	return out if R.valid_card(st, out) else null


static func int_dice(v: Variant) -> Variant:
	if not v is Array:
		return null
	var out: Array = []
	for x in v:
		var n := int_of(x, 1, 6)
		if n < 0:
			return null
		out.append(n)
	return out if R.valid_dice(out) else null


static func clean_names(v: Variant) -> Array:
	var out: Array = ["You", P.MAREN_NAME]
	if v is Array and v.size() == 2:
		for i in range(2):
			if v[i] is String and not String(v[i]).strip_edges().is_empty():
				out[i] = String(v[i]).strip_edges().left(P.MAX_NAME)
	return out


## An undo snapshot must be complete and valid; anything else is dropped.
static func clean_undo(v: Variant, st: int) -> Dictionary:
	if not v is Dictionary or v.is_empty():
		return {}
	var p := int_of(v.get("player"), 0, 1)
	var card: Variant = int_card(v.get("card"), st)
	var dice: Variant = int_dice(v.get("dice"))
	var held_mask := int_of(v.get("held"), 0, 31)
	var rl := int_of(v.get("rolls"), 1, 3)
	var rn := int_of(v.get("round"), 0, 100000)
	if p < 0 or card == null or dice == null or dice.is_empty() or held_mask < 0 or rl < 0 or rn < 0:
		return {}
	return {"player": p, "card": card, "dice": dice, "held": held_mask, "rolls": rl, "round": rn}


