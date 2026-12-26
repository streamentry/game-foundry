extends SceneTree
## Check pictures of the real game, many in one run. Not part of the store builds.
##   HOME=<temp> Godot --path games/word-ladder-lane --windowed --resolution 200x200 \
##     --script res://tools/shots.gd -- <out_dir> <WxH[,WxH]> <mode[,mode]> [large] [contrast] [lang=xx]
const Display := preload("res://scripts/display.gd")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(args[0])
	for shape in args[1].split(","):
		var box := Vector2i(int(shape.get_slice("x", 0)), int(shape.get_slice("x", 1)))
		# The same canvas a phone of this size gets from the "expand" stretch setting.
		var scale := minf(box.x / 375.0, box.y / 640.0)
		var canvas := Vector2i((Vector2(box) / scale).round())
		for mode in args[2].split(","):
			for f in DirAccess.get_files_at("user://"):
				DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + f))
			load("res://scripts/daily.gd").clear_all()
			load("res://scripts/milestones.gd").clear_all()
			load("res://scripts/hint_log.gd").clear_all()
			Display.large_text = args.has("large")
			Display.high_contrast = args.has("contrast")
			var tag := "-large" if args.has("large") else ""
			for arg in args:
				if arg.begins_with("lang="):
					tag += "-" + arg.trim_prefix("lang=")
					load("res://scripts/safe_file.gd").write_text("user://settings.json", JSON.stringify({"lang": arg.trim_prefix("lang=")}))
			var vp := SubViewport.new()
			vp.size = box * 2
			vp.size_2d_override = canvas
			vp.size_2d_override_stretch = true
			vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			root.add_child(vp)
			var app: Control = load("res://scenes/main.tscn").instantiate()
			vp.add_child(app)
			for i in 5:
				await process_frame
			if mode != "launch":
				app.qa_mode(mode)
			await create_timer(0.7).timeout
			vp.gui_release_focus()
			await process_frame
			RenderingServer.force_draw(false)   # macOS stops drawing a covered window
			var img := vp.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			img.save_png("%s/%s-%s%s.png" % [args[0], shape, mode, tag])
			vp.queue_free()
			await process_frame
	quit()
