extends SceneTree
## Dev tool (not in the test run): screenshot of a later generated scene at 414 x 896, 100% text.
## $G --path . --windowed --resolution 200x200 --script res://tests/tool_scene_shot.gd -- <index> <out.png>
const Scenes = preload("res://scripts/karma_scenarios.gd")
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var index: int = int(args[0]) if args.size() > 0 else 45
	var out: String = args[1] if args.size() > 1 else "/tmp/scene.png"
	var vp := SubViewport.new()
	vp.size = Vector2i(414, 896)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.gui_embed_subwindows = true
	root.add_child(vp)
	var app: Control = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	vp.add_child(app)
	for _i in range(3):
		await process_frame
	app.capture_play_state()
	app._choose_scene(index)
	var solution: Dictionary = Scenes.scene(index)["solution"]
	app._select_kind(str(solution["kind"]))
	app._select_villager(str(solution["villager"]))
	app._on_moment(float(solution["tick"]))
	app._on_place()
	for _i in range(10):
		app._advance()
	app._refresh()
	for _i in range(8):
		await process_frame
	await create_timer(0.8).timeout
	await RenderingServer.frame_post_draw
	var img: Image = vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(out)
	print("saved ", out, " scene ", index, " family ", Scenes.scene(index)["family"])
	quit(0)
