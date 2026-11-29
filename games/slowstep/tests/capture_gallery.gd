extends SceneTree
## Saves one Gallery painting view for review (not a test; run with --script).
## A Short walk is played through the app: 20 steps, with one app-left smudge at step 10.
## Output: <abs_out_dir>/gallery_view.png  (argument after --)

func _initialize() -> void:
	call_deferred("_run")


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else ProjectSettings.globalize_path("res://docs/screenshots")
	DirAccess.make_dir_recursive_absolute(out)
	for suffix in ["", ".tmp"]:
		var path: String = "user://slowstep_save.json" + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var vp := SubViewport.new()
	vp.size = Vector2i(414, 896)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.gui_embed_subwindows = true
	root.add_child(vp)
	var app = load("res://scenes/main.tscn").instantiate()
	vp.add_child(app)
	await _frames(3)
	app._dismiss_overlay()
	app.length_buttons["short"].pressed.emit()
	for i in range(20):
		app._clock_base_ms += 2000
		if i == 9:
			app.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
			app._clock_base_ms += 2000
		app._on_step_pressed()
	app._show_page("gallery")
	await _frames(3)
	app._open_painting(int(app.data["walks"][app.data["walks"].size() - 1]["n"]))
	await _frames(6)
	await create_timer(0.5).timeout
	var img: Image = vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(out.path_join("gallery_view.png"))
	print("Saved gallery view to %s" % out.path_join("gallery_view.png"))
	app.queue_free()
	vp.queue_free()
	await _frames(2)
	quit(0)
