extends SceneTree
## Builds the real scene and drives it through its controls: arrows, swipe,
## keyboard mapping, undo, restart with confirm, help, reduce motion, text sizes.
const Rules=preload("res://scripts/rules.gd")
const Reactions=preload("res://scripts/reactions.gd")
const Progress=preload("res://scripts/progress.gd")
const Main=preload("res://scripts/main.gd")

var checks:int=0
var failures:int=0


func expect(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("FAIL: "+what)


func _initialize()->void:
	call_deferred("_run")


func _wipe()->void:
	for path in [Progress.FILE_PATH,Progress.FILE_PATH+".tmp",Main.SETTINGS_PATH]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _changing_dir(state:Dictionary)->int:
	for d in range(4):
		if bool(Rules.resolve(state,d)["changed"]):
			return d
	return -1


func _vector(d:int)->Vector2:
	match d:
		Rules.UP:
			return Vector2(0,-1)
		Rules.DOWN:
			return Vector2(0,1)
		Rules.LEFT:
			return Vector2(-1,0)
	return Vector2(1,0)


func _all_nodes(node:Node)->Array:
	var out:Array=[node]
	for child in node.get_children():
		out.append_array(_all_nodes(child))
	return out


func _run()->void:
	_wipe()
	var packed:PackedScene=load("res://scenes/main.tscn")
	expect(packed!=null,"main scene loads")
	if packed==null:
		quit(1)
		return
	var app=packed.instantiate()
	root.add_child(app)
	await process_frame

	expect(app.cell_parts.size()==16,"4x4 board of 16 cells is built")
	expect(app.arrow_buttons.size()==4,"four arrow buttons exist")
	var arrows_big:bool=true
	for button in app.arrow_buttons:
		arrows_big=arrows_big and (button as Button).custom_minimum_size.y>=48.0
	expect(arrows_big,"arrow buttons are at least 48 px tall")
	expect(app.undo_button.disabled,"undo is disabled on a new board")
	expect(not app.over_panel.visible and not app.how_panel.visible,"game-over and help panels start hidden")
	expect(not app.pending_label.visible,"no lodestone pending at start")
	expect(Main.dir_for_key(KEY_W)==Rules.UP and Main.dir_for_key(KEY_A)==Rules.LEFT and Main.dir_for_key(KEY_RIGHT)==Rules.RIGHT,
		"keyboard arrows and WASD map to directions")
	expect(Main.dir_for_key(KEY_SPACE)==-1,"other keys are ignored")

	var before:String=var_to_str(app.game)
	var d:int=_changing_dir(app.game)
	app.arrow_buttons[d].pressed.emit()
	expect(int(app.game["moves"])==1,"arrow button makes one changing move")
	expect(not app.undo_button.disabled,"undo enables after a move")
	app._undo()
	expect(var_to_str(app.game)==before,"undo restores the whole previous state")

	d=_changing_dir(app.game)
	app._handle_swipe(_vector(d)*80.0)
	expect(int(app.game["moves"])==1,"a long swipe makes a changing move")
	var stale:String=var_to_str(app.game)
	app._handle_swipe(Vector2(10,4))
	expect(var_to_str(app.game)==stale and app.status_label.text!="","a short swipe changes nothing and explains why")

	var named:int=0
	var filled:int=0
	for i in range(16):
		if not (app.game["cells"][i] as Dictionary).is_empty():
			filled+=1
		if (app.cell_parts[i]["name"] as Label).text!="":
			named+=1
	expect(filled==named and filled>=2,"every filled cell shows an element name")
	var small:int=0
	for node in _all_nodes(app):
		if node is Label or node is Button:
			if (node as Control).get_theme_font_size("font_size")<16:
				small+=1
	expect(small==0,"all labels and buttons are at least 16 px")

	app._ask_restart()
	expect(int(app.game["moves"])==1,"restart waits for the confirm dialog")
	app.confirm.confirmed.emit()
	expect(int(app.game["moves"])==0 and int(app.game["score"])==0,"confirmed restart starts a new board")

	app._toggle_help()
	expect(app.how_panel.visible,"how to play opens")
	app._toggle_help()
	expect(not app.how_panel.visible,"how to play closes")

	app._on_reduce_toggled(true)
	expect(app.reduce_motion and FileAccess.file_exists(Main.SETTINGS_PATH),"reduce motion is saved")
	app._on_reduce_toggled(false)

	expect(FileAccess.file_exists(Progress.FILE_PATH),"progress written to user storage")
	app.queue_free()
	await process_frame
	_wipe()
	print("Scene: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
