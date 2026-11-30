# QA screenshots (checklist U5 size sweep, A1 style, A2/X1 grayscale, Z4 pseudo-locale):
# renders the real main scene offscreen at 2x and saves PNGs. Run from the game directory:
#   Godot --path games/<slug> --windowed --resolution 200x200 --script <abs>/qa_capture.gd -- <out_dir>
# Each shot uses the canvas the real phone gets (see _canvas). Shots: se_play (375x667 after taps), se_gray (same, grayscale), x_launch (414x896),
# max_launch (440x956), se_large (375x667, Larger text), se_pseudo (375x667, Larger text,
# every UI string 30% longer from i18n/strings.csv). Saves made by the taps are removed.
extends SceneTree

const SCALE := 2
const Display = preload("res://scripts/display.gd")
var out := ""


func _initialize() -> void:
	call_deferred("_run")


func _wipe_saves() -> void:
	var dir := DirAccess.open("user://")
	if dir == null:
		return
	for f in dir.get_files():
		dir.remove(f)


func _viewport(logical: Vector2i) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = logical * SCALE
	vp.size_2d_override = logical
	vp.size_2d_override_stretch = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.gui_embed_subwindows = true
	root.add_child(vp)
	return vp


func _settle() -> void:
	for i in 8:
		await process_frame
	await create_timer(1.4).timeout
	await RenderingServer.frame_post_draw


func _save(vp: SubViewport, name: String, gray := false) -> void:
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(out.path_join(name + ".png"))
	if gray:
		var g := img.duplicate()
		g.convert(Image.FORMAT_L8)
		g.convert(Image.FORMAT_RGB8)
		g.save_png(out.path_join(name.replace("play", "gray") + ".png"))


func _tap(vp: SubViewport, pos: Vector2) -> void:
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = pos
		ev.global_position = pos
		vp.push_input(ev, true)
		await process_frame


## The canvas a phone of `points` gets under the projects' stretch rule (base 414x896,
## canvas_items + expand): the base size grows along the wider axis, never shrinks.
func _canvas(points: Vector2i) -> Vector2i:
	var base := Vector2(414, 896)
	var p := Vector2(points)
	if p.y / p.x < base.y / base.x:
		return Vector2i(roundi(base.y * p.x / p.y), int(base.y))
	return Vector2i(int(base.x), roundi(base.x * p.y / p.x))


func _shot(name: String, points: Vector2i, taps := false, gray := false) -> void:
	var logical := _canvas(points)
	_wipe_saves()
	var vp := _viewport(logical)
	var app: Node = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	vp.add_child(app)
	await _settle()
	if taps:
		for p in [Vector2(0.38, 0.40), Vector2(0.62, 0.40), Vector2(0.50, 0.48), Vector2(0.38, 0.52)]:
			await _tap(vp, Vector2(logical.x * p.x, logical.y * p.y))
		await _settle()
	_save(vp, name, gray)
	vp.queue_free()
	await process_frame


func _pseudo() -> Translation:
	var file := FileAccess.open("res://i18n/strings.csv", FileAccess.READ)
	if file == null:
		return null
	file.get_csv_line()
	var t := Translation.new()
	t.locale = "zz"
	while not file.eof_reached():
		var row := file.get_csv_line()
		if row.size() < 2 or row[0] == "":
			continue
		var words: PackedStringArray = []
		for w in row[1].split(" "):
			words.append(w if w.contains("%") or w.length() < 2 else w + "m".repeat(ceili(w.length() * 0.3)))
		t.add_message(row[0], "‹" + " ".join(words) + "›")
	return t


func _run() -> void:
	out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	await _shot("se_play", Vector2i(375, 667), true, true)
	await _shot("x_launch", Vector2i(414, 896))
	await _shot("max_launch", Vector2i(440, 956))
	Display.set_large_text(true)
	await _shot("se_large", Vector2i(375, 667))
	var t := _pseudo()
	if t != null:
		TranslationServer.add_translation(t)
		TranslationServer.set_locale("zz")
		await _shot("se_pseudo", Vector2i(375, 667))
		TranslationServer.set_locale("en")
	Display.clear_saved()
	_wipe_saves()
	quit(0)
