extends SceneTree
## Structural tests also run headless. Set UNFOLLOW_SCREENSHOTS to an absolute
## directory and run with a real display/OpenGL driver to capture game frames.
const P = preload("res://render/projection.gd")
const Crowd = preload("res://crowd.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void:
	TranslationServer.set_locale("en")  # tests assert English text
	call_deferred("run_checks")

func capture(game: Node, directory: String, label: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	check(img != null and not img.is_empty(), "rendered root image")
	if img == null or img.is_empty():
		return
	check(img.save_png(directory.path_join(label + ".png")) == OK, "save " + label)
	var world_image: Image = game.street.world_view.get_texture().get_image()
	check(world_image != null and not world_image.is_empty(), "rendered world image")
	if world_image == null or world_image.is_empty():
		return
	var samples := {}
	for y in range(0, world_image.get_height(), 19):
		for x in range(0, world_image.get_width(), 19):
			samples[world_image.get_pixel(x, y).to_html(false)] = true
	check(samples.size() > 24, "3D viewport is not blank")

func run_checks() -> void:
	var scene := load("res://main.tscn") as PackedScene
	var game = scene.instantiate()
	root.add_child(game)
	await process_frame
	game.set_physics_process(false)
	var street = game.street
	check(street.camera.projection == Camera3D.PROJECTION_ORTHOGONAL, "actual orthographic Camera3D")
	check(street.world_view.size == P.VIEW_SIZE, "fixed playfield viewport")
	check(street.city.road.mesh is PlaneMesh and street.actors.bodies.multimesh.mesh is CylinderMesh, "geometry is real 3D")
	check(street.actors.bodies.multimesh.visible_instance_count == game.model.positions.size() + 1, "NPC and walker instances")
	for p in [Vector2(120, 190), Vector2(360, 660), Vector2(600, 1090), Vector2(83, 410)]:
		var point: Vector2 = p
		var screen: Vector2 = street.camera.unproject_position(P.ground(point)) + P.VIEW_ORIGIN
		check(screen.distance_to(point) < 0.5, "projection preserves logical position")
		check(street.model_point(screen).distance_to(point) < 0.5, "ray pick round-trip")
	var directory := OS.get_environment("UNFOLLOW_SCREENSHOTS")
	if not directory.is_empty():
		check(DirAccess.make_dir_recursive_absolute(directory) == OK, "screenshot directory")
		await capture(game, directory, "01-bangkok-arrival")
	game.begin_walk()
	game.model.add_npc(game.model.player)
	for i in 45:
		game._physics_process(1.0 / 60.0)
	check(game.model.followers > 0, "3D integration preserves conversion")
	game.release_group()
	game.sync_view()
	check(street.release_wave.visible, "visible 3D release wave")
	check(street.actors.phones.multimesh.visible_instance_count < game.model.positions.size(), "converted phones removed")
	if not directory.is_empty():
		game.wave_time = 0.50
		game.sync_view()
		await capture(game, directory, "02-release-wave")
	game.reduced_motion = true
	game.sync_view()
	check(not street.release_wave.visible and street.quiet_field.visible, "reduced effects keep necessary cue")
	game.restart()
	game.model.reset(42)
	for i in Crowd.LIMIT:
		game.model.add_npc(Vector2(130 + (i % 25) * 19, 200 + float(i / 25) * 22))
	game.sync_view()
	check(street.actors.bodies.multimesh.visible_instance_count == Crowd.LIMIT + 1, "capacity includes walker")
	check(street.actors.heads.multimesh.visible_instance_count == (Crowd.LIMIT + 1) * 2, "head capacity")
	check(street.actors.phones.multimesh.visible_instance_count == Crowd.LIMIT, "all phone instances fit")
	check(street.actors.get_child_count() == 8, "crowd node count independent of population")
	if not directory.is_empty():
		await capture(game, directory, "03-crowd-capacity")
	game.restart()
	check(street.actors.bodies.multimesh.visible_instance_count == game.model.positions.size() + 1, "restart shrinks visible batches")
	game.queue_free()
	await process_frame
	print("UNFOLLOW 3D checks failed: ", failures)
	quit(1 if failures else 0)
