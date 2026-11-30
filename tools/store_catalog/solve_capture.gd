# Solve reward frames (QA checklist A6): loads the real main scene at a phone canvas, solves
# board 1 by pressing the game's own Hint button (every board is solvable by hints alone —
# tests/test_hints.gd), and saves frames 0.0, 0.3, 0.7 and 1.5 s after the solving move.
# Run from the game directory:
#   Godot --path games/<slug> --windowed --resolution 200x200 --script <abs>/solve_capture.gd -- <out_dir>
# Prints "SOLVE <presses>" or "NOSOLVE <presses>".
extends SceneTree

const LOGICAL := Vector2i(414, 896)
var vp: SubViewport
var out := ""


func _initialize() -> void:
	call_deferred("_run")


func _wipe_saves() -> void:
	var dir := DirAccess.open("user://")
	if dir == null:
		return
	for f in dir.get_files():
		dir.remove(f)


func _find(node: Node, words: Array) -> BaseButton:
	if node is BaseButton and node.is_visible_in_tree() and not node.disabled:
		var t := str(node.get("text")).to_lower()
		for w in words:
			if t == w or t.begins_with(w):
				return node
	for child in node.get_children():
		var hit := _find(child, words)
		if hit:
			return hit
	return null


func _texts(node: Node, acc: PackedStringArray) -> void:
	if node is Label and node.is_visible_in_tree():
		acc.append(str(node.text).to_lower())
	for child in node.get_children():
		_texts(child, acc)


## Labels that already mention a win word before any move (help text such as "every completed
## word...") are the baseline; only a new one counts as the solved message.
var baseline := {}


func _win_lines(app: Node) -> Array:
	var acc: PackedStringArray = []
	_texts(app, acc)
	var hits: Array = []
	for t in acc:
		if t.begins_with("look at") or t.contains("hint again"):
			continue  # a hint's own explanation ("its island is complete"), not the solved message
		if t.contains("solved") or t.contains("complete") or t.contains("well done") \
				or t.contains("cleared") or t.contains("found it") or t.begins_with("passed."):
			hits.append(t)
	return hits


func _solved(app: Node) -> bool:
	for t in _win_lines(app):
		if not baseline.has(t):
			return true
	return false


func _save(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(out.path_join(name + ".png"))


func _run() -> void:
	out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	_wipe_saves()
	vp = SubViewport.new()
	vp.size = LOGICAL * 2
	vp.size_2d_override = LOGICAL
	vp.size_2d_override_stretch = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.gui_embed_subwindows = true
	root.add_child(vp)
	var app: Node = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	vp.add_child(app)
	for i in 30:
		await process_frame
	await create_timer(1.2).timeout
	for t in _win_lines(app):
		baseline[t] = true
	var presses := 0
	var last_texts := PackedStringArray()
	while presses < 400:
		var hint := _find(app, ["hint"])
		if hint == null:
			break
		hint.emit_signal("pressed")
		presses += 1
		for i in 3:
			await process_frame
		# Games where a second control commits the move. Quiet Shot fires after each hint;
		# Good Eye cuts only once Hint stops changing anything (the line is at its best split).
		var texts := PackedStringArray()
		_texts(app, texts)
		var commit := _find(app, ["fire once"])
		if commit == null and texts == last_texts:
			commit = _find(app, ["cut"])
		last_texts = texts
		if commit:
			commit.emit_signal("pressed")
			for i in 3:
				await process_frame
		if _solved(app):
			break
	if not _solved(app):
		print("NOSOLVE %d" % presses)
		_wipe_saves()
		quit(0)
		return
	await _save("solve_0.0")
	await create_timer(0.3).timeout
	await _save("solve_0.3")
	await create_timer(0.4).timeout
	await _save("solve_0.7")
	await create_timer(0.8).timeout
	await _save("solve_1.5")
	print("SOLVE %d" % presses)
	_wipe_saves()
	quit(0)
