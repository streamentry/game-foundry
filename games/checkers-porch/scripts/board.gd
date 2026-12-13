extends Control
## The 8x8 board. Light squares and the frame are drawn here; the 32 dark squares are
## Buttons over the grid, each holding a Piece disc. Marks sits on top for the last
## move and the hint. layout(side) sets the square size; show() renders a view.
signal square_pressed(index: int)

const P = preload("res://scripts/palette.gd")
const R = preload("res://scripts/rules.gd")
const PieceView = preload("res://scripts/piece.gd")
const MarksView = preload("res://scripts/marks.gd")
const Look = preload("res://scripts/kit/skin.gd")

var buttons: Array = []
var pieces: Array = []
var marks: MarksView
var cell: float = 40.0


func build() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var clear := Look.box(Color(0, 0, 0, 0), 0)
	var tint := Look.box(Color(P.BRASS, 0.14), 0)
	var pressed := Look.box(Color(P.BRASS, 0.32), 0)
	for i in 32:
		var b := Button.new()
		b.text = ""
		Look.dress(b, {"normal": clear, "hover": tint, "pressed": pressed,
			"focus": Look.focus_ring(P.LANTERN, 0)})
		b.pressed.connect(func() -> void: square_pressed.emit(i))
		add_child(b)
		var p := PieceView.new()
		p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		b.add_child(p)
		buttons.append(b)
		pieces.append(p)
	marks = MarksView.new()
	marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(marks)


func button(i: int) -> Button:
	return buttons[i]


func fit(side: float) -> void:
	cell = side / 8.0
	custom_minimum_size = Vector2(side, side)
	for i in 32:
		var b: Button = buttons[i]
		b.position = _cell_pos(i)
		b.size = Vector2(cell, cell)
	queue_redraw()


func _cell_pos(i: int) -> Vector2:
	return Vector2(R.col_of(i) * cell, R.row_of(i) * cell)


func _centre(i: int) -> Vector2:
	return _cell_pos(i) + Vector2(cell, cell) * 0.5


func _draw() -> void:
	var s := cell * 8.0
	draw_rect(Rect2(Vector2.ZERO, Vector2(s, s)), P.BOARD_LIGHT)
	for i in 32:
		draw_rect(Rect2(_cell_pos(i), Vector2(cell, cell)), P.BOARD_DARK)
	draw_rect(Rect2(Vector2.ZERO, Vector2(s, s)), P.BRASS_EDGE, false, 3.0)


## view keys: board (Array), selected (int), ringed, dests, last, hint, taken (Arrays of indices),
## opponent (String, for accessibility names). taken = squares where your piece was just taken.
func show_view(view: Dictionary) -> void:
	var vals: Array = view["board"]
	var sel: int = view["selected"]
	var ringed: Array = view["ringed"]
	var dests: Array = view["dests"]
	var opp: String = view["opponent"]
	var risk: Array = view.get("risk", [])
	var taken: Array = view.get("taken", [])
	var two: bool = view.get("two", false)
	for i in 32:
		var v: int = vals[i]
		var is_sel := i == sel
		var ring := ringed.has(i)
		var target := dests.has(i)
		var threatened := risk.has(i)
		var p: PieceView = pieces[i]
		p.set_state(v, is_sel, ring, target)
		p.set_risk(threatened)
		var b: Button = buttons[i]
		b.accessibility_name = _describe(i, v, is_sel, ring, target, opp, threatened, taken.has(i), two)
	var last_pts := PackedVector2Array()
	for i in view["last"]:
		last_pts.append(_centre(i))
	var hint_pts := PackedVector2Array()
	for i in view["hint"]:
		hint_pts.append(_centre(i))
	var taken_pts := PackedVector2Array()
	for i in taken:
		taken_pts.append(_centre(i))
	marks.radius = cell * 0.32
	marks.set_marks(last_pts, hint_pts, taken_pts)


func _describe(i: int, v: int, sel: bool, ring: bool, target: bool, opp: String, risk: bool = false, taken: bool = false, two: bool = false) -> String:
	var where := "Row %d, column %d" % [R.row_of(i) + 1, R.col_of(i) + 1]
	if v == 0:
		return where + ", empty" + (", you can move here" if target else "") + (", your piece was taken here" if taken else "")
	var kind := "king" if absi(v) == 2 else "man"
	var what: String
	if two:
		# Two players: both sides are named by colour, never as "your" or a neighbour.
		what = "%s piece, %s" % ["Dark" if v > 0 else "Light", kind]
	else:
		what = "%s %s" % ["your" if v > 0 else opp + "'s", kind]
	if ring:
		what += ", can move"
	if risk:
		what += ", at risk"
	if sel:
		what += ", selected"
	return where + ", " + what


## Slides the moving disc along its path (visual only; state is already applied) and
## fades out the discs it captured. `prev` is the board before the move.
func slide(path: Array, prev: Array, captured: Array) -> void:
	var end_i: int = path[path.size() - 1]
	var piece: Control = pieces[end_i]
	var base := _centre(end_i)
	piece.offset_transform_enabled = true
	piece.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	piece.offset_transform_position = _centre(path[0]) - base
	var tw := create_tween()
	for k in range(1, path.size()):
		tw.tween_property(piece, "offset_transform_position", _centre(path[k]) - base, 0.14) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	for j in captured:
		var ghost := PieceView.new()
		ghost.set_state(int(prev[j]), false, false, false)
		ghost.position = _cell_pos(j)
		ghost.size = Vector2(cell, cell)
		add_child(ghost)
		var gt := create_tween()
		gt.tween_property(ghost, "modulate:a", 0.0, 0.32)
		gt.tween_callback(ghost.queue_free)


func points(list: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in list:
		out.append(_centre(i))
	return out


func centre_global(i: int) -> Vector2:
	return buttons[i].get_global_rect().get_center()
