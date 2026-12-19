extends Control
## Spark & Ore: turn-based elemental sliding-merge prototype. Touch first, portrait.
const SafeArea=preload("res://scripts/safe_area.gd")
const Rules=preload("res://scripts/rules.gd")
const Reactions=preload("res://scripts/reactions.gd")
const Progress=preload("res://scripts/progress.gd")
const Settings=preload("res://scripts/settings.gd")
const ElementGlyph=preload("res://scripts/element_glyph.gd")
const Palette=preload("res://scripts/palette.gd")
const Hint=preload("res://scripts/hint.gd")
const ForgeBook=preload("res://scripts/forge_book.gd")
const ForgePanel=preload("res://scripts/forge_book_panel.gd")
const EmberRing=preload("res://scripts/ember_ring.gd")
const Telemetry=preload("res://scripts/telemetry/telemetry.gd")

const TITLE:String="Spark & Ore"
const SETTINGS_PATH:String="user://spark-and-ore_settings.json"
const CELL_PX:int=84
const GLYPH_PX:int=26
const POP_SECONDS:float=0.14
const RING_VALUE:int=32
const QA_AUTOPLAY_SEED:int=20261129
const AUTOPLAY_GAP_SECONDS:float=0.3
const AUTOPLAY_SWIPE_PX:float=140.0
const AUTOPLAY_DONE_PATH:String="user://qa_autoplay_done.txt"
const ARROW_TEXT:Array=["Up","Down","Left","Right"]
const ARROW_NAME:Array=["Swipe up","Swipe down","Swipe left","Swipe right"]
# Fixed player-facing text. test_glyphs.gd checks every entry against the font.
const TAGLINE:String="Reactions beat simple adding."
const PENDING_TEXT:String="Lodestone pending: your next swipe pulls Iron and Steel."
const FOOTER_TEXT:String="Swipe the board or use the arrows. No timer, no account. Saves on this device."
const MSG_START:String="Swipe the board or press an arrow to begin."
const MSG_SHORT:String="Swipe at least 40 px in one direction, or use the arrows."
const MSG_NO_MOVE:String="No tile moves that way."
const MSG_OVER:String="No move is left. Undo or start a new board."
const MSG_UNDO:String="Undid the last move."
const MSG_NEW:String="New board. Good luck."
const MSG_SAVE_FAILED:String="Could not save on this device. Play continues, but progress may be lost."
const MSG_RECOVERED:String="The saved board could not be read, so a fresh board is ready."
const MSG_OVER_PANEL:String="No tile can move. Final score %d."
const MSG_CONFIRM_TITLE:String="Start a new board?"
const MSG_CONFIRM_TEXT:String="Your current board and score will be lost. Your best score is kept."
const MSG_CONFIRM_OK:String="Start new board"
const MSG_HOW:String="How to play"
const MSG_NEW_BOARD:String="New board"
const BTN_HINT:String="Hint"
const BTN_FORGE:String="Forge book"
const HINT_NAME:String="Hint: suggest a swipe"
const FORGE_NAME:String="Forge book, show or hide"
const HC_TEXT:String="High contrast"
const BTN_DISPLAY:String="Display"
const DISPLAY_NAME:String="Display settings, show or hide"
const TEXTS:Array=[TITLE,TAGLINE,PENDING_TEXT,FOOTER_TEXT,MSG_START,MSG_SHORT,MSG_NO_MOVE,MSG_OVER,
	MSG_UNDO,MSG_NEW,MSG_SAVE_FAILED,MSG_RECOVERED,ForgePanel.FIRST,MSG_OVER_PANEL,MSG_CONFIRM_TITLE,MSG_CONFIRM_TEXT,
	MSG_CONFIRM_OK,MSG_HOW,MSG_NEW_BOARD,BTN_HINT,BTN_FORGE,HINT_NAME,FORGE_NAME,HC_TEXT,BTN_DISPLAY,DISPLAY_NAME,
	ForgePanel.HEADING,ForgePanel.NOT_YET,"Score %d","Best %d","Moves %d","Undo","Restart","Reduce motion",
	"Pulling","Tier 1","Left: 1"]

var game:Dictionary={}
var best:int=0
var found:Array=[]
var history:Array=[]
var last_log:String=MSG_START
var message:String=""
var prev_ids:Array=[]
var reduce_motion:bool=false
var high_contrast:bool=false
var pal:Dictionary=Palette.colors(false)
var hint_dir:int=-1
var forge_visible:bool=false
var display_visible:bool=false
var text_scale:float=1.0
var qa_mode:bool=false
var autoplay_moves:int=0
var swiping:bool=false
var swipe_from:Vector2=Vector2.ZERO
var cell_parts:Array=[]
var arrow_buttons:Array=[]
var ui_root:Control
var scroll_root:ScrollContainer
var board_panel:PanelContainer
var board:GridContainer
var score_label:Label
var best_label:Label
var moves_label:Label
var log_label:Label
var pending_label:Label
var undo_button:Button
var hint_button:Button
var forge_button:Button
var scale_button:Button
var settings_row:BoxContainer
var how_panel:PanelContainer
var forge_box:VBoxContainer
var forge_panel:PanelContainer
var display_panel:PanelContainer
var over_panel:PanelContainer
var over_label:Label
var confirm:ConfirmationDialog
var reduce_check:CheckButton
var hc_check:CheckButton


func _ready()->void:
	var saved:Dictionary=Progress.load_saved()
	var prefs:Dictionary=Settings.load_settings(SETTINGS_PATH)
	reduce_motion=bool(prefs["reduced_motion"])
	text_scale=float(prefs["text_scale"])
	high_contrast=bool(prefs["high_contrast"])
	pal=Palette.colors(high_contrast)
	apply_loaded(saved)
	_build_ui()
	_refresh()
	autoplay_moves=Settings.autoplay_request(OS.is_debug_build(),OS.get_environment("QA_AUTOPLAY"))
	if autoplay_moves>0:
		_start_autoplay.call_deferred(autoplay_moves)


## Takes the loaded save. A save that could not be read keeps the fresh board and
## shows a calm note on the first render.
func apply_loaded(saved:Dictionary)->void:
	game=saved["game"]
	best=int(saved["best"])
	found=ForgeBook.merged(saved.get("found",[]),game)
	if bool(saved.get("recovered",false)):
		message=MSG_RECOVERED


## Keyboard: arrows and WASD. Returns -1 for any other key.
static func dir_for_key(code:int)->int:
	match code:
		KEY_UP,KEY_W:
			return Rules.UP
		KEY_DOWN,KEY_S:
			return Rules.DOWN
		KEY_LEFT,KEY_A:
			return Rules.LEFT
		KEY_RIGHT,KEY_D:
			return Rules.RIGHT
	return -1


## Unit step on the canvas for a direction, with y pointing down.
static func dir_vector(dir:int)->Vector2:
	match dir:
		Rules.UP:
			return Vector2(0,-1)
		Rules.DOWN:
			return Vector2(0,1)
		Rules.LEFT:
			return Vector2(-1,0)
	return Vector2(1,0)


## Touch and mouse both come through here. A press that starts on the board
## and the drag and release that follow are consumed, so the page never scrolls
## from a board gesture. Presses elsewhere pass through to the ScrollContainer.
func _input(event:InputEvent)->void:
	if event is InputEventKey:
		var key:=event as InputEventKey
		var dir:int=dir_for_key(key.keycode)
		if key.pressed and not key.echo and dir>=0:
			_try_move(dir)
			get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch:
		var touch:=event as InputEventScreenTouch
		_board_pointer(touch.pressed,touch.position)
		return
	if event is InputEventScreenDrag:
		if swiping:
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton:
		var click:=event as InputEventMouseButton
		if click.button_index==MOUSE_BUTTON_LEFT:
			_board_pointer(click.pressed,click.position)
		return
	if event is InputEventMouseMotion and swiping:
		get_viewport().set_input_as_handled()


func _board_pointer(pressed:bool,pos:Vector2)->void:
	var on_board:bool=false
	if pressed:
		on_board=board_panel.get_global_rect().has_point(pos)
		swiping=on_board
		swipe_from=pos
	elif swiping:
		on_board=true
		swiping=false
		_handle_swipe(pos-swipe_from)
	if on_board:
		get_viewport().set_input_as_handled()


func _handle_swipe(delta:Vector2)->void:
	var dir:int=Rules.swipe_direction(delta)
	if dir<0:
		_say(MSG_SHORT)
		return
	_try_move(dir)


func _say(text:String)->void:
	message=text
	_refresh()


func _try_move(dir:int)->void:
	var result:Dictionary=Rules.apply_move(game,dir)
	if not bool(result["changed"]):
		_say(MSG_OVER if bool(game["over"]) else MSG_NO_MOVE)
		return
	history.append(game)
	var before:Array=game["cells"]
	game=result["state"]
	var fresh:Array=ForgeBook.newly_found(found,game)
	found=ForgeBook.merged(found,game)
	last_log=ForgePanel.first_text(fresh)+Reactions.summarize(result["log"])
	message=""
	hint_dir=-1
	_save()
	_refresh()
	_celebrate(before,fresh)


## A ring over each tile that became a high tier or was forged for the first time.
## Rings are decoration only and are skipped with Reduce motion.
func _celebrate(before:Array,fresh:Array)->void:
	if reduce_motion: return
	for i in EmberRing.ring_indices(before,game["cells"],fresh,RING_VALUE):
		EmberRing.new().play_on(cell_parts[i]["panel"],pal["accent"])


func _undo()->void:
	if history.is_empty(): return
	game=history.pop_back()
	found=ForgeBook.merged(found,game)
	last_log=MSG_UNDO
	message=""
	hint_dir=-1
	prev_ids=[]
	_save()
	_refresh()


func _ask_restart()->void:
	confirm.popup_centered()


func _new_game()->void:
	game=Progress.fresh_game()
	found=ForgeBook.merged(found,game)
	history.clear()
	last_log=MSG_NEW
	message=""
	hint_dir=-1
	prev_ids=[]
	_save()
	_refresh()


## Suggests the swipe to try next. Hints are free and unlimited, and are not saved.
func _hint()->void:
	var result:Dictionary=Hint.suggest(game)
	hint_dir=int(result["dir"])
	message=String(result["reason"])
	_refresh()


func _toggle_help()->void:
	how_panel.visible=not how_panel.visible


func _toggle_display()->void:
	display_visible=not display_visible
	display_panel.visible=display_visible


func _toggle_forge()->void:
	forge_visible=not forge_visible
	_refresh()


func _on_reduce_toggled(on:bool)->void:
	reduce_motion=on
	_save_settings()


## Cycles 100 -> 125 -> 150 -> 100 percent and rebuilds the screen at that size.
func _cycle_text_scale()->void:
	_apply_text_scale(Settings.next_scale(text_scale))


func _apply_text_scale(value:float)->void:
	text_scale=Settings.valid_scale(value)
	_save_settings()
	_rebuild_ui()
	_refresh()


## Switches palette, saves, and rebuilds the screen with the new colours.
func _apply_high_contrast(on:bool)->void:
	high_contrast=on
	pal=Palette.colors(on)
	_save_settings()
	_rebuild_ui()
	_refresh()


func _save()->void:
	if qa_mode:
		return
	best=maxi(best,int(game["score"]))
	if not Progress.save(game,best,found):
		message=MSG_SAVE_FAILED


func _save_settings()->void:
	if qa_mode:
		return
	var saved:Dictionary={"reduced_motion":reduce_motion,"text_scale":text_scale,"high_contrast":high_contrast}
	if not Settings.save_settings(saved,SETTINGS_PATH):
		push_warning(TITLE+" could not save display settings.")


# ---------------------------------------------------------------- QA hooks

## Fresh deterministic run for tools/qa_capture.gd and the debug autoplay.
## QA mode never writes progress or settings to disk, so the player's best
## score and preferences are left alone.
func qa_reset(seed_value:int)->void:
	qa_mode=true
	game=Progress.fresh_game(seed_value)
	history.clear()
	last_log=MSG_NEW
	message=""
	hint_dir=-1
	prev_ids=[]
	_refresh()


## Same path as the Text size control.
func qa_set_text_scale(scale:float)->void:
	_apply_text_scale(scale)


## Same path as the High contrast control.
func qa_set_high_contrast(on:bool)->void:
	_apply_high_contrast(on)


## Makes n changing moves through the normal move path, cycling directions.
func qa_play_moves(n:int)->void:
	_play_changing_moves(n)


func _play_changing_moves(n:int)->int:
	var made:int=0
	var turn:int=0
	while made<n and not bool(game["over"]):
		var dir:int=_next_changing_dir(turn)
		if dir<0:
			break
		var before:int=int(game["moves"])
		_try_move(dir)
		if int(game["moves"])>before:
			made+=1
		turn=(dir+1)%4
	return made


func _next_changing_dir(start:int)->int:
	for k in range(4):
		var d:int=(start+k)%4
		if bool(Rules.resolve(game,d)["changed"]):
			return d
	return -1


## Debug-only: swipes over the board with real touch events, then reports.
## If a run ends early it starts the next seed, so exactly n changing moves are made.
func _start_autoplay(requested:int)->void:
	var runs:int=0
	qa_reset(QA_AUTOPLAY_SEED)
	var made:int=0
	var turn:int=0
	while made<requested:
		await get_tree().create_timer(AUTOPLAY_GAP_SECONDS).timeout
		if bool(game["over"]):
			runs+=1
			qa_reset(QA_AUTOPLAY_SEED+runs)
			turn=0
		var dir:int=_next_changing_dir(turn)
		if dir<0:
			break
		var before:int=int(game["moves"])
		await _inject_swipe(dir)
		if int(game["moves"])>before:
			made+=1
		turn=(dir+1)%4
	print("QA_AUTOPLAY_DONE moves=%d" % made)
	var file:=FileAccess.open(AUTOPLAY_DONE_PATH,FileAccess.WRITE)
	if file!=null:
		file.store_string("moves=%d" % made)
		file.close()


func _inject_swipe(dir:int)->void:
	var xf:Transform2D=get_viewport().get_final_transform()
	var start:Vector2=board_panel.get_global_rect().get_center()
	var step:Vector2=dir_vector(dir)
	var down:=InputEventScreenTouch.new()
	down.index=0
	down.pressed=true
	down.position=xf*start
	Input.parse_input_event(down)
	await get_tree().process_frame
	for k in range(1,5):
		var drag:=InputEventScreenDrag.new()
		drag.index=0
		drag.position=xf*(start+step*AUTOPLAY_SWIPE_PX*float(k)/4.0)
		drag.relative=step*AUTOPLAY_SWIPE_PX/4.0
		Input.parse_input_event(drag)
		await get_tree().process_frame
	var up:=InputEventScreenTouch.new()
	up.index=0
	up.pressed=false
	up.position=xf*(start+step*AUTOPLAY_SWIPE_PX)
	Input.parse_input_event(up)
	await get_tree().process_frame


# ---------------------------------------------------------------- layout

func _build_ui()->void:
	ui_root=Control.new()
	ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(ui_root)
	var backdrop:=ColorRect.new()
	backdrop.color=pal["bg"]
	backdrop.mouse_filter=Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll_root=ScrollContainer.new()
	scroll_root.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	ui_root.add_child(scroll_root)
	scroll_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	SafeArea.attach(scroll_root)
	var margin:=MarginContainer.new()
	margin.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left",16)
	margin.add_theme_constant_override("margin_right",16)
	margin.add_theme_constant_override("margin_top",8)
	margin.add_theme_constant_override("margin_bottom",12)
	scroll_root.add_child(margin)
	var column:=VBoxContainer.new()
	column.add_theme_constant_override("separation",8)
	margin.add_child(column)
	_build_header(column)
	_build_board(column)
	_build_arrows(column)
	_build_actions(column)
	_build_panels(column)


func _build_header(column:VBoxContainer)->void:
	column.add_child(_label(TITLE,26))
	column.add_child(_label(TAGLINE,16,pal["accent"],true))
	var stats:=HBoxContainer.new()
	stats.add_theme_constant_override("separation",10)
	score_label=_label("",16)
	best_label=_label("",16)
	moves_label=_label("",16)
	stats.add_child(score_label)
	stats.add_child(best_label)
	stats.add_child(moves_label)
	column.add_child(stats)
	log_label=_label("",16,pal["muted"],true)
	column.add_child(log_label)
	pending_label=_label(PENDING_TEXT,16,pal["accent"],true)
	column.add_child(pending_label)


func _build_board(column:VBoxContainer)->void:
	var center:=CenterContainer.new()
	column.add_child(center)
	board_panel=PanelContainer.new()
	board_panel.add_theme_stylebox_override("panel",ForgePanel.tray(pal))
	center.add_child(board_panel)
	board=GridContainer.new()
	var dim:int=int(game["size"])
	board.columns=dim
	board.add_theme_constant_override("h_separation",6)
	board.add_theme_constant_override("v_separation",6)
	board_panel.add_child(board)
	for i in range(dim*dim):
		var parts:Dictionary=_make_cell()
		board.add_child(parts["panel"])
		cell_parts.append(parts)


func _make_cell()->Dictionary:
	var panel:=PanelContainer.new()
	panel.custom_minimum_size=Vector2(CELL_PX,CELL_PX)
	panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var stack:=VBoxContainer.new()
	stack.alignment=BoxContainer.ALIGNMENT_CENTER
	stack.mouse_filter=Control.MOUSE_FILTER_IGNORE
	panel.add_child(stack)
	var glyph:=ElementGlyph.new()
	glyph.mouse_filter=Control.MOUSE_FILTER_IGNORE
	glyph.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	# Name and info are stacks of one-line labels (autowrap off), so no word ever breaks.
	var element_name:=VBoxContainer.new()
	element_name.add_theme_constant_override("separation",0)
	element_name.alignment=BoxContainer.ALIGNMENT_CENTER
	element_name.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var info:=VBoxContainer.new()
	info.add_theme_constant_override("separation",0)
	info.alignment=BoxContainer.ALIGNMENT_CENTER
	info.mouse_filter=Control.MOUSE_FILTER_IGNORE
	stack.add_child(glyph)
	stack.add_child(element_name)
	stack.add_child(info)
	return {"panel":panel,"glyph":glyph,"name":element_name,"info":info}


func _build_arrows(column:VBoxContainer)->void:
	var row:=_row()
	for d in range(4):
		var button:=_button(ARROW_TEXT[d],_try_move.bind(d),false,ARROW_NAME[d])
		arrow_buttons.append(button)
		row.add_child(button)
	column.add_child(row)


func _build_actions(column:VBoxContainer)->void:
	var row:=_row()
	undo_button=_button("Undo",_undo,false,"Undo last move")
	hint_button=_button(BTN_HINT,_hint,false,HINT_NAME)
	row.add_child(undo_button)
	row.add_child(hint_button)
	row.add_child(_button("Restart",_ask_restart,false,"Restart board, asks first"))
	column.add_child(row)
	row=_row()
	forge_button=_button(BTN_FORGE,_toggle_forge,false,FORGE_NAME)
	row.add_child(_button(MSG_HOW,_toggle_help,false,"How to play, show or hide"))
	row.add_child(forge_button)
	column.add_child(row)
	if text_scale>1.0:  # three wide labels do not fit one row above 100% text
		row=_row()
		column.add_child(row)
	row.add_child(_button(BTN_DISPLAY,_toggle_display,false,DISPLAY_NAME))
	# Display settings sit one tap away, so the board and controls fit a phone screen.
	display_panel=PanelContainer.new()
	display_panel.add_theme_stylebox_override("panel",ForgePanel.tray(pal))
	display_panel.visible=display_visible
	var box:=VBoxContainer.new()
	box.add_theme_constant_override("separation",8)
	# Text size and Reduce motion sit side by side at 100%, stacked when text is larger.
	settings_row=HBoxContainer.new() if text_scale<=1.0 else VBoxContainer.new()
	settings_row.add_theme_constant_override("separation",8)
	scale_button=_button(Settings.label_for(text_scale),_cycle_text_scale,false,
		"Text size %d percent, activate to change" % roundi(text_scale*100.0))
	reduce_check=_check("Reduce motion",reduce_motion,_on_reduce_toggled)
	settings_row.add_child(scale_button)
	settings_row.add_child(reduce_check)
	box.add_child(settings_row)
	hc_check=_check(HC_TEXT,high_contrast,_apply_high_contrast)
	box.add_child(hc_check)
	Telemetry.switch_after(hc_check)  # usage statistics switch; adds nothing without telemetry config
	display_panel.add_child(box)
	column.add_child(display_panel)


func _build_panels(column:VBoxContainer)->void:
	how_panel=PanelContainer.new()
	how_panel.add_theme_stylebox_override("panel",ForgePanel.tray(pal))
	how_panel.visible=false
	var how:=VBoxContainer.new()
	how.add_theme_constant_override("separation",8)
	how.add_child(_label(MSG_HOW,22,pal["accent"]))
	for line in Reactions.HOW:
		how.add_child(_label(String(line),16,pal["ink"],true))
	how.add_child(_label(FOOTER_TEXT,16,pal["muted"],true))
	how_panel.add_child(how)
	column.add_child(how_panel)
	forge_box=VBoxContainer.new()
	column.add_child(forge_box)
	over_panel=PanelContainer.new()
	over_panel.add_theme_stylebox_override("panel",ForgePanel.tray(pal))
	over_panel.visible=false
	var over:=VBoxContainer.new()
	over.add_theme_constant_override("separation",8)
	over_label=_label("",18,pal["ink"],true)
	over.add_child(over_label)
	over.add_child(_button(MSG_NEW_BOARD,_new_game,true,"Start a new board"))
	over_panel.add_child(over)
	column.add_child(over_panel)
	confirm=ConfirmationDialog.new()
	var theme:=Theme.new()
	theme.default_font_size=fs(16)
	confirm.theme=theme
	confirm.title=MSG_CONFIRM_TITLE
	confirm.dialog_text=MSG_CONFIRM_TEXT
	confirm.ok_button_text=MSG_CONFIRM_OK
	confirm.confirmed.connect(_new_game)
	ui_root.add_child(confirm)
	confirm.get_ok_button().accessibility_name=MSG_CONFIRM_OK
	confirm.get_cancel_button().accessibility_name="Keep current board"


func _rebuild_ui()->void:
	if ui_root!=null:
		remove_child(ui_root)
		ui_root.queue_free()
	cell_parts=[]
	arrow_buttons=[]
	prev_ids=[]
	hint_dir=-1
	forge_panel=null
	_build_ui()


# ---------------------------------------------------------------- rendering

func _refresh()->void:
	var dim:int=int(game["size"])
	var cells:Array=game["cells"]
	var ids:Array=[]
	var pending:bool=false
	for i in range(cells.size()):
		var cell:Dictionary=cells[i]
		_paint(i,cell,dim)
		ids.append(String(cell.get("id","")))
		pending=pending or is_pending(cell)
		# prev_ids is the whole previous board, so compare against the cell count, not ids.size().
		if not reduce_motion and prev_ids.size()==cells.size() and prev_ids[i]!=ids[i] and not cell.is_empty():
			_pop(cell_parts[i]["panel"])
	prev_ids=ids
	score_label.text="Score %d" % int(game["score"])
	best_label.text="Best %d" % maxi(best,int(game["score"]))
	moves_label.text="Moves %d" % int(game["moves"])
	log_label.text=message if message!="" else last_log
	pending_label.visible=pending
	undo_button.disabled=history.is_empty()
	over_panel.visible=bool(game["over"])
	over_label.text=MSG_OVER_PANEL % int(game["score"])
	for d in range(4):
		ForgePanel.button_style(arrow_buttons[d],pal,pal["button"],pal["ink"],d==hint_dir)
	_refresh_forge()


## The Forge book is rebuilt on every refresh while it is open, so its count stays current.
func _refresh_forge()->void:
	if forge_panel!=null:
		forge_box.remove_child(forge_panel)
		forge_panel.queue_free()
		forge_panel=null
	if forge_visible:
		forge_panel=ForgePanel.build(found,pal,Callable(self,"fs"))
		forge_box.add_child(forge_panel)


func _paint(i:int,cell:Dictionary,dim:int)->void:
	var parts:Dictionary=cell_parts[i]
	var panel:PanelContainer=parts["panel"]
	var glyph:ElementGlyph=parts["glyph"]
	var element_name:VBoxContainer=parts["name"]
	var info:VBoxContainer=parts["info"]
	panel.accessibility_name=cell_label(i/dim+1,i%dim+1,cell)
	if cell.is_empty():
		panel.add_theme_stylebox_override("panel",ForgePanel.shape(pal["cell_empty"],pal["cell_empty"],0,4,10))
		glyph.visible=false
		_set_lines(element_name,PackedStringArray(),pal["ink"])
		_set_lines(info,PackedStringArray(),pal["ink"])
		return
	var id:String=cell["id"]
	var pulling:bool=is_pending(cell)
	var ink:Color=pal["ink"] if pal["light_ink"].has(id) else pal["ink_dark"]
	panel.add_theme_stylebox_override("panel",ForgePanel.shape(pal["fills"][id],
		pal["accent"] if pulling else pal["cell_edge"],3 if pulling else int(pal["edge_width"]),4,10))
	glyph.visible=true
	glyph.setup(id,ink,float(roundi(GLYPH_PX*text_scale)))
	_set_lines(element_name,Reactions.name_lines(id,text_scale),ink)
	_set_lines(info,info_lines(id,int(cell["age"]),text_scale),ink)


## Makes the box hold one label per line, reusing labels where it can.
func _set_lines(box:VBoxContainer,lines:PackedStringArray,color:Color)->void:
	while box.get_child_count()>lines.size():
		var extra:Node=box.get_child(box.get_child_count()-1)
		box.remove_child(extra)
		extra.queue_free()
	while box.get_child_count()<lines.size():
		var item:=_label("",16,color)
		item.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(item)
	for i in range(lines.size()):
		var label:Label=box.get_child(i)
		label.text=lines[i]
		label.add_theme_color_override("font_color",color)


## Text of all lines in a name or info box, joined with spaces (for tests and accessibility checks).
static func box_text(box:VBoxContainer)->String:
	var parts:PackedStringArray=PackedStringArray()
	for child in box.get_children():
		parts.append((child as Label).text)
	return " ".join(parts)


## Display lines for the tile's info. Above 100% text, "Tier N" and "Pulling"
## are split by hand so each line fits the tile.
static func info_lines(id:String,age:int,scale:float)->PackedStringArray:
	var text:String=info_text(id,age)
	if scale>1.0 and text.begins_with("Tier "):
		return PackedStringArray(["Tier",text.substr(5)])
	if scale>1.0 and text=="Pulling":
		return PackedStringArray(["Pull-","ing"])
	return PackedStringArray([text])


## Tile text under the name: a countdown for Steam and Sapling, "Pulling" for a
## pending Lodestone, and the tier number otherwise.
static func info_text(id:String,age:int)->String:
	if id=="steam" or id=="sapling":
		return "Left: %d" % age
	if is_pending({"id":id,"age":age}):
		return "Pulling"
	return "Tier %d" % Reactions.value_of(id)


## Full accessible name of one board cell, updated on every render.
static func cell_label(row:int,col:int,cell:Dictionary)->String:
	var where:String="Row %d, column %d" % [row,col]
	if cell.is_empty():
		return where+": empty"
	var id:String=cell["id"]
	var age:int=int(cell["age"])
	var what:String=Reactions.name_of(id)
	if id=="steam":
		return "%s: %s, fades in %s" % [where,what,moves_text(age)]
	if id=="sapling":
		return "%s: %s, grows into Wood in %s" % [where,what,moves_text(age)]
	if is_pending(cell):
		return "%s: %s, pending, the next swipe pulls Iron and Steel" % [where,what]
	return "%s: %s, tier %d" % [where,what,Reactions.value_of(id)]


static func moves_text(n:int)->String:
	return "%d move%s" % [n,"" if n==1 else "s"]


static func is_pending(cell:Dictionary)->bool:
	return not cell.is_empty() and cell["id"]=="lodestone" and int(cell["age"])==0


func _pop(panel:Control)->void:
	EmberRing.pop(panel,POP_SECONDS)


# ---------------------------------------------------------------- helpers

## Font size in px for a base size, scaled by the Text size setting.
func fs(px:int)->int:
	return roundi(float(px)*text_scale)


func _label(text:String,px:int,color:Variant=null,wrap:bool=false)->Label:
	var item:=Label.new()
	item.text=text
	item.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	item.add_theme_font_size_override("font_size",fs(px))
	item.add_theme_color_override("font_color",pal["ink"] if color==null else color)
	return item


func _button(title:String,cb:Callable,primary:bool=false,access:String="")->Button:
	var button:=Button.new()
	button.text=title
	button.accessibility_name=access if access!="" else title
	button.custom_minimum_size=Vector2(0,54)
	button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size",fs(16))
	ForgePanel.button_style(button,pal,pal["accent"] if primary else pal["button"],pal["ink_dark"] if primary else pal["ink"],false)
	button.pressed.connect(cb)
	return button


func _check(text:String,on:bool,cb:Callable)->CheckButton:
	return ForgePanel.check(text,on,cb,pal,fs(16))


func _row()->HBoxContainer:
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",8)
	return row


