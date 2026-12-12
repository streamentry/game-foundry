# Store screenshot capture: renders the real main scene offscreen at a store
# size and saves PNGs. Run from the game directory:
#   Godot --path games/<slug> --script <abs>/capture.gd -- <out_dir> <w> <h> <logical_w> <logical_h>
# Shots: 01 board 1 two hint steps in (real play: each step is the game's own
# Hint pressed twice, which fills one move), 02 after real taps on the board
# area (or 12 real moves via qa_play_moves for swipe games), 03 a help/rules
# panel when the game has one. The settings switches (Reduce motion, Sound, ...)
# are left out of store shots. Progress saved by the taps is removed after.
extends SceneTree

## Hint steps before shot 01. Single-decision games (one cut, one shot, one find)
## would be solved by a hint, so they show the untouched board; picture games take
## more steps so the picture starts to show.
const HINT_STEPS := {"good-eye": 0, "odd-bloom": 0, "quiet-shot": 0,
	"nonogram-canvas": 6, "loop-lantern": 5}

var vp: SubViewport
var out := ""

func _initialize() -> void:
	call_deferred("_run")

func _snap(name: String) -> void:
	for i in 8:
		await process_frame
	# Let intro/feedback motion (≤1.1 s) settle so shots show the resting state.
	await create_timer(1.4).timeout
	# A store shot shows the resting screen: no keyboard focus ring left on a button.
	vp.gui_release_focus()
	await process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(out.path_join(name + ".png"))

func _tap(pos: Vector2) -> void:
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = pos
		ev.global_position = pos
		vp.push_input(ev, true)
		await process_frame

func _find_button(node: Node, words: Array) -> BaseButton:
	if node is Button and node.is_visible_in_tree():
		var t: String = node.text.to_lower()
		for w in words:
			if t.contains(w):
				return node
	for child in node.get_children():
		var hit := _find_button(child, words)
		if hit:
			return hit
	return null

func _hide_switches(node: Node) -> void:
	if node is CheckButton:
		node.visible = false
	for child in node.get_children():
		_hide_switches(child)

func _hint_steps(app: Node, steps: int) -> void:
	for i in steps:
		var hint := _find_button(app, ["hint"])
		if hint == null or hint.disabled:
			return
		for press in 2:
			hint.emit_signal("pressed")
			for f in 4:
				await process_frame

func _wipe_saves() -> void:
	var dir := DirAccess.open("user://")
	if dir == null:
		return
	for f in dir.get_files():
		dir.remove(f)

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	var size := Vector2i(int(a[1]), int(a[2]))
	var logical := Vector2i(int(a[3]), int(a[4]))
	DirAccess.make_dir_recursive_absolute(out)
	_wipe_saves()
	vp = SubViewport.new()
	vp.size = size
	vp.size_2d_override = logical
	vp.size_2d_override_stretch = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.gui_embed_subwindows = true
	root.add_child(vp)
	var app: Node = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	vp.add_child(app)
	_hide_switches(app)
	var slug := ProjectSettings.globalize_path("res://").trim_suffix("/").get_file()
	await _hint_steps(app, int(HINT_STEPS.get(slug, 2)))
	await _snap("01")
	var w := float(logical.x)
	var h := float(logical.y)
	if app.has_method("qa_play_moves"):
		# Swipe games: taps do not move tiles, so play real moves through the
		# game's own move path for a populated mid-game shot.
		if app.has_method("qa_reset"):
			app.call("qa_reset", 20261129)
		app.call("qa_play_moves", 12)
	else:
		for p in [Vector2(0.38, 0.40), Vector2(0.62, 0.40), Vector2(0.50, 0.48), Vector2(0.38, 0.52)]:
			await _tap(Vector2(w * p.x, h * p.y))
	await _snap("02")
	var help := _find_button(app, ["how to", "rules", "help", "guide", "?"])
	if help:
		help.emit_signal("pressed")
		await _snap("03")
	_wipe_saves()
	quit(0)
