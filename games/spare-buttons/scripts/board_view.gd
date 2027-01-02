extends Control
## The tray on screen: a grid of squares, and above it the things that move. The rules have already
## run when anything here moves, so a move can be cut short at any time.

const Palette = preload("res://scripts/palette.gd")
const ButtonArt = preload("res://scripts/button_art.gd")
const Square = preload("res://scripts/square.gd")
const Tray = preload("res://scripts/tray.gd")

signal square_pressed(index: int)

const STEP := 0.055
const MAX_SLIDE := 0.45
const SEW := 0.5

var side := 0
var squares: Array = []
var still := false  # Reduce motion, or a headless test
var home := Vector2.ZERO  # where the card is, in this view's own points
var _mover: Control
var _thread: Control
var _tween: Tween
var _path := PackedVector2Array()
var _mover_kind := 0
var _stitches: Array = []  # lines of square middles
var _sewn: Array = []  # [kind, middle]
var _progress := 0.0
var _slide := 0.0
var _arriving := PackedInt32Array()


func build(n: int) -> void:
	# The tray is a map of rows and columns: right-to-left languages must not mirror what moves on it.
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	finish()
	for c in get_children():
		remove_child(c)
		c.queue_free()
	side = n
	squares = []
	for i in n * n:
		var sq := Square.new(i)
		sq.pressed.connect(func() -> void: square_pressed.emit(i))
		add_child(sq)
		squares.append(sq)
	_mover = Control.new()
	_mover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mover.draw.connect(_draw_mover)
	add_child(_mover)
	_thread = Control.new()
	_thread.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_thread.draw.connect(_draw_thread)
	add_child(_thread)
	arrange()


func cell_size() -> float:
	return 0.0 if side == 0 else floorf(minf(size.x, size.y) / side)


func arrange() -> void:
	var cell := cell_size()
	var off := ((size - Vector2(cell, cell) * side) / 2.0).floor()
	for i in squares.size():
		squares[i].position = off + Vector2(i % side, i / side) * cell
		squares[i].size = Vector2(cell, cell)
		squares[i].queue_redraw()


func middle(i: int) -> Vector2:
	return squares[i].position + squares[i].size / 2.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and side > 0:
		finish()
		arrange()


## Slides the button along `path`, then sews `sewn` (with the kinds they had) along `runs`.
func play(path: PackedInt32Array, kind: int, sewn: Array, runs: Array, arrived: Array) -> void:
	finish()
	if still or not is_inside_tree() or path.size() < 2:
		return
	_path = PackedVector2Array()
	for i in path:
		_path.append(middle(i))
	_mover_kind = kind
	var target := path[path.size() - 1]
	var was_sewn := sewn.any(func(e: Array) -> bool: return e[1] == target)
	if not was_sewn:
		squares[target].hidden_kind = true
		squares[target].queue_redraw()
	_arriving = PackedInt32Array()
	for e in arrived:
		_arriving.append(e[1])
		squares[e[1]].hidden_kind = true
		squares[e[1]].queue_redraw()
	_stitches = []
	for run in runs:
		_stitches.append([middle(run[0]), middle(run[run.size() - 1])])
	_sewn = []
	for e in sewn:
		# The moved button and the arrivals are shown by others until the slide has landed.
		_sewn.append([e[0], middle(e[1]), e[1] == target or _arriving.has(e[1])])
	var slide := minf(STEP * (path.size() - 1), MAX_SLIDE)
	_tween = create_tween()
	_tween.tween_method(_set_slide, 0.0, 1.0, slide)
	_tween.tween_callback(_land.bind(target))
	if not _sewn.is_empty():
		_tween.tween_method(_set_progress, 0.0, 1.0, SEW)
	_tween.tween_callback(finish)


## Ends any movement at once.
func finish() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
	_path = PackedVector2Array()
	_sewn = []
	_stitches = []
	_progress = 0.0
	for sq in squares:
		if sq.hidden_kind:
			sq.hidden_kind = false
			sq.queue_redraw()
	if _mover != null:
		_mover.queue_redraw()
	if _thread != null:
		_thread.queue_redraw()


func busy() -> bool:
	return _tween != null and _tween.is_valid() and _tween.is_running()


func _set_slide(v: float) -> void:
	_slide = v
	_mover.queue_redraw()


func _land(target: int) -> void:
	squares[target].hidden_kind = false
	squares[target].queue_redraw()
	for i in _arriving:
		squares[i].hidden_kind = false
		squares[i].queue_redraw()
	_path = PackedVector2Array()
	_mover.queue_redraw()
	_thread.queue_redraw()


func _set_progress(v: float) -> void:
	_progress = v
	_thread.queue_redraw()


func _draw_mover() -> void:
	if _path.size() < 2:
		return
	var along := _slide * (_path.size() - 1)
	var i := mini(int(along), _path.size() - 2)
	var at := _path[i].lerp(_path[i + 1], along - i)
	ButtonArt.draw(_mover, _mover_kind, at, cell_size() * 0.41)


## The signature moment: a red thread runs along the line, then the buttons lift away to the card.
func _draw_thread() -> void:
	if _sewn.is_empty():
		return
	var cell := cell_size()
	var run := clampf(_progress / 0.55, 0.0, 1.0)
	var lift := clampf((_progress - 0.55) / 0.45, 0.0, 1.0)
	for e in _sewn:
		if e[2] and not _path.is_empty():
			continue
		var at: Vector2 = (e[1] as Vector2).lerp(home, lift * lift)
		ButtonArt.draw(_thread, e[0], at, cell * 0.39 * (1.0 - 0.6 * lift), 1.0 - 0.7 * lift)
	if lift < 1.0:
		for s in _stitches:
			var from: Vector2 = s[0]
			var to: Vector2 = from.lerp(s[1], run)
			var length := from.distance_to(to)
			var step := cell * 0.28
			var done := 0.0
			while done < length:
				_thread.draw_line(from.move_toward(to, done), from.move_toward(to, minf(done + step * 0.65, length)),
					Color(Palette.THREAD, 1.0 - lift), maxf(2.5, cell * 0.08), true)
				done += step
