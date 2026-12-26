extends Control
## The 8 x 8 board: squares, drawn pieces, move dots, rings and marks, and one flat Button per
## square for touch and screen readers. Everything the player must tell apart uses a shape
## as well as a colour: a dot is a move, a ring is a capture, a thick frame is the picked piece,
## a double ring is the hint, a triangle is check.

signal square_pressed(sq: int)

const R = preload("res://scripts/rules.gd")
const Art = preload("res://scripts/piece_art.gd")
const I18n = preload("res://scripts/i18n.gd")

const LIGHT := Color("#ECE4D2")
const DARK := Color("#758A9E")
const FRAME := Color("#1B232C")
const EMBER := Color("#E8663C")
const GOLD := Color("#F2C14E")
const DANGER := Color("#C23B2E")
const MARK := Color("#1B232C")
const PIECE_NAMES := ["", "white pawn", "white knight", "white bishop", "white rook", "white queen", "white king",
	"black pawn", "black knight", "black bishop", "black rook", "black queen", "black king"]

var sq_px := 48.0
var pos: Dictionary = {}
var flipped := false
var selected := -1
var dests := PackedInt32Array()
var hint_from := -1
var hint_to := -1
var last_from := -1
var last_to := -1
var mate_sq := -1
var win_sq := -1
## The empty square between two kings that stand face to face, or -1.
var face_sq := -1
var hide_sq := -1
var instant := false
var reduced_motion := false
var buttons: Array[Button] = []
var _anim: Dictionary = {}
var _tween: Tween = null


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	for sq in 64:
		var b := Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_ALL
		var none := StyleBoxEmpty.new()
		for item in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
			b.add_theme_stylebox_override(item, none)
		var ring := StyleBoxFlat.new()
		ring.bg_color = Color(0, 0, 0, 0)
		ring.border_color = EMBER
		ring.set_border_width_all(4)
		b.add_theme_stylebox_override("focus", ring)
		b.pressed.connect(func() -> void: square_pressed.emit(sq))
		buttons.append(b)
		add_child(b)


func set_square_size(px: float) -> void:
	sq_px = px
	custom_minimum_size = Vector2(px * 8.0, px * 8.0)
	size = custom_minimum_size
	_layout_buttons()
	queue_redraw()


func _layout_buttons() -> void:
	for sq in 64:
		buttons[sq].position = square_pos(sq)
		buttons[sq].size = Vector2(sq_px, sq_px)


func square_pos(sq: int) -> Vector2:
	var f := sq & 7
	var r := sq >> 3
	var col := 7 - f if flipped else f
	var row := r if flipped else 7 - r
	return Vector2(col, row) * sq_px


func square_rect(sq: int) -> Rect2:
	return Rect2(square_pos(sq), Vector2(sq_px, sq_px))


func piece_name(p: int) -> String:
	return I18n.t(PIECE_NAMES[p if p > 0 else 6 - p])


## Redraws from the fields and refreshes every square's spoken name.
func refresh() -> void:
	if pos.is_empty():
		return
	var b: PackedInt32Array = pos["b"]
	for sq in 64:
		var square := R.sq_name(sq)
		var p := b[sq]
		var said: Array[String] = [square, piece_name(p) if p != 0 else I18n.t("empty")]
		if sq == selected:
			said.append(I18n.t("selected"))
		elif sq in dests:
			said.append(I18n.t("you can move here") if p == 0 else I18n.t("you can capture here"))
		if sq == hint_from:
			said.append(I18n.t("hint: move this piece"))
		elif sq == hint_to:
			said.append(I18n.t("hint: move here"))
		if sq == face_sq:
			said.append(I18n.t("the kings stand face to face"))
		buttons[sq].accessibility_name = ", ".join(said)
	queue_redraw()


func _draw() -> void:
	if pos.is_empty():
		return
	var b: PackedInt32Array = pos["b"]
	for sq in 64:
		var rect := square_rect(sq)
		draw_rect(rect, LIGHT if ((sq & 7) + (sq >> 3)) % 2 == 1 else DARK)
	for sq in [last_from, last_to]:
		if sq >= 0:
			draw_rect(square_rect(sq), Color(GOLD, 0.5))
	if selected >= 0:
		var r := square_rect(selected)
		draw_rect(r, Color(EMBER, 0.55))
		draw_rect(r.grow(-2.0), EMBER, false, 4.0)
	for sq in 64:
		var p := b[sq]
		if p == 0 or sq == hide_sq:
			continue
		var rect := square_rect(sq).grow(sq_px * 0.1)
		if sq == mate_sq:
			Art.draw_tipped(self, p > 0, rect, -1 if (sq & 7) >= 4 else 1)
		else:
			Art.draw(self, absi(p), p > 0, rect)
	for sq in dests:
		var c := square_rect(sq).get_center()
		if b[sq] == 0:
			draw_circle(c, sq_px * 0.15, Color(MARK, 0.78))
			draw_arc(c, sq_px * 0.15, 0.0, TAU, 20, Color(1, 1, 1, 0.5), 1.5, true)
		else:
			draw_arc(c, sq_px * 0.45, 0.0, TAU, 32, Color(MARK, 0.9), 4.0, true)
			draw_arc(c, sq_px * 0.45, 0.0, TAU, 32, Color(1, 1, 1, 0.55), 1.5, true)
	for pair in [[hint_from, 1.0], [hint_to, 0.75]]:
		if pair[0] >= 0:
			var r := square_rect(pair[0])
			draw_rect(r.grow(-1.5), EMBER, false, 4.0)
			draw_rect(r.grow(-6.0), Color(EMBER, pair[1]), false, 2.0)
	if face_sq >= 0:
		draw_facing(self, square_rect(face_sq), flipped)
	if win_sq >= 0:
		draw_rect(square_rect(win_sq).grow(-1.5), GOLD, false, 4.0)
	var turn: int = pos["turn"]
	var king_sq: int = (pos["ks"] as PackedInt32Array)[0 if turn == R.WHITE else 1]
	if R.in_check(pos) and king_sq != mate_sq:
		_draw_check_badge(square_rect(king_sq))
	if not _anim.is_empty():
		var at: Vector2 = (_anim["from"] as Vector2).lerp(_anim["to"], float(_anim["t"]))
		Art.draw(self, int(_anim["kind"]), bool(_anim["white"]), Rect2(at, Vector2(sq_px, sq_px)).grow(sq_px * 0.1))
	draw_rect(Rect2(Vector2.ZERO, size), FRAME, false, 3.0)


## Two kings held apart: a bar on each side of the empty square and a link between them.
static func draw_facing(on: CanvasItem, r: Rect2, _flipped: bool = false) -> void:
	var c := r.get_center()
	var h := r.size.y * 0.40
	var w := r.size.x * 0.30
	for pass_no in 2:
		var col := MARK if pass_no == 0 else EMBER
		var px := 8.0 if pass_no == 0 else 4.5
		on.draw_line(c + Vector2(0, -h), c + Vector2(0, h), col, px, true)
		for y in [-h, h]:
			var grow := 1.8 if pass_no == 0 else 0.0
			on.draw_line(c + Vector2(-w - grow, y), c + Vector2(w + grow, y), col, px, true)


func _draw_check_badge(r: Rect2) -> void:
	var s := sq_px * 0.34
	var tl := Vector2(r.end.x - s - 2.0, r.position.y + 2.0)
	var tri := PackedVector2Array([tl + Vector2(s * 0.5, 0), tl + Vector2(s, s * 0.9), tl + Vector2(0, s * 0.9)])
	draw_colored_polygon(tri, DANGER)
	var closed := tri.duplicate()
	closed.append(tri[0])
	draw_polyline(closed, Color("#FBF4E2"), 1.8, true)
	draw_line(tl + Vector2(s * 0.5, s * 0.3), tl + Vector2(s * 0.5, s * 0.58), Color("#FBF4E2"), 2.2, true)
	draw_circle(tl + Vector2(s * 0.5, s * 0.74), 1.4, Color("#FBF4E2"))


## Slides the piece now standing on `to` from `from`; `done` runs when it lands.
func slide(from: int, to: int, done: Callable = Callable()) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_anim = {}
	hide_sq = -1
	var p: int = (pos["b"] as PackedInt32Array)[to] if not pos.is_empty() else 0
	if instant or reduced_motion or p == 0 or not is_inside_tree():
		queue_redraw()
		if done.is_valid():
			done.call()
		return
	hide_sq = to
	_anim = {"kind": absi(p), "white": p > 0, "from": square_pos(from), "to": square_pos(to), "t": 0.0}
	_tween = create_tween()
	_tween.tween_method(func(v: float) -> void:
		_anim["t"] = v
		queue_redraw(), 0.0, 1.0, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.finished.connect(func() -> void:
		_anim = {}
		hide_sq = -1
		queue_redraw()
		if done.is_valid():
			done.call())


func animating() -> bool:
	return not _anim.is_empty()
