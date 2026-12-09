extends RefCounted
## Play juice for Ledger: the pitched line chime, the balance sweep and the number that
## arcs from tray to square. Presentation only; state lives in main.gd (host `g`).
const P = preload("res://scripts/palette.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Flow = preload("res://scripts/flow.gd")

const FLY_S := 0.26
const CHIME_VOICES := 3
const INK_KEYS: Array[String] = ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]

var g: Control
var chime_players: Array = []
var _next_chime := 0


func _init(owner: Control) -> void:
	g = owner
	for i in CHIME_VOICES:
		var player := AudioStreamPlayer.new()
		g.add_child(player)
		chime_players.append(player)


## A line's balance sweep without the kit's flat chime: main plays its own pitched one.
func sweep_line(e: int) -> void:
	Feedback.load_settings()
	var was: bool = Feedback.sound_on
	Feedback.sound_on = false
	g.motion.sweep(g.grid.equation_controls(e))
	Feedback.sound_on = was


## The chime for the k-th balanced line on this page, one pentatonic step higher each time.
func chime(k: int) -> void:
	Feedback.load_settings()
	if Feedback.haptics_on:
		Feedback._vibrate("chime", g)
	if not Feedback.sound_on or DisplayServer.get_name() == "headless" or chime_players.is_empty():
		return
	var player: AudioStreamPlayer = chime_players[_next_chime % chime_players.size()]
	_next_chime += 1
	player.stream = Feedback.stream("chime")
	player.pitch_scale = Flow.ladder_pitch(k)
	player.play()


## The written number arcs from its tray tile into the square, then the square pops.
func fly_tile(t: int, b: int) -> void:
	var to: Control = g._cell_control(b)
	if not g._animated() or t < 0 or t >= g.tiles.size() or to == null:
		g.motion.pop(to)
		return
	var from: Control = g.tiles[t]
	if not (from.is_visible_in_tree() and to.is_visible_in_tree()):
		g.motion.pop(to)
		return
	var ghost := Label.new()
	ghost.text = from.text
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ghost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ghost.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ghost.add_theme_font_override("font", g.f_serif_bold)
	ghost.add_theme_font_size_override("font_size", g.grid._font_px())
	ghost.add_theme_color_override("font_color", P.NAVY)
	ghost.size = to.size
	ghost.pivot_offset = to.size / 2.0
	g.fx_layer.add_child(ghost)
	var start: Vector2 = from.global_position + (from.size - to.size) / 2.0
	var dest: Vector2 = to.global_position
	var lift := Vector2(0.0, -minf(90.0, 30.0 + start.distance_to(dest) * 0.25))
	var ctrl := (start + dest) / 2.0 + lift
	ghost.global_position = start
	ghost.scale = Vector2(0.8, 0.8)
	for key in INK_KEYS:
		to.add_theme_color_override(key, Color(0, 0, 0, 0))
	var arc := func(u: float) -> void:
		if is_instance_valid(ghost):
			ghost.global_position = start.lerp(ctrl, u).lerp(ctrl.lerp(dest, u), u)
	var tw := g.create_tween()
	tw.tween_method(arc, 0.0, 1.0, FLY_S).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(ghost, "scale", Vector2(1.18, 1.18), FLY_S * 0.55).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(_land.bind(ghost, to))


func _land(ghost: Control, to: Control) -> void:
	if is_instance_valid(ghost):
		ghost.queue_free()
	if is_instance_valid(to) and to.is_inside_tree():
		g._render()
		g.motion.pop(to)
