extends SceneTree
## Builds the real scene and drives it through its controls: arrows, swipe,
## keyboard mapping, undo, restart with confirm, help, reduce motion, text sizes.
const Rules=preload("res://scripts/rules.gd")
const Reactions=preload("res://scripts/reactions.gd")
const Progress=preload("res://scripts/progress.gd")
const Main=preload("res://scripts/main.gd")
const Settings=preload("res://scripts/settings.gd")
const Palette=preload("res://scripts/palette.gd")
const ForgeBook=preload("res://scripts/forge_book.gd")
const EmberRing=preload("res://scripts/ember_ring.gd")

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
	for child in node.get_children(true):
		out.append_array(_all_nodes(child))
	return out


## Number of ember rings currently on the board.
func _ring_count(app)->int:
	var n:int=0
	for parts in app.cell_parts:
		for child in (parts["panel"] as Control).get_children():
			if child.get_script()==EmberRing:
				n+=1
	return n


## Labels and buttons drawn below 16 px.
func _small_count(app)->int:
	var n:int=0
	for node in _all_nodes(app):
		if (node is Label or node is Button) and (node as Control).get_theme_font_size("font_size")<16:
			n+=1
	return n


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
	expect(var_to_str(app.game)==stale and app.message!="","a short swipe changes nothing and explains why")

	var named:int=0
	var filled:int=0
	for i in range(16):
		if not (app.game["cells"][i] as Dictionary).is_empty():
			filled+=1
		if Main.box_text(app.cell_parts[i]["name"])!="":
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

	# Accessibility: every visible button and every board cell has a name, and a cell's name follows its tile.
	var unnamed:int=0
	for node in _all_nodes(app):
		if node is BaseButton and (node as Control).is_visible_in_tree() and (node as Control).accessibility_name=="":
			unnamed+=1
	for parts in app.cell_parts:
		if (parts["panel"] as Control).accessibility_name=="":
			unnamed+=1
	expect(unnamed==0,"every visible button and board cell has an accessible name")
	var names_before:Array=[]
	for parts in app.cell_parts:
		names_before.append((parts["panel"] as Control).accessibility_name)
	app._try_move(_changing_dir(app.game))
	var renamed:int=0
	for i in range(16):
		if (app.cell_parts[i]["panel"] as Control).accessibility_name!=names_before[i]:
			renamed+=1
	expect(renamed>=1,"a board cell's accessible name changes after a move that changes it")
	expect((app.cell_parts[0]["panel"] as Control).accessibility_name.begins_with("Row 1, column 1"),"cell names give row and column")

	# Reduce motion: changed cells do not pop. Let the earlier pops finish first.
	await create_timer(0.3).timeout
	app._on_reduce_toggled(true)
	app._try_move(_changing_dir(app.game))
	var popped:int=0
	for parts in app.cell_parts:
		if (parts["panel"] as Control).scale.x<1.0:
			popped+=1
	expect(popped==0,"reduce motion: no cell pops")
	app._on_reduce_toggled(false)
	await create_timer(0.3).timeout
	app._try_move(_changing_dir(app.game))
	popped=0
	for parts in app.cell_parts:
		if (parts["panel"] as Control).scale.x<1.0:
			popped+=1
	expect(popped>=1,"without reduce motion a changed cell pops")
	await create_timer(0.3).timeout
	var at_rest:bool=true
	for parts in app.cell_parts:
		at_rest=at_rest and (parts["panel"] as Control).scale==Vector2.ONE
	expect(at_rest,"every pop tween ends at exactly scale 1")

	# Undo: 1,000 moves, each undone, must restore the whole state exactly.
	var undo_ok:int=0
	for i in range(1000):
		var before_state:String=var_to_str(app.game)
		var undo_dir:int=_changing_dir(app.game)
		app._try_move(undo_dir)
		app._undo()
		if var_to_str(app.game)==before_state:
			undo_ok+=1
	expect(undo_ok==1000,"move then undo restores the full state 1,000 times out of 1,000 (got %d)" % undo_ok)

	# Text size: cycles 100 -> 125 -> 150 -> 100, rebuilds the screen, saves and keeps every control.
	app._cycle_text_scale()
	expect(is_equal_approx(app.text_scale,1.25) and app.cell_parts.size()==16,"text size goes to 125% and rebuilds the board")
	expect(app.scale_button.text=="Text size 125%","the text size button shows its setting")
	expect(Settings.load_settings(Main.SETTINGS_PATH)["text_scale"]==1.25,"text size is saved")
	var big_ok:bool=true
	for node in _all_nodes(app):
		if node is Label and (node as Label).get_theme_font_size("font_size")<20:
			big_ok=false
	expect(big_ok,"labels scale with text size (no 16 px label left at 125%)")
	app._cycle_text_scale()
	app._cycle_text_scale()
	expect(is_equal_approx(app.text_scale,1.0),"text size cycles back to 100%")

	# Hint: a free suggestion outlines its arrow until the next move, and the outline survives a refresh.
	app.qa_reset(20261130)
	app.hint_button.pressed.emit()
	var hint_ok:bool=app.hint_dir>=0 and app.message.begins_with("Hint: ")
	expect(hint_ok,"hint button names a changing swipe with a message that starts Hint: ")
	if hint_ok:
		var hinted:StyleBoxFlat=app.arrow_buttons[app.hint_dir].get_theme_stylebox("normal")
		expect(hinted.border_color==app.pal["focus"],"the hinted arrow's normal border is the focus colour")
		app._refresh()
		hinted=app.arrow_buttons[app.hint_dir].get_theme_stylebox("normal")
		expect(hinted.border_color==app.pal["focus"],"the hint outline survives a refresh")
		app.arrow_buttons[app.hint_dir].pressed.emit()
		expect(app.hint_dir==-1,"a changing move clears the hint outline")

	# High contrast: same path as the control; backdrop, tile fill and labels follow the palette.
	app.qa_set_high_contrast(true)
	var hc:Dictionary=Palette.colors(true)
	var backdrop:ColorRect=app.ui_root.get_child(0)
	expect(backdrop.color==hc["bg"],"high contrast: the backdrop uses the high-contrast background")
	expect(app.hc_check.button_pressed,"high contrast check shows on")
	var tile_checked:bool=false
	for i in range(16):
		var cell:Dictionary=app.game["cells"][i]
		if not cell.is_empty() and not tile_checked:
			var box:StyleBoxFlat=app.cell_parts[i]["panel"].get_theme_stylebox("panel")
			expect(box.bg_color==hc["fills"][cell["id"]],"high contrast: an occupied cell uses its high-contrast fill")
			tile_checked=true
	expect(tile_checked,"the seeded board has an occupied cell to check")
	expect(_small_count(app)==0,"high contrast: all labels and buttons are at least 16 px")
	app.qa_set_high_contrast(false)
	backdrop=app.ui_root.get_child(0)
	expect(backdrop.color==Palette.colors(false)["bg"] and not app.hc_check.button_pressed,
		"turning high contrast off restores the standard background")

	# Forge book: toggles on and off, shows the current count and one row per element.
	app.forge_button.pressed.emit()
	expect(app.forge_panel!=null,"forge book opens from its button")
	if app.forge_panel!=null:
		var count:Label=app.forge_panel.get_meta("count")
		expect(count.text==ForgeBook.count_text(app.found),"forge book count line matches the found ids")
		var rows:VBoxContainer=app.forge_panel.get_meta("rows")
		expect(rows.get_child_count()==16,"forge book has one row per element (16)")
	expect(_small_count(app)==0,"forge book text is at least 16 px")
	app.forge_button.pressed.emit()
	expect(app.forge_panel==null,"forge book hides on a second press")

	# First forge: banner text, a ring that fades out, and no ring with Reduce motion.
	var first:Dictionary=Rules.blank_state(7)
	first["cells"][0]={"id":"fire","age":0}
	first["cells"][1]={"id":"wood","age":0}
	app.game=first
	app.found=ForgeBook.clean(["fire","wood"])
	app.reduce_motion=false
	app._try_move(Rules.LEFT)
	expect(app.last_log.begins_with("First forged: Charcoal."),"a first forge names the element in the log")
	expect(app.found.has("charcoal"),"charcoal joins the forge book")
	expect(_ring_count(app)>=1,"a first forge shows an ember ring")
	await create_timer(0.6).timeout
	expect(_ring_count(app)==0,"ember rings fade out and free themselves")
	app.reduce_motion=true
	var again:Dictionary=Rules.blank_state(7)
	again["cells"][0]={"id":"fire","age":0}
	again["cells"][1]={"id":"wood","age":0}
	app.game=again
	app.found=ForgeBook.clean(["fire","wood"])
	app._try_move(Rules.LEFT)
	expect(_ring_count(app)==0,"reduce motion: no ember ring")
	expect(app.last_log.begins_with("First forged: Charcoal."),"reduce motion still shows the first forge text")
	app.reduce_motion=false
	await create_timer(0.6).timeout

	# Recovery: a save that could not be read shows the calm note on the next render.
	app.apply_loaded({"game":Rules.new_game(3),"best":0,"found":[],"recovered":true})
	app._refresh()
	expect(app.log_label.text==Main.MSG_RECOVERED,"a save that could not be read shows a calm recovery note")
	expect(_small_count(app)==0,"all labels and buttons are at least 16 px at the end of the run")

	app.queue_free()
	await process_frame
	_wipe()
	print("Scene: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
