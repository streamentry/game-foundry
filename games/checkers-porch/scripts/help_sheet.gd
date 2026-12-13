extends RefCounted
## Content of the "?" help sheet. sheets.gd opens it as a sheet card and calls fill(): how
## to play in three drawn steps, a key for every mark the board can show, and the "Why?"
## sentence for the last hint. The art is drawn with the board's own piece and mark views,
## so each icon matches what the board shows. Static only; holds no state.

const P = preload("res://scripts/palette.gd")
const Look = preload("res://scripts/kit/skin.gd")
const PieceView = preload("res://scripts/piece.gd")
const MarksView = preload("res://scripts/marks.gd")

const NO_HINT := "No hint used in this game yet."
const STEP_ART := Vector2(72, 40)
const KEY_ART := Vector2(40, 40)
const SQUARE := 20.0
const SQUARE_Y := 10.0
const SQUARE_X := [0.0, 26.0, 52.0]
const STEPS := ["Tap a ringed piece.", "Tap a dotted square to move.", "If you can jump, you must."]
## Key rows: icon kind, accessible icon name, and the line beside it.
const KEYS := [
	["ring", "Ring icon", "Can move"],
	["dot", "Dot icon", "Move here"],
	["selected", "Selected piece icon", "Selected piece"],
	["last", "Last move icon", "Last move"],
	["hint", "Hint arrow icon", "Hint"],
	["risk", "Notch icon", "Could be jumped"],
	["taken", "Cross icon", "Just taken"],
	["king", "Crown icon", "King: moves any diagonal"],
]


## Fills `inner` (the scrolling body of the sheet) with the whole help content. `why` is the
## last hint's sentence; an empty string shows the no-hint line.
static func fill(inner: VBoxContainer, g: Control, why: String) -> void:
	Look.label(inner, "How to play", g.f_display, 30, P.IVORY)
	for k in STEPS.size():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		inner.add_child(row)
		var art := _art(STEP_ART, "Step %d illustration" % (k + 1))
		row.add_child(art)
		_add_step_pieces(art, k)
		art.draw.connect(_draw_step.bind(art, k))
		Look.label(row, STEPS[k], g.f_ui, 17, P.IVORY)
	_caps(inner, g, "On the board")
	for key in KEYS:
		inner.add_child(_key_row(g, key))
	_caps(inner, g, "Why?")
	var line := Look.label(inner, why if why != "" else NO_HINT, g.f_ui, 17, P.IVORY)
	line.name = "WhyLabel"


static func _caps(inner: VBoxContainer, g: Control, text: String) -> void:
	var l := Look.label(inner, text, g.f_ui_bold, 16, P.LANTERN)
	l.uppercase = true


## A fixed-size, non-interactive art box. It keeps its height when its row grows.
static func _art(box: Vector2, art_name: String) -> Control:
	var c := Control.new()
	c.custom_minimum_size = box
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.accessibility_name = art_name
	return c


## One key row: the icon, then its line. The row carries the line as its accessible name.
static func _key_row(g: Control, key: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.accessibility_name = String(key[2])
	var icon := _art(KEY_ART, String(key[1]))
	row.add_child(icon)
	_add_key_art(icon, String(key[0]))
	Look.label(row, String(key[2]), g.f_ui, 17, P.IVORY)
	return row


## Step 1 is a ringed man beside a light piece. Steps 2 and 3 add the dotted square the man
## moves to. Pieces are the board's own PieceView, so the rings and dots match the board.
static func _add_step_pieces(art: Control, step: int) -> void:
	_piece(art, _square(0), 1, step == 0)
	_piece(art, _square(1), -1)
	if step >= 1:
		_piece(art, _square(2), 0, false, false, true)


static func _square(col: int) -> Rect2:
	return Rect2(SQUARE_X[col], SQUARE_Y, SQUARE, SQUARE)


static func _piece(parent: Control, rect: Rect2, value: int, ringed: bool = false,
		selected: bool = false, dest: bool = false, risk: bool = false) -> PieceView:
	var p := PieceView.new()
	p.position = rect.position
	p.size = rect.size
	p.set_state(value, selected, ringed, dest)
	p.set_risk(risk)
	parent.add_child(p)
	return p


## Draws the dark squares and, on step 3, the arc that shows the jump over the light piece.
static func _draw_step(art: Control, step: int) -> void:
	for col in SQUARE_X.size():
		art.draw_rect(_square(col), P.BOARD_DARK)
	if step == 2:
		var pts := PackedVector2Array([Vector2(10, 7), Vector2(36, 1.5), Vector2(58, 6)])
		art.draw_polyline(pts, P.BRASS, 2.5, true)
		art.draw_colored_polygon(PackedVector2Array([Vector2(62, 10), Vector2(53, 4), Vector2(55, 11)]), P.BRASS)


## The key icons, drawn with the same piece and mark views the board uses.
static func _add_key_art(icon: Control, kind: String) -> void:
	var whole := Rect2(Vector2.ZERO, KEY_ART)
	match kind:
		"ring":
			_piece(icon, whole, 1, true)
		"dot":
			_piece(icon, whole, 0, false, false, true)
		"selected":
			_piece(icon, whole, 1, false, true)
		"last":
			_marks(icon, PackedVector2Array([Vector2(6, 20), Vector2(34, 20)]), PackedVector2Array(), PackedVector2Array(), 0.0)
		"hint":
			_marks(icon, PackedVector2Array(), PackedVector2Array([Vector2(6, 32), Vector2(32, 10)]), PackedVector2Array(), 0.0)
		"risk":
			_piece(icon, whole, 1, false, false, false, true)
		"taken":
			_marks(icon, PackedVector2Array(), PackedVector2Array(), PackedVector2Array([Vector2(20, 20)]), 11.0)
		"king":
			_piece(icon, whole, 2)


static func _marks(parent: Control, last: PackedVector2Array, hint: PackedVector2Array,
		taken: PackedVector2Array, radius: float) -> void:
	var m := MarksView.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if radius > 0.0:
		m.radius = radius
	m.set_marks(last, hint, taken)
	parent.add_child(m)
