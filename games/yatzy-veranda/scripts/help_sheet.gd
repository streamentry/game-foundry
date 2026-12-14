extends RefCounted
## Content of the "?" help sheet. sheets.gd opens it as a bottom sheet and calls fill():
## how to play in three drawn steps, a key for every mark the card and tray can show, and
## "Why?" for the underlined box. The art uses the game's own die face and number fonts, so
## each icon matches what the play screen shows. Static only; holds no state.

const P = preload("res://scripts/palette.gd")
const Look = preload("res://scripts/kit/skin.gd")
const DieFace = preload("res://scripts/kit/die_face.gd")

const NO_WHY := "Roll the dice and the box that scores most is underlined."
const STEPS := ["Roll up to three times.", "Tap dice to keep them.", "Tap a box to score."]
## Key rows: icon kind, accessible icon name, and the line beside it.
const KEYS := [
	["kept", "Kept die icon", "Kept: stays when you roll"],
	["preview", "Grey italic number icon", "Grey number: what this box would score now"],
	["best", "Underlined number icon", "Underlined: the most points right now"],
	["scored", "Bold number icon", "Bold number: scored"],
	["zero", "Dash icon", "Bold 0 with a dash: scored zero"],
]
const DIE_PX := 40
const KEY_ART := Vector2(56, 44)


static func fill(inner: VBoxContainer, g: Control, why: String) -> void:
	Look.label(inner, "How to play", g.f_display, 28, P.TERRACOTTA)
	for k in STEPS.size():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		inner.add_child(row)
		var art := HBoxContainer.new()
		art.custom_minimum_size = Vector2(96, 44)
		art.add_theme_constant_override("separation", 4)
		art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.accessibility_name = "Step %d illustration" % (k + 1)
		row.add_child(art)
		_step_art(art, g, k)
		Look.label(row, STEPS[k], g.f_ui, 17, P.INK)
	_caps(inner, g, "On the play screen")
	for key in KEYS:
		inner.add_child(_key_row(g, key))
	_caps(inner, g, "Why?")
	var line := Look.label(inner, why if why != "" else NO_WHY, g.f_ui, 17, P.INK)
	line.name = "WhyLabel"


static func _caps(inner: VBoxContainer, g: Control, text: String) -> void:
	var l := Look.label(inner, text, g.f_ui_bold, 16, P.PENCIL)
	l.uppercase = true


static func _die(parent: Control, value: int, held: bool) -> DieFace:
	var d := DieFace.new()
	d.setup(value, {"face": P.IVORY, "pip": P.INK, "edge": P.DIE_EDGE, "held_ring": P.TERRACOTTA,
		"scoring": P.SUN, "radius": 9})
	d.custom_minimum_size = Vector2(DIE_PX, DIE_PX)
	d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	d.disabled = true
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.focus_mode = Control.FOCUS_NONE
	d.held = held
	d.accessibility_name = "Die icon"
	parent.add_child(d)
	return d


static func _step_art(art: HBoxContainer, g: Control, step: int) -> void:
	match step:
		0:
			_die(art, 5, false)
			_die(art, 2, false)
		1:
			_die(art, 6, true)
			_die(art, 3, false)
		2:
			var chip := PanelContainer.new()
			chip.add_theme_stylebox_override("panel", Look.box(P.CARD, 8, Color(0.31, 0.2, 0.1, 0.3), 1,
				Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(8, 2, 8, 2)))
			chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			art.add_child(chip)
			_number(chip, g, "preview", "+25")


## A number in the style the card gives it: preview (grey italic), best (preview plus the
## terracotta underline), scored (bold ink) or zero (scored plus the dash).
static func _number(parent: Control, g: Control, kind: String, text: String) -> void:
	var holder := VBoxContainer.new()
	holder.add_theme_constant_override("separation", 0)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(holder)
	var preview: bool = kind == "preview" or kind == "best"
	var f: Font = g.card_view.f_preview if preview else g.f_num
	var l := Look.label(holder, text, f, 20, P.PENCIL if preview else P.INK, HORIZONTAL_ALIGNMENT_CENTER, false)
	l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if kind == "best" or kind == "zero":
		var bar := ColorRect.new()
		bar.color = P.TERRACOTTA if kind == "best" else P.INK
		bar.custom_minimum_size = Vector2(28 if kind == "zero" else 44, 3 if kind == "best" else 2)
		bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(bar)


static func _key_row(g: Control, key: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.accessibility_name = String(key[2])
	var icon := CenterContainer.new()
	icon.custom_minimum_size = KEY_ART
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.accessibility_name = String(key[1])
	row.add_child(icon)
	match String(key[0]):
		"kept":
			_die(icon, 4, true)
		"preview":
			_number(icon, g, "preview", "+12")
		"best":
			_number(icon, g, "best", "+25")
		"scored":
			_number(icon, g, "scored", "18")
		"zero":
			_number(icon, g, "zero", "0")
	Look.label(row, String(key[2]), g.f_ui, 17, P.INK)
	return row
