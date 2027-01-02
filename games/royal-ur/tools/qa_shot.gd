extends SceneTree
## Screenshot of one named state. Run WINDOWED, with a throw-away save folder:
##   APPDATA=<tmp> Godot --path games/royal-ur --script res://tools/qa_shot.gd -- <out.png> <mode> [h] [w] [scale]
## <mode> is "launch" (a fresh first start) or a state of main.qa_mode (scripts/qa_states.gd).
## [h] and [w] are the phone's size in points (896 x 414 by default); the canvas is sized as the
## game's canvas_items/expand stretch would size it. With [scale] the PNG keeps w*scale x h*scale.
## QLANG=<locale> shows the state in that language.

const BASE := Vector2(375, 600)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var out: String = a[0]
	var mode: String = a[1]
	var h := 896 if a.size() < 3 else int(a[2])
	var w := 414 if a.size() < 4 else int(a[3])
	var k := 2 if a.size() < 5 else int(a[4])
	for f in ["user://ur.json", "user://feedback.json", "user://display.json", "user://foundry_review_gate.json"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	var zoom := minf(w / BASE.x, h / BASE.y)
	var canvas := Vector2(w, h) / zoom
	var vp := SubViewport.new()
	vp.size = Vector2i(w * k, h * k)
	vp.size_2d_override = Vector2i(canvas.round())
	vp.size_2d_override_stretch = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_2d = Viewport.MSAA_4X
	root.add_child(vp)
	var app: Node = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	vp.add_child(app)
	for i in 6:
		await process_frame
	var lang := OS.get_environment("QLANG")
	if lang != "":
		app.set_language(lang)
		for i in 4:
			await process_frame
	if mode != "launch":
		app.qa_mode(mode)
	var big := OS.get_environment("QLARGE") != ""
	if big:
		app.set_setting("larger_text", true)
	if OS.get_environment("QCONTRAST") != "":
		app.set_setting("high_contrast", true)
	for i in 6:
		await process_frame
	if OS.get_environment("QSCROLL") != "" and app.sheet != null:
		app.sheet.scroll.scroll_vertical = int(OS.get_environment("QSCROLL"))
	await create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	if a.size() < 5:
		img.resize(w, h, Image.INTERPOLATE_LANCZOS)
	img.save_png(out)
	quit()
