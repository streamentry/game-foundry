extends Control
## The board: lacquer edge to edge, nine lines, stones and every mark. Pointer input is taken
## here, so a tap picks the nearest point and a drag moves the ghost stone. The points are
## buttons that ignore the mouse: they carry focus, keyboard and the spoken name. The drawing is
## in board_art.gd. Reads the host's state; changes nothing in the game.

const R = preload("res://scripts/rules.gd")
const Problems = preload("res://scripts/problems.gd")
const Point = preload("res://scripts/point.gd")
const Art = preload("res://scripts/board_art.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Palette = preload("res://scripts/palette.gd")

signal tapped(p: int)  # a tap; -1 when it was not near any point
signal dragged(p: int)  # the finger moved over the nearest point

const PAD := 24.0  # lacquer margin around the outer lines
const DRAG_PX := 12.0  # movement before a press counts as a drag
const REACH := 0.6  # how far from a point, in units, a tap still counts
const MAX_UNIT := 110.0  # the largest point spacing; a tablet board may be full width

var host = null
var unit := 42.0
var origin := Vector2.ZERO
var points: Array = []
var grain_tex: Texture2D = null

# What is drawn; refresh() sets these from the host.
var ghost := -1
var ghost_takes: Array = []
var ghost_breaths: Array = []
var last_point := -1
var breath_groups: Array = []  # {"stones": [...], "breath": p} for groups with one breath
var hint_point := -1
var marked: Array = []  # problem points drawn with a triangle
var dead: Array = []  # count: stones proposed as taken
var owners: Array = []  # count: owner of each point, empty when not counting
var fill_t := -1.0  # count animation 0..1; -1 when not animating
var fade_points: Array = []  # stones taken by the last move, drawn fading out
var fade_colour := 0
var fade_t := 1.0
var show_breaths := true
var counting := false
var settle_point := -1
var settle_t := 1.0

var _press := Vector2.ZERO
var _pressing := false
var _dragging := false
var _tween: Tween = null


func setup(h) -> void:
	host = h
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	grain_tex = Look.grain(Color(1, 1, 1), 0.035, 128, 11)
	for p in R.CELLS:
		var b := Point.new()
		b.point = p
		b.name = "Point%d" % p
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.pressed.connect(func() -> void: tapped.emit(p))
		add_child(b)
		points.append(b)
	resized.connect(_place)
	_place()


## The board is square and as large as the width allows, or as the page leaves it.
func side_for(width: float, room: float) -> float:
	return clampf(minf(width, room), 6.0 * 40.0 + PAD * 2.0, 8.0 * MAX_UNIT + PAD * 2.0)


func at(p: int) -> Vector2:
	return origin + Vector2(p % R.N, p / R.N) * unit


func stone_r() -> float:
	return unit * 0.47


func _place() -> void:
	if size.x <= 0.0 or size.y <= 0.0 or points.is_empty():
		return
	unit = (minf(size.x, size.y) - PAD * 2.0) / 8.0
	var span := unit * 8.0
	origin = Vector2((size.x - span) / 2.0, (size.y - span) / 2.0).floor()
	var target := minf(unit, PAD * 2.0)  # as large as the spacing; the margin keeps it on the board
	for b in points:
		b.size = Vector2(target, target)
		b.position = at(b.point) - b.size / 2.0
	queue_redraw()


## The point nearest to a local position, or -1 when none is near enough.
func nearest(pos: Vector2) -> int:
	var best := -1
	var best_d := INF
	var c := Vector2(int(round((pos.x - origin.x) / unit)), int(round((pos.y - origin.y) / unit)))
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var col: int = int(c.x) + dx
			var row: int = int(c.y) + dy
			if col < 0 or row < 0 or col >= R.N or row >= R.N:
				continue
			var p: int = row * R.N + col
			var d := pos.distance_to(at(p))
			if d < best_d:
				best_d = d
				best = p
	return best if best_d <= REACH * unit else -1


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_pressing = true
			_dragging = false
			_press = e.position
		elif _pressing:
			_pressing = false
			if not _dragging:
				tapped.emit(nearest(e.position))
			accept_event()
	elif e is InputEventMouseMotion and _pressing:
		if not _dragging and e.position.distance_to(_press) > DRAG_PX:
			_dragging = true
		if _dragging:
			var p := nearest(e.position)
			if p >= 0:
				dragged.emit(p)


## Reads the host and redraws. Cheap enough to call after every change.
func refresh() -> void:
	var st: Dictionary = host.st
	counting = st["counting"]
	ghost = host.ghost
	ghost_takes = []
	ghost_breaths = []
	if ghost >= 0 and not counting:
		var pv := R.preview(st, ghost)
		ghost_takes = pv["takes"]
		ghost_breaths = pv["breaths"]
	last_point = R.last_point(st)
	hint_point = host.hint_point
	marked = [int(Problems.LIST[host.pos_index]["mark"])] if host.in_position() else []
	dead = host.dead if counting else []
	# Owner squares appear only once the count has really started (not in the proposal).
	owners = host.owners if (counting and (host.count.running or host.counted)) else []
	show_breaths = host.show_breaths
	breath_groups = _one_breath_groups(st["board"]) if show_breaths and not counting else []
	for b in points:
		b.accessibility_name = spoken(b.point)
	queue_redraw()


func _one_breath_groups(board: Array) -> Array:
	var out: Array = []
	var seen := {}
	for p in R.CELLS:
		if board[p] == R.EMPTY or seen.has(p):
			continue
		var g: Dictionary = R.group(board, p)
		for s in g["stones"]:
			seen[s] = true
		if g["breaths"].size() == 1:
			out.append({"stones": g["stones"], "breath": g["breaths"][0]})
	return out


static func column_letter(p: int) -> String:
	return Palette.COLUMNS.substr(p % R.N, 1)


static func row_of(p: int) -> int:
	return p / R.N


func spot_name(p: int) -> String:
	return tr("column %s, row %d") % [column_letter(p), row_of(p) + 1]


## A point in words: where it is, what stands there, and what it means now.
func spoken(p: int) -> String:
	var st: Dictionary = host.st
	var v: int = st["board"][p]
	var parts: Array = [spot_name(p)]
	if v == R.EMPTY:
		parts.append(tr("empty"))
	else:
		parts.append(host.stone_name(v - 1))
		var g: Dictionary = R.group(st["board"], p)
		var n: int = g["breaths"].size()
		parts.append(tr("one breath left") if n == 1 else tr("%d breaths") % n)
	if p == ghost:
		parts.append(tr("ghost stone, tap to place"))
	if p == hint_point:
		parts.append(tr("hint"))
	if p in marked:
		parts.append(tr("marked"))
	if counting and p in dead:
		parts.append(tr("proposed as taken"))
	return ", ".join(parts)


## The board in words, for screen readers.
func description() -> String:
	var st: Dictionary = host.st
	var black := 0
	var white := 0
	for p in R.CELLS:
		if st["board"][p] == R.BLACK:
			black += 1
		elif st["board"][p] == R.WHITE:
			white += 1
	return tr("Black stones %d, white stones %d.") % [black, white]


## Starts the stone-settle and capture-fade animations after a move; both are zero-length
## in tests and under reduced motion.
func play_move(p: int, taken: Array, colour: int, instant: bool) -> void:
	stop()
	settle_point = p
	settle_t = 0.0
	fade_points = taken.duplicate()
	fade_colour = colour
	fade_t = 0.0
	if instant or host.motion.reduced_motion:
		settle_t = 1.0
		fade_t = 1.0
		queue_redraw()
		return
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(self, "settle_t", 1.0, Art.SETTLE_S)
	_tween.tween_property(self, "fade_t", 1.0, Art.FADE_S)
	_tween.finished.connect(_after_move)


## Count animation: owned points fill from the corners while the host shows the numbers rise.
func animate_fill(instant: bool, done: Callable) -> void:
	stop()
	if instant or host.motion.reduced_motion:
		fill_t = 1.0
		queue_redraw()
		done.call()
		return
	fill_t = 0.0
	_tween = create_tween()
	_tween.tween_property(self, "fill_t", 1.0, Art.FILL_S)
	_tween.finished.connect(done)


func _after_move() -> void:
	fade_points = []
	queue_redraw()


func stop() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
	fill_t = -1.0
	settle_t = 1.0
	fade_points = []


func _draw() -> void:
	if unit <= 0.0 or host == null:
		return
	Art.paint(self, host)
