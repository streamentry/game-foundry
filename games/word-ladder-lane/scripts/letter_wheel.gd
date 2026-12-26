extends Control
## The cart wheel that picks a letter: A to Z stand on the rim, the letter at the top is the chosen
## one. Drag the rim or tap a letter. Every letter on the visible arc is also a real button, so it
## can be reached with a keyboard or a screen reader; walking past the end of the arc turns the wheel.
signal turned(letter: String)   ## a new letter has come to the top (also while dragging)

const Look = preload("res://scripts/look.gd")
const Feedback = preload("res://scripts/feedback.gd")
const LETTERS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
const STEP := TAU / 26.0
const REACH := 4            ## letters shown on each side of the top one
const RIM := 62.0
const PLATE := 47.0
const TOP_PLATE := 58.0
const DRAG_START := 8.0
const SETTLE_S := 0.26

var reduced_motion := false
var radius := 200.0
var reach := REACH          ## fewer when wide buttons stand over the ends of the arc
var hub := Vector2.ZERO     ## centre of the wheel in this control
var top := 0                ## index of the chosen letter
var _turn := 0.0            ## the same as a running position; 26 is one full turn
var _buttons: Array[Button] = []
var _tween: Tween
var _press := Vector2.INF
var _dragging := false
var _angle := 0.0
var _speed := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	for i in 26:
		var item := Button.new()
		item.text = LETTERS[i]
		item.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		item.mouse_filter = Control.MOUSE_FILTER_IGNORE   # the wheel itself tells a tap from a drag
		item.add_theme_font_override("font", Look.SERIF)
		item.add_theme_font_size_override("font_size", 24)
		var face := Look.plate(Look.SURFACE, 40)
		Look.faces(item, face, face, face, Look.CHANGED, 40)
		Look.ink(item, Look.INK)
		item.pressed.connect(choose.bind(i))
		item.focus_entered.connect(_on_focus.bind(i))
		item.focus_neighbor_left = NodePath("../" + LETTERS[posmod(i - 1, 26)])
		item.focus_neighbor_right = NodePath("../" + LETTERS[posmod(i + 1, 26)])
		item.name = LETTERS[i]
		add_child(item)
		_buttons.append(item)
	_place()


func letter() -> String:
	return LETTERS[top]


func button_for(which: String) -> Button:
	return _buttons[LETTERS.find(which)]


## The size of the wheel; `centre` may lie below the visible part.
func fit(centre: Vector2, size_radius: float) -> void:
	reach = REACH
	hub = centre
	radius = size_radius
	_place()


## Hides the outermost letters when `box` (in this control) would cover them; a turn brings them up.
func keep_clear(box: Rect2) -> void:
	for side in [-1.0, 1.0]:
		var angle: float = side * REACH * STEP
		var spot := hub + Vector2(sin(angle), -cos(angle)) * radius
		if box.intersects(Rect2(spot - Vector2.ONE * PLATE / 2.0, Vector2.ONE * PLATE).grow(-6.0)):
			reach = REACH - 1
	_place()


## Brings a letter to the top without telling anyone (a new tile was chosen, a hint).
func show_letter(which: String, animate := true) -> void:
	_go_to(LETTERS.find(which), animate, false)


## A tap or key on a letter.
func choose(index: int) -> void:
	_go_to(index, true, true)


func _go_to(index: int, animate: bool, tell: bool) -> void:
	if index < 0:
		return
	_stop()
	var goal := _turn + wrapf(index - _turn, -13.0, 13.0)
	var changed := index != top
	top = index
	if animate and not reduced_motion and is_inside_tree() and is_visible_in_tree():
		_tween = create_tween()
		_tween.tween_method(_set_turn, _turn, goal, SETTLE_S).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_set_turn(_turn)
	else:
		_set_turn(goal)
	if tell:
		if changed:
			Feedback.play("tap", self)
		turned.emit(letter())


func _set_turn(value: float) -> void:
	_turn = value
	_place()


func _stop() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()


## Where letter `i` stands, as an angle from the top.
func _angle_of(i: int) -> float:
	return wrapf(i - _turn, -13.0, 13.0) * STEP


func _place() -> void:
	for i in _buttons.size():
		var item := _buttons[i]
		var angle := _angle_of(i)
		var shown := absf(angle) < (reach + 0.5) * STEP
		var had_focus := item.has_focus()
		item.visible = shown
		if had_focus and not shown:
			_buttons[top].grab_focus.call_deferred()
		if not shown:
			continue
		var near := clampf(1.0 - absf(angle) / STEP, 0.0, 1.0)
		var side := lerpf(PLATE, TOP_PLATE, near)
		item.size = Vector2(side, side)
		item.position = hub + Vector2(sin(angle), -cos(angle)) * radius - item.size / 2.0
		item.accessibility_description = str(TranslationServer.translate("The chosen letter")) if i == top else ""
	queue_redraw()


func _draw() -> void:
	for i in 13:
		var angle := (i * 2.0 - _turn) * STEP
		var way := Vector2(sin(angle), -cos(angle))
		if way.y < 0.35:
			draw_line(hub + way * 40.0, hub + way * (radius - RIM * 0.4), Look.RAIL_DARK, 13.0, true)
			draw_line(hub + way * 40.0, hub + way * (radius - RIM * 0.4), Look.RAIL, 8.0, true)
	draw_arc(hub, radius, PI, TAU, 96, Look.RAIL_DARK, RIM + 8.0, true)
	draw_arc(hub, radius, PI, TAU, 96, Look.RAIL, RIM, true)
	draw_arc(hub, radius - RIM * 0.5 + 5.0, PI, TAU, 96, Look.SIGN, 2.0, true)
	draw_arc(hub, radius + RIM * 0.5 - 5.0, PI, TAU, 96, Look.SIGN, 2.0, true)
	# The window at the top: what stands here is the letter on the rung.
	var crown := hub - Vector2(0, radius)
	draw_circle(crown, TOP_PLATE * 0.5 + 6.0, Look.ACCENT, true, -1.0, true)
	var tip := crown - Vector2(0, TOP_PLATE * 0.5 + 15.0)
	draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-11, 14), tip + Vector2(11, 14)]), Look.ACCENT)


## Only the rim takes touches, so the hub, the tools and the ladder keep theirs.
func _has_point(point: Vector2) -> bool:
	var far := point.distance_to(hub)
	return far > radius - RIM * 0.5 - 8.0 and far < radius + RIM * 0.5 + 8.0 and point.y < minf(hub.y + 20.0, size.y)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			Feedback.arm()
			_stop()
			_press = event.position
			_dragging = false
			_angle = _pointer(event.position)
			_speed = 0.0
		elif _press != Vector2.INF:
			var tapped := not _dragging
			_press = Vector2.INF
			_dragging = false
			if tapped:
				choose(posmod(roundi(_turn + _pointer(event.position) / STEP), 26))
			else:
				_release()
		accept_event()
	elif event is InputEventMouseMotion and _press != Vector2.INF:
		if not _dragging and event.position.distance_to(_press) < DRAG_START:
			return
		_dragging = true
		var now := _pointer(event.position)
		var moved := wrapf(now - _angle, -PI, PI) / STEP
		_angle = now
		_speed = lerpf(_speed, moved, 0.5)
		_set_turn(_turn - moved)
		_announce(posmod(roundi(_turn), 26))
		accept_event()


## Rolls on a little after a quick drag, then stops on a letter.
func _release() -> void:
	var goal := roundi(_turn - clampf(_speed * 4.0, -6.0, 6.0))
	_go_to(posmod(goal, 26), true, true)


func _pointer(point: Vector2) -> float:
	var way := point - hub
	return atan2(way.x, -way.y)


func _announce(index: int) -> void:
	if index == top:
		return
	top = index
	Feedback.play("tap", self)
	turned.emit(letter())


## Keyboard and screen-reader focus near the end of the arc brings the next letters into reach.
func _on_focus(index: int) -> void:
	if _press == Vector2.INF and absf(_angle_of(index)) > (reach - 0.6) * STEP:
		_stop()
		_set_turn(_turn + _angle_of(index) / STEP * 0.5)


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		_press = Vector2.INF
		_dragging = false
