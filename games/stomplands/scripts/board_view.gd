extends Control
## Draws the 5x5 city and its Giants, and turns board swipes into moves.
## Giants are drawn as one 2x2 panel spanning their cells, with name, number and label.
## One invisible child per cell carries the screen reader name for that cell.

signal swipe(dir: String)

const Codes = preload("res://scripts/codes.gd")
const Palette = preload("res://scripts/palette.gd")
const Access = preload("res://scripts/access.gd")
const CellText = preload("res://scripts/cell_text.gd")

const GAP: float = 4.0
## Frame width on every side, between the board edge and the outer cells.
const FRAME_PAD: float = 6.0
const SWIPE_MIN: float = 40.0
const CORNER_RADIUS: int = 10

var state: Dictionary = {}
var text_scale: float = 1.0
var _press_at: Vector2 = Vector2.ZERO
var _pressed: bool = false
var _cell_nodes: Array = []
var _tween: Tween
var _nudge_tween: Tween
## Whole-board offset for the nudge. Applied in _draw, so the Control never moves.
var nudge_offset: Vector2 = Vector2.ZERO:
	set(value):
		nudge_offset = value
		queue_redraw()
## Draws a focus outline around the player Giant (used to point at the moment line).
var highlight_giant: bool = false

const NUDGE_PX: float = 6.0
const NUDGE_STEP_SECONDS: float = 0.08


func _init() -> void:
	accessibility_name = "City board, five by five"
	resized.connect(_sync_cells)


func show_state(st: Dictionary) -> void:
	state = st
	queue_redraw()
	_sync_cells()


func cell_side() -> float:
	return (minf(size.x, size.y) - 2.0 * FRAME_PAD - GAP * float(Codes.SIZE - 1)) / float(Codes.SIZE)


func cell_rect(r: int, c: int) -> Rect2:
	var s: float = cell_side()
	return Rect2(FRAME_PAD + float(c) * (s + GAP), FRAME_PAD + float(r) * (s + GAP), s, s)


## Short fade-in after a changing move. The UI skips it under Reduce motion.
func pulse() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	modulate = Color(0.9, 0.9, 0.9, 1.0)
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "modulate", Color.WHITE, 0.12)


## A gentle 6 px push toward dir and back, 0.16 s in total. Unknown dir does nothing.
func nudge(dir: String) -> void:
	var vec: Vector2 = _nudge_vector(dir)
	if vec == Vector2.ZERO:
		return
	if _nudge_tween != null and _nudge_tween.is_valid():
		_nudge_tween.kill()
	_nudge_tween = create_tween()
	_nudge_tween.tween_property(self, "nudge_offset", vec, NUDGE_STEP_SECONDS) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_nudge_tween.tween_property(self, "nudge_offset", Vector2.ZERO, NUDGE_STEP_SECONDS) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


static func _nudge_vector(dir: String) -> Vector2:
	match dir:
		"up":
			return Vector2(0.0, -NUDGE_PX)
		"down":
			return Vector2(0.0, NUDGE_PX)
		"left":
			return Vector2(-NUDGE_PX, 0.0)
		"right":
			return Vector2(NUDGE_PX, 0.0)
	return Vector2.ZERO


func set_highlight(on: bool) -> void:
	highlight_giant = on
	queue_redraw()


## True while the fade or the nudge is still running.
func is_animating() -> bool:
	var fading: bool = _tween != null and _tween.is_valid() and _tween.is_running()
	var nudging: bool = _nudge_tween != null and _nudge_tween.is_valid() and _nudge_tween.is_running()
	return fading or nudging


## True when the pointer event belongs to a board swipe. The caller must then mark
## it handled, so no scroller or button sees the drag. Events are in canvas units.
func claim_pointer(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
		return _press_or_release((event as InputEventScreenTouch).pressed, _local_at(event))
	if event is InputEventScreenDrag or event is InputEventMouseMotion:
		return _pressed
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.button_index != MOUSE_BUTTON_LEFT:
			return false
		# Emulated mouse events follow their touch: claim them while a swipe is live
		# or when they land on the board, so the page never scrolls under a swipe.
		if mouse.device == InputEvent.DEVICE_ID_EMULATION:
			return _pressed or _contains(_local_at(event))
		return _press_or_release(mouse.pressed, _local_at(event))
	return false


func _local_at(event: InputEvent) -> Vector2:
	return (make_input_local(event) as InputEventFromWindow).position


func _contains(at: Vector2) -> bool:
	return Rect2(Vector2.ZERO, size).has_point(at)


func _press_or_release(pressed: bool, at: Vector2) -> bool:
	if pressed:
		if not _contains(at):
			return false
		_press_at = at
		_pressed = true
		return true
	if not _pressed:
		return false
	_pressed = false
	var delta: Vector2 = at - _press_at
	if maxf(absf(delta.x), absf(delta.y)) >= SWIPE_MIN:
		if absf(delta.x) > absf(delta.y):
			swipe.emit("right" if delta.x > 0.0 else "left")
		else:
			swipe.emit("down" if delta.y > 0.0 else "up")
	return true


func _fs(px: int) -> int:
	return roundi(float(px) * text_scale)


func _sync_cells() -> void:
	if _cell_nodes.is_empty():
		for i in range(Codes.CELLS):
			var node := Control.new()
			node.name = "Cell%d" % (i + 1)
			node.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(node)
			_cell_nodes.append(node)
	if state.is_empty() or size.x <= 0.0:
		return
	var names: Array = Access.cell_names(state)
	for i in range(Codes.CELLS):
		var node: Control = _cell_nodes[i]
		var rect: Rect2 = cell_rect(i / Codes.SIZE, i % Codes.SIZE)
		node.position = rect.position
		node.size = rect.size
		node.accessibility_name = String(names[i])


func _draw() -> void:
	draw_set_transform(nudge_offset)
	draw_rect(Rect2(Vector2.ZERO, size), Palette.FRAME)
	if state.is_empty():
		return
	var font: Font = get_theme_default_font()
	var cells: Array = state["cells"]
	for r in range(Codes.SIZE):
		for c in range(Codes.SIZE):
			_draw_cell(font, r, c, int(cells[r * Codes.SIZE + c]))
	for g: Dictionary in state["giants"]:
		_draw_giant(font, g)


func _draw_cell(font: Font, r: int, c: int, code: int) -> void:
	var rect: Rect2 = cell_rect(r, c)
	if code == Codes.EMPTY:
		_box(rect, Palette.CELL)
		return
	_box(rect, Palette.fill_for(code))
	var ink: Color = Palette.ink_for(code)
	for line: Dictionary in CellText.cell_lines(font, code, rect.size.x, text_scale):
		_text(font, rect.position.x, rect.size.x, rect.position.y + float(line["top"]),
			String(line["text"]), int(line["px"]), ink)


func _draw_giant(font: Font, g: Dictionary) -> void:
	var first: Rect2 = cell_rect(int(g["r"]), int(g["c"]))
	var last: Rect2 = cell_rect(int(g["r"]) + 1, int(g["c"]) + 1)
	var rect: Rect2 = Rect2(first.position, last.end - first.position).grow(-2.0)
	var wild: bool = bool(g["wild"])
	var fill: Color = Palette.WILD_GIANT if wild else Palette.YOUR_GIANT
	_box(rect, fill, Palette.INK, 3)
	for line: Dictionary in CellText.giant_lines(font, wild, int(g["power"]), rect.size.x, rect.size.y, text_scale):
		_text(font, rect.position.x, rect.size.x, rect.position.y + float(line["top"]),
			String(line["text"]), int(line["px"]), Palette.PAPER)
	if highlight_giant and not wild:
		# Sits just outside the 3 px giant border, so the two outlines never overlap.
		_box(rect.grow(3.0), Color.TRANSPARENT, Palette.FOCUS, 3)


func _box(rect: Rect2, color: Color, border: Color = Color.TRANSPARENT, width: int = 0) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(CORNER_RADIUS)
	if width > 0:
		box.border_color = border
		box.set_border_width_all(width)
	draw_style_box(box, rect)


## Draws one line whose slot starts at top; the baseline is CellText.BASELINE into it.
func _text(font: Font, x: float, width: float, top: float, text: String, px: int, color: Color) -> void:
	draw_string(font, Vector2(x, top + CellText.BASELINE * float(px)), text,
		HORIZONTAL_ALIGNMENT_CENTER, width, px, color)
