extends Node2D
const Crowd = preload("res://crowd.gd")
const Street = preload("res://street.gd")
const Soundscape = preload("res://soundscape.gd")
const PAPER := Color("#f4e8d0")
const SAGE := Color("#b9d8aa")
const CORAL := Color("#ff7b91")
var model := Crowd.new()
var audio := Soundscape.new()
var started := false
var paused := false
var reduced_motion := false
var holding := false
var touch_index := -1
var target := Vector2.ZERO
var run_number := 0
var wave_time := 0.0
var wave_origin := Vector2.ZERO
var wave_extent := 0.0
var conversion_flash := 0.0
var notice := ""
var notice_time := 0.0
var hud: Label
var prompt: Label
var modal_title: Label
var modal_body: Label
var release_button: Button
var pause_button: Button
var restart_button: Button
var pace_button: Button
var motion_button: Button
var sound_button: Button
var finish_button: Button
var last_positions := PackedVector2Array()
var walking := false
var visual_time := 0.0

func _ready() -> void:
	add_child(audio)
	var title := make_label(Vector2(24, 8), Vector2(500, 52), 41, "UNFOLLOW")
	title.add_theme_color_override("font_color", PAPER)
	var location_label := make_label(Vector2(26, 60), Vector2(500, 30), 19, "BANGKOK  /  AFTER THE RAIN")
	location_label.add_theme_color_override("font_color", SAGE)
	hud = make_label(Vector2(26, 87), Vector2(500, 34), 24, "")
	prompt = make_label(Vector2(26, 1120), Vector2(668, 44), 25, "")
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_button = make_button(Vector2(548, 21), Vector2(146, 92), "Pause", toggle_pause)
	release_button = make_button(Vector2(24, 1170), Vector2(672, 90), "Let go", release_group)
	modal_title = make_label(Vector2(52, 408), Vector2(616, 76), 42, "")
	modal_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	modal_body = make_label(Vector2(70, 490), Vector2(580, 116), 28, "")
	modal_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	modal_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pace_button = make_button(Vector2(74, 620), Vector2(572, 86), "Pace: normal", toggle_pace)
	motion_button = make_button(Vector2(74, 718), Vector2(572, 86), "Effects: full", toggle_motion)
	sound_button = make_button(Vector2(74, 816), Vector2(572, 86), "Sound: on", toggle_sound)
	restart_button = make_button(Vector2(74, 914), Vector2(572, 86), "Walk again", restart)
	finish_button = make_button(Vector2(74, 1012), Vector2(572, 78), "End walk", finish_walk)
	restart()

func make_label(pos: Vector2, dimensions: Vector2, font_size: int, value: String) -> Label:
	var label := Label.new()
	label.position = pos
	label.size = dimensions
	label.text = value
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", PAPER)
	add_child(label)
	return label

func make_button(pos: Vector2, dimensions: Vector2, value: String, action: Callable) -> Button:
	var button := Button.new()
	button.position = pos
	button.custom_minimum_size = dimensions
	button.size = dimensions
	button.text = value
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 31)
	button.add_theme_color_override("font_color", PAPER)
	button.add_theme_color_override("font_hover_color", PAPER)
	button.add_theme_color_override("font_pressed_color", PAPER)
	button.add_theme_color_override("font_disabled_color", Color("#a6b1ae"))
	for state in ["normal", "hover", "pressed", "disabled"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color("#344e48") if state == "normal" else Color("#45655a")
		if state == "disabled":
			box.bg_color = Color("#2c393c")
		box.set_corner_radius_all(18)
		box.set_border_width_all(2)
		box.border_color = Color("#6c8b7a")
		button.add_theme_stylebox_override(state, box)
	button.pressed.connect(action)
	add_child(button)
	return button

func restart() -> void:
	model.reset(42 + run_number)
	run_number += 1
	model.populate()
	last_positions = model.positions.duplicate()
	walking = false
	visual_time = 0.0
	started = false
	paused = false
	wave_time = 0.0
	conversion_flash = 0.0
	notice_time = 0.0
	audio.suspend()
	audio.started = false
	cancel_input()
	update_ui()

func finish_walk() -> void:
	if model.finished():
		return
	model.finish_walk()
	paused = false
	cancel_input()
	audio.suspend()
	audio.started = false
	update_ui()

func cancel_input() -> void:
	holding = false
	touch_index = -1

func toggle_pause() -> void:
	if model.finished():
		return
	paused = not paused
	cancel_input()
	if paused:
		audio.suspend()
	elif started:
		audio.begin()
	update_ui()

func toggle_pace() -> void:
	model.gentle = not model.gentle
	update_ui()

func toggle_motion() -> void:
	reduced_motion = not reduced_motion
	wave_time = 0.0
	conversion_flash = 0.0
	update_ui()

func toggle_sound() -> void:
	audio.set_enabled(not audio.enabled)
	if paused:
		audio.suspend()
	update_ui()

func begin_walk() -> void:
	if not started:
		started = true
		audio.begin()

func release_group() -> void:
	if paused or model.finished() or not started:
		return
	var old_radius: float = model.radius()
	var count: int = model.release()
	if count == 0:
		return
	wave_origin = model.player
	wave_extent = old_radius + minf(185.0, float(count) * 4.0)
	wave_time = 0.85
	audio.release_sound()
	notice = "The street opens up."
	notice_time = 2.4
	update_ui()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
		cancel_input()
		if started and not paused and not model.finished():
			toggle_pause()

func _input(event: InputEvent) -> void:
	# Release even when the pointer ends over a UI control.
	if event is InputEventScreenTouch and not event.pressed and event.index == touch_index:
		cancel_input()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and touch_index == -1:
		holding = false

func street_touch(pos: Vector2) -> bool:
	return pos.y >= 168.0 and pos.y < 1106.0

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE, KEY_P:
				toggle_pause()
			KEY_R:
				restart()
			KEY_SPACE:
				release_group()
	if paused or model.finished():
		return
	if event is InputEventScreenTouch and event.pressed:
		if touch_index == -1 and street_touch(event.position):
			touch_index = event.index
			holding = true
			target = event.position
			begin_walk()
	elif event is InputEventScreenDrag and event.index == touch_index:
		target = event.position
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if touch_index == -1 and street_touch(event.position):
			holding = true
			target = event.position
			begin_walk()
	elif event is InputEventMouseMotion and holding and touch_index == -1:
		target = event.position

func _physics_process(delta: float) -> void:
	if not paused and not model.finished():
		var direction := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
		direction += Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
		if holding:
			direction = (target - model.player).limit_length(35.0) / 35.0
		if not direction.is_zero_approx():
			begin_walk()
		if started:
			var old_conversions: int = model.conversions
			var old_overloads: int = model.overloads
			var old_player: Vector2 = model.player
			last_positions = model.positions.duplicate()
			model.step(delta, direction)
			walking = model.player.distance_squared_to(old_player) > 0.01
			visual_time += delta
			if model.conversions > old_conversions:
				conversion_flash = 0.32
				audio.conversion()
			if model.overloads > old_overloads:
				notice = "Too much attention. Try letting go."
				notice_time = 3.0
			audio.update_pressure(model.pressure, minf(1.0, float(model.freed) / 70.0))
			if model.finished():
				cancel_input()
				audio.suspend()
				audio.started = false
		wave_time = maxf(0.0, wave_time - delta)
		conversion_flash = maxf(0.0, conversion_flash - delta)
		notice_time = maxf(0.0, notice_time - delta)
	update_ui()
	queue_redraw()

func update_ui() -> void:
	var ended: bool = model.finished()
	var seconds := maxi(0, ceili(Crowd.RUN_SECONDS - model.elapsed))
	hud.text = "%02ds   ·   With you: %d" % [seconds, model.followers]
	pause_button.text = "Resume" if paused else "Pause"
	pause_button.disabled = ended
	release_button.disabled = not started or paused or ended or model.followers == 0 or model.recovery > 0.0
	release_button.text = "Making room…" if model.recovery > 0.0 and not ended else ("Let go  ·  %d" % model.followers if model.followers > 0 else "Let go")
	if not started:
		prompt.text = "Hold the street to walk"
	elif ended:
		prompt.text = "The street goes on."
	elif paused:
		prompt.text = "Take your time."
	elif model.recovery > 0.0:
		prompt.text = "People are finding their own way"
	elif notice_time > 0.0:
		prompt.text = notice
	elif model.pressure >= 72.0:
		prompt.text = "Attention is high · Let go"
	elif model.followers > 0:
		prompt.text = "Grow the circle, or let go"
	else:
		prompt.text = "Keep walking"
	var show_modal := paused or ended
	modal_title.visible = show_modal
	modal_body.visible = show_modal
	restart_button.visible = show_modal
	finish_button.visible = paused and started
	pace_button.visible = paused
	motion_button.visible = paused
	sound_button.visible = paused
	restart_button.text = "Walk again" if ended else "Start over"
	if ended:
		modal_title.text = "The street goes on."
		modal_body.text = "%d people went their own way.\nNothing to collect. Nothing to lose." % model.freed
	elif paused:
		modal_title.text = "A moment of your own"
		modal_body.text = "Resume or end your walk.\nYour time is yours."
	pace_button.text = "Pace: gentle" if model.gentle else "Pace: normal"
	motion_button.text = "Effects: reduced" if reduced_motion else "Effects: full"
	sound_button.text = "Sound: on" if audio.enabled else "Sound: off"

func _draw() -> void:
	var warmth := minf(1.0, float(model.freed) / 65.0)
	Street.ground(self, warmth, model.arrived, visual_time if not reduced_motion else 0.0)
	var radius: float = model.radius()
	draw_circle(model.player, radius, Color(0.72, 0.85, 0.66, 0.12))
	draw_arc(model.player, radius, 0.0, TAU, 64, Color(0.72, 0.85, 0.66, 0.65), 2.0, true)
	if not reduced_motion and conversion_flash > 0.0:
		draw_arc(model.player, radius + (0.32 - conversion_flash) * 70.0, 0.0, TAU, 64, Color(0.78, 0.96, 0.85, conversion_flash), 3.0, true)
	if not reduced_motion and wave_time > 0.0:
		var progress := 1.0 - wave_time / 0.85
		var ring := lerpf(20.0, wave_extent, progress)
		draw_arc(wave_origin, ring, 0.0, TAU, 80, Color(0.89, 0.98, 0.78, 1.0 - progress), 5.0 * (1.0 - progress) + 1.0, true)
	var order: Array[int] = []
	for i in model.positions.size():
		order.append(i)
	order.append(-1)
	order.sort_custom(func(a: int, b: int) -> bool:
		var ay: float = model.player.y if a == -1 else model.positions[a].y
		var by: float = model.player.y if b == -1 else model.positions[b].y
		return ay < by if ay != by else a < b
	)
	for i in order:
		if i == -1:
			Street.person(self, model.player, Crowd.FREE, 0, true, visual_time if walking and not reduced_motion else 0.0)
		else:
			var moving: bool = i >= last_positions.size() or model.positions[i].distance_squared_to(last_positions[i]) > 0.01
			Street.person(self, model.positions[i], model.states[i], i, false, visual_time if moving and not reduced_motion else 0.0)
	# HUD stays still, even in a noisy street.
	draw_rect(Rect2(0, 0, 720, 168), Street.INK)
	draw_rect(Rect2(24, 145, 672, 10), Color("#415052"))
	draw_rect(Rect2(24, 145, 672.0 * model.pressure / 100.0, 10), SAGE.lerp(CORAL, model.pressure / 100.0))
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(26, 138), "Attention", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, PAPER)
	draw_rect(Rect2(0, 1106, 720, 174), Street.INK)
	if paused or model.finished():
		draw_rect(Rect2(0, 168, 720, 938), Color(0.05, 0.09, 0.1, 0.85))
		draw_rect(Rect2(42, 386, 636, 716), Color("#293e40"))
