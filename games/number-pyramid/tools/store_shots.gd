# App Store pictures (1242 x 2688) of the real game, reached only by real moves: every pyramid before
# the pictured one is solved stone by stone through the game's own entry path, on a wiped save.
# Not part of the store builds (export_presets.cfg excludes tools/*).
#   HOME=<temp> Godot --disable-vsync --path games/number-pyramid --windowed --resolution 200x200 \
#     --script res://tools/store_shots.gd -- <out_dir>
extends SceneTree

const Factory := preload("res://scripts/level_factory.gd")
const LOGICAL := Vector2i(414, 896)
const SCALE := 3
## name, pyramid (0-based), bottom stones filled; 4 = solved
const SHOTS := [["02-start", 0, 0], ["01-play", 23, 3], ["04-later", 72, 2], ["03-solved", 99, 4]]

var vp: SubViewport
var out := ""


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	for f in DirAccess.get_files_at("user://"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + f))
	vp = SubViewport.new()
	vp.size = LOGICAL * SCALE
	vp.size_2d_override = LOGICAL
	vp.size_2d_override_stretch = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var app: Control = load("res://scenes/main.tscn").instantiate()
	vp.add_child(app)
	for i in 6:
		await process_frame
	for shot in SHOTS:
		while int(app.state["level"]) < int(shot[1]):
			var before := int(app.state["level"])
			_fill(app, 4)
			app._next()
			await process_frame
			if int(app.state["level"]) == before:
				push_error("pyramid %d was not solved" % (before + 1))
				quit(1)
				return
		_fill(app, shot[2])
		await create_timer(2.5).timeout  # let the motion settle
		vp.gui_release_focus()
		await process_frame
		RenderingServer.force_draw(false)  # macOS stops drawing a covered window, so do not wait for a frame
		var img := vp.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		img.save_png(out.path_join(str(shot[0]) + ".png"))
	quit()


func _fill(app: Control, stones: int) -> void:
	var answer: Array = Factory.reference_solution(int(app.state["level"]))
	for i in stones:
		app._set_entry(i, int(answer[i]))
