extends SceneTree

const Rules = preload("res://scripts/rules.gd")
const SAVE = "user://tile_relay_v1.cfg"
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)

func clear_save() -> void:
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))

func spawn() -> Node:
	var scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	return scene

func discard(scene: Node) -> void:
	scene.queue_free()
	await process_frame

func wait_for_tween(tw: Tween) -> void:
	var done := false
	tw.finished.connect(func(): done = true)
	var timeout := create_timer(3.0)
	while not done and timeout.time_left > 0.0:
		await process_frame

func play_pair(scene: Node, pair: Array) -> void:
	scene.tap(int(pair[0]))
	scene.tap(int(pair[1]))

func run() -> void:
	clear_save()
	root.size = Vector2i(414, 896)
	var scene = await spawn()
	var trace = scene.trace
	var stamp: Label = scene.stamp
	await process_frame

	check(trace.mouse_filter == Control.MOUSE_FILTER_IGNORE, "route overlay ignores mouse input")
	check(not stamp.visible, "ALL CLEAR stamp hidden at start")

	# Motion on: the first solution pair draws a route that fades out.
	var pair: Array = scene.boards[scene.index]["solution"][0]
	var route: Array = Rules.route(scene.grid, int(pair[0]), int(pair[1]))
	check(not route.is_empty(), "first solution pair has a route")
	play_pair(scene, pair)
	check(trace.points.size() == route.size(), "trace has one point per route cell")
	var points_match := true
	for i in range(min(route.size(), trace.points.size())):
		var c: Button = scene.cells[int(route[i])]
		if not trace.points[i].is_equal_approx(c.position + c.size / 2.0):
			points_match = false
	check(points_match, "trace points are the cell centres of the route")
	check(trace.tween != null, "motion on: route fade tween created")
	var tw: Tween = trace.tween
	if tw != null:
		await wait_for_tween(tw)
	check(trace.modulate.a == 0.0, "route fade ends at alpha exactly 0")
	check(trace.points.is_empty(), "route points cleared after fade")

	# Reduce motion on: the next route stays static until the next tap.
	scene.toggle_reduce()
	check(scene.reduced_motion, "reduce motion toggled on")
	check(scene.reduce_button.text == "Reduce motion: On", "reduce motion button shows On")
	pair = scene.boards[scene.index]["solution"][1]
	route = Rules.route(scene.grid, int(pair[0]), int(pair[1]))
	play_pair(scene, pair)
	check(trace.tween == null, "reduced motion creates no tween")
	check(trace.modulate.a == 1.0, "reduced motion keeps route fully visible")
	check(trace.points.size() == route.size() and not trace.points.is_empty(), "reduced motion keeps route points")

	# Remaining pairs clear the board: stamp appears at rest scale.
	var solution: Array = scene.boards[scene.index]["solution"]
	for i in range(2, solution.size()):
		play_pair(scene, solution[i])
	check(scene.grid.count(0) == 36, "board fully cleared")
	check(stamp.visible, "ALL CLEAR stamp visible when board cleared")
	check(stamp.scale == Vector2.ONE, "stamp at rest scale with reduced motion")
	for _f in range(3):
		await process_frame
	check(absf(stamp.rotation - deg_to_rad(-6.0)) < 0.001, "stamp keeps its -6 degree tilt after layout")
	check(stamp.scale == Vector2.ONE, "layout keeps stamp at rest scale")
	var layer_rect := Rect2(Vector2.ZERO, stamp.get_parent().size)
	check(layer_rect.has_point(stamp.position + stamp.size / 2.0) and stamp.position.x >= 0.0, "stamp centred over the board")

	scene.restart()
	check(not stamp.visible, "stamp hidden after restart")
	check(trace.points.is_empty(), "route trace cleared after restart")

	# Reduce motion persists across launches.
	await discard(scene)
	scene = await spawn()
	check(scene.reduced_motion, "reduce motion persisted across launches")
	await discard(scene)
	clear_save()

	print("route trace checks=%d failed=%d" % [checks, failures])
	if failures == 0:
		print("PASS route trace, ALL CLEAR stamp, reduce motion")
	quit(1 if failures > 0 else 0)
