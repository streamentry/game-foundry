extends SceneTree
## Plays one scripted walk through the real scene (no injected crowd) and saves
## frames for human review. Needs a real display or Xvfb; set
## UNFOLLOW_SCREENSHOTS to an absolute directory. Exits 1 if a state is never
## reached, so a tuning change that removes a moment is noticed. Release checks
## apply to variant A (the default); UNFOLLOW_VARIANT=B/C captures still run.
const DT := 1.0 / 60.0
var game
var directory := ""
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void:
	# UNFOLLOW_LOCALE=ja (any shipped locale) captures the translated UI; default English.
	TranslationServer.set_locale(OS.get_environment("UNFOLLOW_LOCALE") if OS.has_environment("UNFOLLOW_LOCALE") else "en")
	call_deferred("run")

func shot(label: String, allow_pause: bool = false) -> void:
	# OS focus changes can pause the game between frames; retry until the
	# rendered frame shows the intended state.
	for attempt in 6:
		if not allow_pause:
			keep_running()
		game.update_ui()
		game.sync_view()
		await process_frame
		await RenderingServer.frame_post_draw
		if allow_pause or not game.paused or game.model.finished():
			break
	var img: Image = root.get_texture().get_image()
	check(img != null and not img.is_empty(), "frame " + label)
	if img != null and not img.is_empty():
		check(img.save_png(directory.path_join(label + ".png")) == OK, "save " + label)

func keep_running() -> void:
	# The capture window may lose OS focus; the game rightly pauses then.
	if game.paused and not game.model.finished():
		game.paused = false

func step(frames: int) -> void:
	for i in frames:
		keep_running()
		game._physics_process(DT)

func walk_toward(point: Vector2, frames: int) -> void:
	keep_running()
	game.holding = true
	game.target = point
	for i in frames:
		game._physics_process(DT)

func walk_until(points: Array, done: Callable, limit: int) -> bool:
	var frame := 0
	while frame < limit:
		var point: Vector2 = points[(frame / 70) % points.size()]
		walk_toward(point, 1)
		frame += 1
		if done.call():
			return true
	return false

func run() -> void:
	directory = OS.get_environment("UNFOLLOW_SCREENSHOTS")
	if directory.is_empty():
		push_error("Set UNFOLLOW_SCREENSHOTS to an absolute directory")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(directory)
	game = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	await process_frame
	game.set_physics_process(false)
	await shot("01-arrival")
	game.begin_walk()
	var loop := [Vector2(360, 330), Vector2(220, 260), Vector2(500, 300), Vector2(360, 520), Vector2(250, 900), Vector2(470, 960)]
	check(walk_until(loop, func(): return game.model.followers >= 6, 1200), "crowd forms")
	await shot("02-crowd-forming")
	check(walk_until(loop, func(): return game.model.pressure >= 72.0, 2400), "attention rises")
	await shot("03-high-attention")
	var group: int = game.model.followers
	keep_running()
	game.release_group()
	if game.model.release_rule == 0:
		check(game.model.freed == group and group > 0, "release frees the group")
	step(20)
	await shot("04-release-wave")
	game.holding = false
	step(120)
	await shot("05-people-leave")
	check(walk_until(loop, func(): return game.model.followers >= 6 and game.model.recovery <= 0.0, 1500), "second crowd")
	game.reduced_motion = true
	keep_running()
	game.release_group()
	step(20)
	await shot("06-release-reduced-effects")
	game.reduced_motion = false
	keep_running()
	game.toggle_pause()
	await shot("07-pause", true)
	keep_running()
	game.holding = false
	while not game.model.finished():
		step(1)
	await shot("08-recap")
	print("UNFOLLOW capture: freed=%d releases=%d overloads=%d npcs=%d failures=%d" % [game.model.freed, game.model.releases, game.model.overloads, game.model.positions.size(), failures])
	game.queue_free()
	await process_frame
	quit(1 if failures else 0)
