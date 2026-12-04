extends RefCounted
## Presentation rules for tiles. Turns a tile dictionary plus the tell setting
## into the look the view draws. Pure data, so tests can check tells without a scene.
## Every tell uses at least two non-color cues (tilt and extra stroke marks);
## the hue shift is a third, supporting cue. Glyphs are ASCII, so no system font
## fallback is needed. A Slop's accessible label matches a real tile's label
## unless the tell is Labeled, so a screen reader cannot find the fake.
const Rules = preload("res://scripts/rules.gd")

const TELLS: Array = ["subtle", "clear", "labeled"]
const GLYPHS: Array = ["/", "=", "~", "#", "*", "&", "@"]
const REAL_FILLS: Array = ["#FFFDF7", "#FFF4D2", "#FFEAAE", "#FFDD85", "#F9CC66", "#F0B94A", "#E2A032"]
const SLOT_FILL: String = "#DDD3BF"
const OUTLINE: String = "#6B5E4F"
const INK: String = "#23211D"
const SLOP_FILL_SUBTLE: String = "#F3F7E8"
const SLOP_FILL_CLEAR: String = "#E4F1CC"
const BAIT_FILL: String = "#E7E0D5"
const BLOAT_FILL: String = "#E2DDEF"
const EMPTY_LABEL: String = "empty"


## The look for one tile. High contrast swaps every outline for solid ink, 3 px
## wide, and widens the Slop tell strokes to 3 px. Off, the look is unchanged.
static func describe(tile: Variant, tell: String, high_contrast: bool = false) -> Dictionary:
	var look: Dictionary = _describe_plain(tile, tell)
	if high_contrast:
		look["outline"] = Color(INK)
		look["outline_width"] = 3
		look["stroke_width"] = 3.0
	return look


static func _describe_plain(tile: Variant, tell: String) -> Dictionary:
	if typeof(tile) != TYPE_DICTIONARY:
		return _look("empty", "", "", 0, SLOT_FILL, EMPTY_LABEL)
	var t: Dictionary = tile
	var tier: int = int(t["tier"])
	var kind: String = t["kind"]
	match kind:
		"real":
			var label: String = "%s, tier %d" % [Rules.real_name(tier), tier]
			return _look("real", Rules.real_name(tier), GLYPHS[tier - 1], tier, _real_fill(tier), label)
		"slop":
			# A Slop shows its mimic tier and name, just like a real tile.
			var fake: Dictionary = _look("slop", Rules.real_name(tier), GLYPHS[tier - 1], tier,
				SLOP_FILL_SUBTLE, "%s, tier %d" % [Rules.real_name(tier), tier])
			return _apply_tell(fake, tell)
		"bait":
			return _look("bait", "BAIT", "!", tier, BAIT_FILL,
				"Engagement bait, tier %d. Does not move or merge." % tier)
		_:
			return _look("bloat", "BLOAT", "%", tier, BLOAT_FILL,
				"Bloat, tier %d. Slides but never merges." % tier)


static func tell_index(tell: String) -> int:
	return maxi(TELLS.find(tell), 0)


static func _real_fill(tier: int) -> String:
	return REAL_FILLS[clampi(tier, 1, Rules.MAX_REAL_TIER) - 1]


static func _look(kind: String, name: String, glyph: String, tier: int, fill: String, label: String) -> Dictionary:
	return {
		"kind": kind,
		"name": name,
		"glyph": glyph,
		"tier": tier,
		"fill": Color(fill),
		"outline": Color(OUTLINE),
		"outline_width": 1 if kind == "empty" else 2,
		"ink": Color(INK),
		"tilt": 0.0,
		"offset": Vector2.ZERO,
		"strokes": 0,
		"stroke_width": 2.0,
		"badge": "",
		"label": label,
	}


## Subtle is the default. Clear makes the tilt, offset, extra strokes and hue shift
## stronger. Labeled keeps the subtle cues and adds an "AI?" badge.
static func _apply_tell(look: Dictionary, tell: String) -> Dictionary:
	if tell == "clear":
		look["tilt"] = 0.12
		look["offset"] = Vector2(2.0, -2.0)
		look["strokes"] = 3
		look["fill"] = Color(SLOP_FILL_CLEAR)
	else:
		look["tilt"] = 0.05
		look["offset"] = Vector2(1.0, -1.0)
		look["strokes"] = 1
	if tell == "labeled":
		look["badge"] = "AI?"
		# Only the Labeled setting may reveal a fake to a screen reader.
		look["label"] = str(look["label"]) + ", marked AI?"
	return look
