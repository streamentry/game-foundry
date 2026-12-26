extends RefCounted
## Content of the "?" help sheet. sheets.gd opens it as a card and calls fill(): how to play in
## three drawn steps, a key for every mark the board can show, and the "Why?" sentence for the
## last hint. The art is drawn with the board's own disc views, so each icon matches the board.
## Static only; holds no state.

const P = preload("res://scripts/palette.gd")
const Look = preload("res://scripts/kit/skin.gd")
const DiscView = preload("res://scripts/disc.gd")
const T = preload("res://scripts/i18n.gd")

const STEP_ART := Vector2(96, 40)
const KEY_ART := Vector2(40, 40)
const SQUARE := 24.0
const STEPS := ["Tap a dotted square to place a disc.", "Discs you trap between yours turn over.", "No move? The game passes and says so."]
## Step 1 when "Show legal moves" is off: there is no dot to tap, so the step names the empty square.
const STEP_PLAIN := "Tap an empty square that traps their discs."
## Key rows: icon kind and the line beside it, which is also its spoken name. One row per mark.
const KEYS := [
	["dot", "Legal move: you can place a disc here"],
	["last", "Last move"],
	["hint", "Hint: a strong move"],
	["arrow", "Flip: a disc turns over this way"],
	["corner", "Corner: the strongest squares"],
	["pass", "Pass: the other side has no move"],
	["number", "Numbers: several moves in a row after a pass"],
	["pointer", "Pointer: this side is to move"],
	["ink", "Ink disc, which moves first"],
	["bone", "Bone disc"],
]


## The round "?" button in the header: 48 px, accessibility name "Help", pressing it calls `cb`.
static func help_button(parent: Node, f_bold: Font, cb: Callable) -> Button:
	var b := Button.new()
	b.name = "HelpButton"
	b.text = "?"
	b.accessibility_name = T.t("Help")
	b.custom_minimum_size = Vector2(48, 48)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var states := {"normal": Look.key(P.WALNUT_DEEP, 24, P.EDGE, 2),
		"hover": Look.key(Color("#34291F"), 24, P.EDGE, 2),
		"pressed": Look.key(Color("#1A1411"), 24, P.EDGE, 1),
		"disabled": Look.box(P.WALNUT, 24, P.EDGE, 1),
		"focus": Look.focus_ring(P.LAMP, 24), "ink": P.BONE, "ink_disabled": Color("#9C8F80")}
	Look.dress(b, states, f_bold, 22)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


## Fills `inner` (the scrolling body of the sheet) with the whole help content. `why` is the last
## hint's sentence; without one the sheet has no "Why?" part.
## With "Show legal moves" off (g.legal_dots false) the sheet names no dot: step 1 speaks of an
## empty square, its picture has no dot and the key has no dot row.
static func fill(inner: VBoxContainer, g: Control, why: String) -> void:
	var dots: bool = g.legal_dots
	if why != "":  # just after a hint, its reason is what "?" was tapped for
		_why(inner, g, why)
	Look.label(inner, T.t("How to play"), g.f_display, 30, P.BONE)
	for k in STEPS.size():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		inner.add_child(row)
		var art := _art(STEP_ART, T.t("Picture of step %d") % (k + 1))
		row.add_child(art)
		_step_pieces(art, k, dots)
		art.draw.connect(_draw_step.bind(art, k))
		Look.label(row, T.t(_step_line(k, dots)), g.f_ui, 17, P.BONE)
	_caps(inner, g, "On the board")
	for key in KEYS:
		if key[0] == "dot" and not dots:
			continue
		inner.add_child(_key_row(g, key))
	_caps(inner, g, "The rules in full")
	Look.label(inner, T.t(P.HOW_TO if dots else P.HOW_TO_PLAIN), g.f_ui, 17, P.BONE)

static func _step_line(k: int, dots: bool) -> String:
	return STEP_PLAIN if k == 0 and not dots else STEPS[k]

static func _why(inner: VBoxContainer, g: Control, text: String) -> void:
	_caps(inner, g, "Why?")
	Look.label(inner, text, g.f_ui, 18, P.BONE).name = "WhyLabel"

static func _caps(inner: VBoxContainer, g: Control, text: String) -> void:
	var l := Look.label(inner, T.t(text), g.f_ui_bold, 16, P.LAMP)
	l.uppercase = true


## A fixed-size, non-interactive art box. It keeps its height when its row grows.
static func _art(box: Vector2, art_name: String) -> Control:
	var c := Control.new()
	c.custom_minimum_size = box
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.accessibility_name = art_name
	c.layout_direction = Control.LAYOUT_DIRECTION_LTR  # pictures are never mirrored
	return c


## One key row: the icon, then its line. The row carries the line as its accessible name.
static func _key_row(g: Control, key: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.accessibility_name = T.t(key[1])
	var icon := _art(KEY_ART, T.t(key[1]))
	row.add_child(icon)
	_key_art(icon, String(key[0]))
	Look.label(row, T.t(key[1]), g.f_ui, 17, P.BONE)
	return row

static func _disc(parent: Control, rect: Rect2, value: int, legal: bool = false, last: bool = false,
		hint: bool = false, corner: Vector2 = Vector2.ZERO) -> DiscView:
	var d := DiscView.new()
	d.position = rect.position
	d.size = rect.size
	d.value = value
	d.set_marks(legal, last, hint)
	d.corner = corner
	parent.add_child(d)
	return d


## Step 1: a dotted cell to place into. Step 2 adds a trapped bone disc between two ink discs.
## Step 3 is the pass banner.
static func _step_pieces(art: Control, step: int, dots: bool = true) -> void:
	if step == 0:
		_disc(art, Rect2(4, 8, SQUARE, SQUARE), 0, dots)
		_disc(art, Rect2(36, 8, SQUARE, SQUARE), 1)
	elif step == 1:
		_disc(art, Rect2(4, 8, SQUARE, SQUARE), 1)
		_disc(art, Rect2(36, 8, SQUARE, SQUARE), -1)
		_disc(art, Rect2(68, 8, SQUARE, SQUARE), 1)

static func _draw_step(art: Control, step: int) -> void:
	if step == 1:
		art.draw_line(Vector2(30, 20), Vector2(34, 20), P.PERSIMMON, 2.0)
		art.draw_colored_polygon(PackedVector2Array([Vector2(35, 20), Vector2(30, 16), Vector2(30, 24)]), P.PERSIMMON)
	if step == 2:
		var r := Rect2(4, 8, 88, 24)
		art.draw_rect(r, P.WALNUT_DEEP)
		art.draw_rect(r, P.LAMP, false, 2.0)
		for k in 3:
			art.draw_line(Vector2(16 + k * 20, 20), Vector2(30 + k * 20, 20), P.SMOKE, 2.0)


## The key icons, drawn with the same disc and mark views the board uses.
static func _key_art(icon: Control, kind: String) -> void:
	var whole := Rect2(Vector2.ZERO, KEY_ART)
	match kind:
		"dot":
			_disc(icon, whole, 0, true)
		"last":
			_disc(icon, whole, 1, false, true)
		"hint":
			_disc(icon, whole, 0, false, false, true)
		"arrow":
			icon.draw.connect(_draw_arrow.bind(icon))
		"corner":
			_disc(icon, whole, 0, false, false, false, Vector2(1, 1))
		"pass":
			icon.draw.connect(_draw_pass.bind(icon))
		"number":
			_disc(icon, whole, 1).set_number(1)
		"pointer":
			icon.draw.connect(_draw_pointer.bind(icon))
			_disc(icon, Rect2(16, 8, 24, 24), 1)
		"ink":
			_disc(icon, whole, 1)
		"bone":
			_disc(icon, whole, -1)

static func _draw_arrow(icon: Control) -> void:
	icon.draw_line(Vector2(6, 20), Vector2(26, 20), P.PERSIMMON, 3.0)
	icon.draw_colored_polygon(PackedVector2Array([Vector2(34, 20), Vector2(24, 13), Vector2(24, 27)]), P.PERSIMMON)

static func _draw_pointer(icon: Control) -> void:
	icon.draw_colored_polygon(PackedVector2Array([Vector2(2, 14), Vector2(12, 20), Vector2(2, 26)]), P.LAMP)

static func _draw_pass(icon: Control) -> void:
	var r := Rect2(2, 10, 36, 20)
	icon.draw_rect(r, P.WALNUT_DEEP)
	icon.draw_rect(r, P.LAMP, false, 2.0)
	icon.draw_line(Vector2(8, 20), Vector2(30, 20), P.BONE, 2.0)
