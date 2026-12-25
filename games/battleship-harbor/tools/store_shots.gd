# App Store pictures (1242 x 2688) of the real game, reached only by real moves: every board before
# the pictured one is solved square by square through the game's own tap handler, on a wiped save.
# Not part of the store builds (export_presets.cfg excludes tools/*).
#   HOME=<temp> Godot --disable-vsync --path games/battleship-harbor --windowed --resolution 200x200 \
#     --script res://tools/store_shots.gd -- <out_dir>
extends SceneTree

const Factory := preload("res://scripts/level_factory.gd")
const Rules := preload("res://scripts/rules.gd")
const LOGICAL := Vector2i(414, 896)
const SCALE := 3
## name, board (0-based), ship squares placed, water squares noted; 6 ships = solved
const SHOTS := [["02-start", 0, 0, 0], ["01-play", 23, 4, 3], ["04-later", 72, 3, 2], ["03-solved", 99, 6, 0]]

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
	for page in app.find_children("*", "ScrollContainer", true, false):
		(page as Control).set_offsets_preset(Control.PRESET_FULL_RECT)  # a Mac's safe area is not a phone's
	for shot in SHOTS:
		while int(app.state["level"]) < int(shot[1]):
			_mark(app, 6, 0)
			app._next()
			await process_frame
		_mark(app, shot[2], shot[3])
		await create_timer(2.0).timeout  # let the motion settle
		vp.gui_release_focus()
		await process_frame
		RenderingServer.force_draw(false)  # macOS stops drawing a covered window, so do not wait for a frame
		var img := vp.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		img.save_png(out.path_join(str(shot[0]) + ".png"))
	quit()


func _mark(app: Control, ships: int, water: int) -> void:
	var blank: Array = Rules.blank(app.level)
	var answer: Array = Factory.reference_solution(int(app.state["level"]))
	for i in answer.size():
		if int(blank[i]) != 0:
			ships -= 1 if int(blank[i]) == 1 else 0
			continue
		if int(answer[i]) == 1 and ships > 0:
			while int(app.state["entries"][i]) != 1:
				app._tap(i)
			ships -= 1
		elif int(answer[i]) != 1 and water > 0:
			app._tap(i)
			app._tap(i)
			water -= 1
