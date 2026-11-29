extends SceneTree
## Renders the real main scene at every audit viewport and text scale and
## saves PNGs (logical 1x pixels). Needs a GPU, so NOT headless. From the game dir:
##   $G --path . --windowed --resolution 200x200 --script res://tests/capture_screens.gd -- <abs_out_dir>
## For each size/scale it saves <w>x<h>_t<pct>.png (first run, as a new player
## sees it) and, when the main scene implements capture_play_state(), also
## <w>x<h>_t<pct>_play.png after that call (overlays dismissed, a few seconds of
## play simulated so the board shows real game objects).
## Shared mindful-mechanics kit; copy unchanged into games/<slug>/tests/.

const SIZES: Array = [
	Vector2i(320, 568), Vector2i(375, 812), Vector2i(414, 896), Vector2i(768, 1024), Vector2i(1024, 1366),
	Vector2i(568, 320), Vector2i(812, 375), Vector2i(896, 414), Vector2i(1024, 768), Vector2i(1366, 1024),
]
const SCALES: Array = [1.0, 1.5]


func _initialize() -> void:
	call_deferred("_run")


func _wipe_saves() -> void:
	var dir := DirAccess.open("user://")
	if dir == null:
		return
	for f in dir.get_files():
		dir.remove(f)


func _shot(vp: SubViewport, path: String) -> void:
	for i in 8:
		await process_frame
	await create_timer(0.8).timeout
	await RenderingServer.frame_post_draw
	var img: Image = vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(path)


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else ProjectSettings.globalize_path("res://docs/screenshots")
	DirAccess.make_dir_recursive_absolute(out)
	_wipe_saves()
	var scene: PackedScene = load(ProjectSettings.get_setting("application/run/main_scene"))
	for size in SIZES:
		for scale in SCALES:
			var vp := SubViewport.new()
			vp.size = size
			vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			vp.gui_embed_subwindows = true
			root.add_child(vp)
			var app: Node = scene.instantiate()
			vp.add_child(app)
			for i in 3:
				await process_frame
			if app.has_method("apply_text_scale"):
				app.call("apply_text_scale", scale)
			await _shot(vp, out.path_join("%dx%d_t%d.png" % [size.x, size.y, int(scale * 100.0)]))
			if app.has_method("capture_play_state"):
				app.call("capture_play_state")
				await _shot(vp, out.path_join("%dx%d_t%d_play.png" % [size.x, size.y, int(scale * 100.0)]))
			vp.queue_free()
			await process_frame
			_wipe_saves()
	print("Captured screenshots to %s" % out)
	quit(0)
