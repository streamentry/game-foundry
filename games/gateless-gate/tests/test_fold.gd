extends SceneTree
## "Playable without scrolling" audit (headless). Shared mindful-mechanics kit;
## copy unchanged into games/<slug>/tests/test_fold.gd.
## Requires: board Controls in group "board"; the controls needed to play the
## board (e.g. name buttons, steer buttons, Sweep, Absorb) in group "primary".
## Rule at 100% text, every viewport: every "board" and "primary" control lies
## fully inside the first screen with every ScrollContainer at scroll 0.
## Rule at 150% text: on every viewport the board's top edge is on screen and
## at least 40% of the board's height is visible without scrolling.
## Both rules are checked twice: in the first-run state (any first-run overlay
## and its dismiss button, which must be in group "primary", fully on screen)
## and, when the main scene implements capture_play_state(), after calling it.

const SIZES: Array = [
	Vector2i(320, 568), Vector2i(375, 812), Vector2i(414, 896), Vector2i(768, 1024), Vector2i(1024, 1366),
	Vector2i(568, 320), Vector2i(812, 375), Vector2i(896, 414), Vector2i(1024, 768), Vector2i(1366, 1024),
]
const SLACK: float = 0.5

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	call_deferred("_run")


func _visible_in_group(app: Node, group: String) -> Array:
	var out: Array = []
	for n in app.get_tree().get_nodes_in_group(group):
		if n is Control and app.is_ancestor_of(n) and (n as Control).is_visible_in_tree():
			out.append(n)
	return out


func _inside(r: Rect2, size: Vector2i) -> bool:
	return r.position.x >= -SLACK and r.position.y >= -SLACK and r.end.x <= size.x + SLACK and r.end.y <= size.y + SLACK


func _run() -> void:
	var scene: PackedScene = load(ProjectSettings.get_setting("application/run/main_scene"))
	for size in SIZES:
		for scale in [1.0, 1.5]:
			var vp := SubViewport.new()
			vp.size = size
			vp.gui_embed_subwindows = true
			root.add_child(vp)
			var app: Node = scene.instantiate()
			vp.add_child(app)
			for i in 3:
				await process_frame
			if app.has_method("apply_text_scale"):
				app.call("apply_text_scale", scale)
			for i in 4:
				await process_frame
			_check(app, size, scale, "%dx%d @%d%% first-run" % [size.x, size.y, int(scale * 100.0)])
			expect(app.has_method("capture_play_state"), "main scene implements capture_play_state")
			if app.has_method("capture_play_state"):
				app.call("capture_play_state")
				for i in 4:
					await process_frame
				_check(app, size, scale, "%dx%d @%d%% play" % [size.x, size.y, int(scale * 100.0)])
			vp.queue_free()
			await process_frame
	await process_frame
	var dir := DirAccess.open("user://")
	if dir != null:
		for f in dir.get_files():
			dir.remove(f)
	print("Fold audit: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check(app: Node, size: Vector2i, scale: float, tag: String) -> void:
	var boards: Array = _visible_in_group(app, "board")
	expect(boards.size() >= 1, "%s: a visible board control exists" % tag)
	if scale == 1.0:
		for c in boards + _visible_in_group(app, "primary"):
			var r: Rect2 = (c as Control).get_global_rect()
			expect(_inside(r, size), "%s: '%s' fully on the first screen (%.0f,%.0f %.0fx%.0f)" % [tag, c.name, r.position.x, r.position.y, r.size.x, r.size.y])
		expect(_visible_in_group(app, "primary").size() >= 1, "%s: at least one 'primary' control" % tag)
	else:
		for c in boards:
			var r: Rect2 = (c as Control).get_global_rect()
			var shown: float = clampf(minf(r.end.y, size.y) - maxf(r.position.y, 0.0), 0.0, r.size.y)
			expect(r.position.y < size.y and r.size.y > 0.0 and shown / r.size.y >= 0.4,
				"%s: '%s' at least 40%% visible without scrolling (%.0f of %.0f px)" % [tag, c.name, shown, r.size.y])
