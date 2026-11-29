extends Node2D
const Crowd = preload("res://crowd.gd")
var model := Crowd.new()
var elapsed := 0.0
var holding := false
var target := Vector2.ZERO
var touch_index := -1
var hud: Label
var release_button: Button
var restart_button: Button

func _ready() -> void:
	hud = Label.new()
	hud.position = Vector2(20, 12)
	hud.add_theme_font_size_override("font_size", 25)
	add_child(hud)
	release_button = Button.new()
	release_button.text = "Release"
	release_button.position = Vector2(450, 62)
	release_button.size = Vector2(120, 48)
	release_button.pressed.connect(model.release)
	add_child(release_button)
	restart_button = Button.new()
	restart_button.text = "Restart"
	restart_button.position = Vector2(580, 62)
	restart_button.size = Vector2(120, 48)
	restart_button.pressed.connect(restart)
	add_child(restart_button)
	restart()

func restart() -> void:
	model.reset()
	elapsed = 0.0
	holding = false
	touch_index = -1
	for i in 25:
		model.add_npc(Vector2(50 + (i % 5) * 150, 140 + (i / 5.0) * 140))

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and touch_index == -1:
			touch_index = event.index
			holding = true
			target = event.position
		elif not event.pressed and event.index == touch_index:
			touch_index = -1
			holding = false
	elif event is InputEventScreenDrag and event.index == touch_index:
		target = event.position
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		holding = event.pressed
		target = event.position
	elif event is InputEventMouseMotion and holding and touch_index == -1:
		target = event.position
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE:
			model.release()
		elif event.keycode == KEY_R:
			restart()

func _physics_process(delta: float) -> void:
	if elapsed < 60.0:
		var direction := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
		direction += Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
		if holding:
			direction = (target - model.player).limit_length(30.0) / 30.0
		model.step(delta, direction)
		elapsed += delta
	hud.text = "UNFOLLOW    %02ds    Released: %d\nAttention: %d%%    Following: %d" % [maxi(0, ceili(60.0 - elapsed)), model.freed, int(model.pressure), model.followers]
	if elapsed >= 60.0:
		hud.text += "    |    Run ended"
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(0, 0, 720, 960), Color("#16202b"))
	for x in range(0, 720, 120):
		draw_line(Vector2(x, 120), Vector2(x, 960), Color("#273846"), 2)
	for y in range(120, 960, 120):
		draw_line(Vector2(0, y), Vector2(720, y), Color("#273846"), 2)
	draw_circle(model.player, model.radius(), Color(0.72, 0.85, 0.66, 0.20))
	draw_arc(model.player, model.radius(), 0, TAU, 64, Color("#b9d8aa"), 2, true)
	for i in model.positions.size():
		var p: Vector2 = model.positions[i]
		match model.states[i]:
			Crowd.SEEK:
				draw_rect(Rect2(p - Vector2(5, 5), Vector2(10, 10)), Color("#ff527d"))
			Crowd.FOLLOW:
				draw_circle(p, 5, Color("#58d6e8"))
			Crowd.FREE:
				draw_circle(p, 4, Color("#b9d8aa"), false, 2)
	draw_circle(model.player, 10, Color("#f4e8d0"))
