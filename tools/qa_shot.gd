extends SceneTree
## Store/QA screenshot of one state. Run WINDOWED from repo root:
##   HOME=<tmp> Godot --path games/<slug> --script $PWD/tools/qa_shot.gd -- <out.png> <mode> [h] [w] [scale]
## With [scale] the PNG is kept at full w*scale x h*scale (store sizes); without it, downsampled to w x h.
## mode "launch" = fresh first run; anything else calls main.qa_mode(mode) if present.
# usage: --script shot.gd -- <out> <mode: launch|mid|solved|archive|menu>
var vp: SubViewport
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var out: String = a[0]
	var mode: String = a[1]
	var h := 896 if a.size() < 3 else int(a[2])
	var w := 414 if a.size() < 4 else int(a[3])
	var k := 2 if a.size() < 5 else int(a[4])  # render scale; 3 = App Store 6.9" at 430x932
	for f in ["user://playtest_v1.json", "user://feedback.json", "user://display.json"]:
		if FileAccess.file_exists(f): DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	vp = SubViewport.new()
	vp.size = Vector2i(w * k, h * k)
	vp.size_2d_override = Vector2i(w, h)
	vp.size_2d_override_stretch = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var app: Node = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	vp.add_child(app)
	for i in 6: await process_frame
	_clear_desktop_insets(app)
	if mode != "launch" and app.has_method("qa_mode"):
		app.qa_mode(mode)
		for i in 6: await process_frame
	_clear_desktop_insets(app)
	await create_timer(1.6).timeout
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	if a.size() < 5:
		img.resize(w, h, Image.INTERPOLATE_LANCZOS)
	img.save_png(out)
	quit()

## A Mac desktop's safe area leaks into this offscreen SubViewport through SafeArea.attach(),
## so the page's ScrollContainer gets a large bottom inset and the bottom of the capture is
## blank. A phone has no such inset, so the offsets of full-rect scroll pages are reset to 0
## for the capture only.
func _clear_desktop_insets(app: Node) -> void:
	for node in app.find_children("*", "ScrollContainer", true, false):
		var c := node as Control
		if c == null or c.anchor_left != 0.0 or c.anchor_top != 0.0 or c.anchor_right != 1.0 or c.anchor_bottom != 1.0:
			continue
		c.offset_left = 0.0
		c.offset_top = 0.0
		c.offset_right = 0.0
		c.offset_bottom = 0.0
