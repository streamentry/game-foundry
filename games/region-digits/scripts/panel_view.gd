extends Control
## Draws the panel as a marquetry board: one veneer for each piece, grain turned from piece to piece,
## dark joints between them. Raw wood is pale; a finished piece is polished, with a gleam passing over
## it once. One clear button lies on each square for touch, keyboard and screen readers.

const Palette = preload("res://scripts/palette.gd")
const Signs = preload("res://scripts/signs.gd")
const Look = preload("res://scripts/kit/skin.gd")
const VENEERS := preload("res://assets/veneers.jpg")
const TILE := 512.0
const GRAIN := 92.0  # picture pixels for one square
const BIGGEST := 104.0
const RIM := 7.0
const POLISH_TIME := 0.7

signal pressed(cell: int)

var panel: Dictionary = {}
var squares: Array[Button] = []
var still := false
var font: Font
var values: Array = []
var notes: Array = []
var chosen := -1
var framed := -1  # the square a hint is about
var proof: Array = []  # the steps of the hint's proof, see bench.gd
var filled: Array = []  # digits on the panel that belong to it
var ghost := 0  # the digit a hint names
var bad: Array = []
var shine: Array = []  # 0 raw, 1 polished, for each piece
var gleam: Array = []  # where the passing light is, 0 to 1, for each piece
var _tweens := {}  # one for each piece
var _side := 0.0
var _origin := Vector2.ZERO


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_lay_out)


func build(the_panel: Dictionary) -> void:
	settle()
	panel = the_panel
	for s in squares:
		remove_child(s)
		s.queue_free()
	squares.clear()
	shine.resize(panel["pieces"].size())
	shine.fill(0.0)
	gleam.resize(shine.size())
	gleam.fill(-1.0)
	for i in panel["regions"].size():
		var b := Button.new()
		b.focus_mode = Control.FOCUS_ALL
		for state in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
			b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		b.add_theme_stylebox_override("focus", Look.box(Color(0, 0, 0, 0), 4, Palette.INK, 2))
		b.pressed.connect(func() -> void: pressed.emit(i))
		add_child(b)
		squares.append(b)
	_lay_out()


func _lay_out() -> void:
	if panel.is_empty():
		return
	var w := int(panel["w"])
	var h := int(panel["h"])
	_side = minf(floorf(minf((size.x - 2 * RIM) / w, (size.y - 2 * RIM) / h)), BIGGEST)
	_origin = ((size - Vector2(w, h) * _side) / 2.0).floor()
	for i in squares.size():
		squares[i].position = spot(i)
		squares[i].size = Vector2(_side, _side)
	queue_redraw()


func side() -> float:
	return _side


func spot(i: int) -> Vector2:
	return _origin + Vector2(i % int(panel["w"]), i / int(panel["w"])) * _side


func middle(i: int) -> Vector2:
	return spot(i) + Vector2(_side, _side) / 2.0


## Pieces finished since the last call get their polish; the rest go to their state at once.
func polish(now: Array, animate: bool) -> void:
	for r in now.size():
		var goal := 1.0 if now[r] else 0.0
		if goal > 0.5 and shine[r] < 0.5 and animate and not still:
			_gleam(r, 0.0)
		elif goal < 0.5 or not animate or still:
			_stop(r)
			shine[r] = goal
			gleam[r] = -1.0
	queue_redraw()


## The light passes over the whole finished panel, piece after piece.
func celebrate() -> void:
	if still:
		return
	for r in shine.size():
		_gleam(r, 0.25 + 0.05 * r)


func _stop(r: int) -> void:
	if _tweens.has(r) and _tweens[r].is_valid():
		_tweens[r].kill()
	_tweens.erase(r)


func _gleam(r: int, wait: float) -> void:
	_stop(r)
	var t := create_tween()
	_tweens[r] = t
	if wait > 0.0:
		t.tween_interval(wait)
	t.tween_method(func(p: float) -> void:
		shine[r] = maxf(shine[r], clampf(p * 1.6, 0.0, 1.0))
		gleam[r] = p
		queue_redraw(), 0.0, 1.0, POLISH_TIME)
	t.tween_callback(func() -> void:
		shine[r] = 1.0
		gleam[r] = -1.0
		queue_redraw())


func busy() -> bool:
	return _tweens.values().any(func(t: Tween) -> bool: return t.is_valid() and t.is_running())


## Ends every motion in its final state.
func settle() -> void:
	for r in _tweens.keys():
		_stop(r)
		shine[r] = 1.0
		gleam[r] = -1.0
	queue_redraw()


# --- drawing ---

func _draw() -> void:
	if panel.is_empty() or _side <= 0.0:
		return
	var w := int(panel["w"])
	var h := int(panel["h"])
	var whole := Rect2(_origin, Vector2(w, h) * _side)
	draw_style_box(Look.box(Palette.WALNUT, 8, Palette.BRASS, 2, Color(0.17, 0.1, 0.07, 0.32), 9, Vector2(0, 5)), whole.grow(RIM - 1.0))
	for i in values.size():
		_draw_wood(i)
	_draw_joints(w, h)
	_draw_marks()
	for i in values.size():
		_draw_contents(i)


func _draw_wood(i: int) -> void:
	var r: int = panel["regions"][i]
	var piece: Array = panel["pieces"][r]
	var w := int(panel["w"])
	var left := 99
	var top := 99
	for j in piece:
		left = mini(left, j % w)
		top = mini(top, j / w)
	var step := Vector2(i % w - left, i / w - top)
	var turned := r % 2 == 1  # every other piece has its grain across
	if turned:
		step = Vector2(step.y, step.x)
	var wood := int(panel["woods"][r])
	var tile := Vector2(wood % 3, wood / 3) * TILE + Vector2(8, 8) + Vector2((r * 7) % 4, (r * 5) % 4) * 8.0
	var rect := Rect2(spot(i), Vector2(_side, _side))
	draw_texture_rect_region(VENEERS, rect, Rect2(tile + step * GRAIN, Vector2(GRAIN, GRAIN)), Color.WHITE.lerp(Palette.POLISH, shine[r]), turned)
	if shine[r] < 1.0:
		draw_rect(rect, Color(Palette.VEIL, Palette.VEIL.a * (1.0 - shine[r])))
	if gleam[r] >= 0.0:
		var along := (step.x + step.y) / 5.0
		var light := exp(-pow((gleam[r] * 1.5 - 0.2 - along) * 4.5, 2.0))
		draw_rect(rect, Color(1.0, 0.97, 0.86, light * 0.62))


func _draw_joints(w: int, h: int) -> void:
	var regions: Array = panel["regions"]
	var thick := maxf(_side * 0.065, 3.0)
	for only_thin in [true, false]:
		for i in values.size():
			var at := spot(i)
			if i % w < w - 1:
				_joint(at + Vector2(_side, 0), Vector2(0, _side), regions[i] != regions[i + 1], only_thin, thick)
			if i / w < h - 1:
				_joint(at + Vector2(0, _side), Vector2(_side, 0), regions[i] != regions[i + w], only_thin, thick)


func _joint(from: Vector2, along: Vector2, between: bool, only_thin: bool, thick: float) -> void:
	if between == only_thin:
		return
	if not between:
		draw_line(from, from + along, Color(Palette.WALNUT, 0.34), 1.0)
		return
	var ends := along.normalized() * thick / 2.0
	draw_line(from - ends, from + along + ends, Palette.WALNUT, thick)
	# A hair of light on the far side makes the joint look cut.
	var off := Vector2(along.y, along.x).normalized() * (thick / 2.0 + 0.5)
	draw_line(from + off, from + along + off, Color(1, 1, 1, 0.35), 1.0)


func _draw_marks() -> void:
	var inner := maxf(_side * 0.07, 3.5)
	for i in _proof_squares():
		var rect := Rect2(spot(i), Vector2(_side, _side)).grow(-inner)
		if i != framed:
			draw_rect(rect, Color(Palette.PAPER, 0.35))
			Signs.dashes(self, rect, Palette.INK, 2.5)
	if chosen >= 0 and framed < 0:
		_frame(chosen)
	if framed >= 0:
		_frame(framed)


func _frame(i: int) -> void:
	var inner := maxf(_side * 0.055, 3.0)
	var rect := Rect2(spot(i), Vector2(_side, _side)).grow(-inner)
	draw_rect(rect, Color(Palette.PAPER, 0.55))
	draw_rect(rect, Palette.INK, false, maxf(_side * 0.11, 5.0))
	draw_rect(rect, Palette.BRASS_LIGHT, false, maxf(_side * 0.055, 2.6))


func _proof_squares() -> Array:
	var out: Array = filled.duplicate()
	for g in proof:
		for i in g["squares"]:
			if not out.has(i):
				out.append(i)
	return out


## The letters of the steps a square belongs to, in its corner.
func letters_of(i: int) -> String:
	var out := ""
	for g in proof:
		if g["squares"].has(i):
			out += g["letter"]
	return out


func proves(i: int) -> bool:
	return filled.has(i) or letters_of(i) != ""


func _draw_contents(i: int) -> void:
	var letters := letters_of(i)
	if letters != "":
		var small := int(maxf(_side * 0.3, 14.0))
		draw_string(font, spot(i) + Vector2(_side * 0.15, _side * 0.13 + small * 0.75), letters, HORIZONTAL_ALIGNMENT_LEFT, -1, small, Palette.RED)
	var at := middle(i)
	var d := int(values[i])
	var px := int(_side * 0.56)
	if d == 0:
		if i == framed and ghost > 0:
			_digit(at, ghost, px, Color(Palette.INK, 0.62))
		elif letters == "":  # notes would lie under the letter
			_draw_notes(i)
		return
	if int(panel["givens"][i]) > 0:
		Signs.inlay(self, at, _side * 0.345)
		_digit(at, d, int(_side * 0.5), Palette.INK)
	else:
		_digit(at, d, px, Palette.INK)
	# The same digit elsewhere is ringed while one is chosen: it is what the eye looks for.
	if chosen >= 0 and i != chosen and framed < 0 and values[chosen] == d:
		draw_arc(at, _side * 0.41, 0, TAU, 48, Palette.INK, 1.8, true)
	if bad.has(i):
		Signs.crack(self, at + Vector2(-_side * 0.25, _side * 0.33), _side * 0.5)


func _digit(at: Vector2, d: int, px: int, color: Color) -> void:
	var s := str(d)
	var wide := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string(font, at + Vector2(-wide / 2.0, px * 0.355), s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


## Small digits sit like the dots of a die, each always in its own place.
func _draw_notes(i: int) -> void:
	var spots := [Vector2(-0.27, -0.26), Vector2(0.27, -0.26), Vector2(0, 0), Vector2(-0.27, 0.26), Vector2(0.27, 0.26)]
	var px := int(maxf(_side * 0.31, 14.0))
	for k in 5:
		if int(notes[i]) & (1 << k):
			_digit(middle(i) + spots[k] * _side, k + 1, px, Palette.INK)
