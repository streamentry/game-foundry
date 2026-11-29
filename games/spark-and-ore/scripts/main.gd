extends Control
## Spark & Ore: turn-based elemental sliding-merge prototype. Touch first, portrait.
const SafeArea=preload("res://scripts/safe_area.gd")
const Rules=preload("res://scripts/rules.gd")
const Reactions=preload("res://scripts/reactions.gd")
const Progress=preload("res://scripts/progress.gd")

const TITLE:String="Spark & Ore"
const SETTINGS_PATH:String="user://spark-and-ore_settings.json"
const CELL_PX:int=84
const POP_SECONDS:float=0.14
const ARROW_TEXT:Array=["↑ Up","↓ Down","← Left","→ Right"]
const ARROW_NAME:Array=["Move up","Move down","Move left","Move right"]
# Forge palette (DESIGN.md). Text pairs are checked at 4.5:1 or better.
const BG:Color=Color("#2B2622")
const TRAY:Color=Color("#2F2823")
const CELL_EMPTY:Color=Color("#4E443B")
const CELL_EDGE:Color=Color("#6A5C50")
const BUTTON:Color=Color("#4B4039")
const INK:Color=Color("#F4EBDD")
const INK_DARK:Color=Color("#1E1712")
const MUTED:Color=Color("#D9CBB8")
const ACCENT:Color=Color("#F0A03C")
const FOCUS:Color=Color("#FFE27A")
const FILLS:Dictionary={
	"wood":Color("#C8A26B"),"iron":Color("#AEB9C2"),"fire":Color("#E9703F"),
	"water":Color("#6DB3DB"),"lightning":Color("#F4E07A"),"charcoal":Color("#14100E"),
	"steam":Color("#E4EEF2"),"shock":Color("#B9A2E8"),"steel":Color("#7F8B97"),
	"lodestone":Color("#6B4C8A"),"sapling":Color("#A8D27E"),"tool":Color("#E0B84C"),
	"machine":Color("#C98A4A"),"engine":Color("#8A4E2E"),"airship":Color("#8FB0D6"),
	"wonder":Color("#F2C4E6"),
}
const LIGHT_INK:Array=["charcoal","lodestone","engine"]

var game:Dictionary={}
var best:int=0
var history:Array=[]
var last_log:String=""
var prev_ids:Array=[]
var reduce_motion:bool=false
var swiping:bool=false
var swipe_from:Vector2=Vector2.ZERO
var cell_parts:Array=[]
var arrow_buttons:Array=[]
var board_panel:PanelContainer
var board:GridContainer
var score_label:Label
var best_label:Label
var moves_label:Label
var log_label:Label
var pending_label:Label
var status_label:Label
var undo_button:Button
var how_panel:PanelContainer
var over_panel:PanelContainer
var over_label:Label
var confirm:ConfirmationDialog
var reduce_check:CheckButton


func _ready()->void:
	var saved:Dictionary=Progress.load_saved()
	game=saved["game"]
	best=int(saved["best"])
	reduce_motion=_load_reduce_motion()
	_build_ui()
	_refresh()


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


func _input(event:InputEvent)->void:
	if event is InputEventKey:
		var key:=event as InputEventKey
		var dir:int=dir_for_key(key.keycode)
		if key.pressed and not key.echo and dir>=0:
			_try_move(dir)
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton:
		var click:=event as InputEventMouseButton
		if click.button_index!=MOUSE_BUTTON_LEFT:
			return
		if click.pressed:
			swiping=board_panel.get_global_rect().has_point(click.position)
			swipe_from=click.position
		elif swiping:
			swiping=false
			_handle_swipe(click.position-swipe_from)


func _handle_swipe(delta:Vector2)->void:
	var dir:int=Rules.swipe_direction(delta)
	if dir<0:
		status_label.text="Swipe at least 40 px in one direction, or use the arrows."
		return
	_try_move(dir)


func _try_move(dir:int)->void:
	var result:Dictionary=Rules.apply_move(game,dir)
	if not bool(result["changed"]):
		status_label.text="No move is left. Undo or start a new board." if bool(game["over"]) else "No tile moves that way."
		return
	history.append(game)
	game=result["state"]
	last_log=Reactions.summarize(result["log"])
	status_label.text=""
	_save()
	_refresh()


func _undo()->void:
	if history.is_empty():
		return
	game=history.pop_back()
	last_log="Undid the last move."
	prev_ids=[]
	_save()
	_refresh()


func _ask_restart()->void:
	confirm.popup_centered()


func _new_game()->void:
	game=Progress.fresh_game()
	history.clear()
	last_log="New board. Good luck."
	prev_ids=[]
	_save()
	_refresh()


func _toggle_help()->void:
	how_panel.visible=not how_panel.visible


func _on_reduce_toggled(on:bool)->void:
	reduce_motion=on
	_save_settings()


func _save()->void:
	best=maxi(best,int(game["score"]))
	if not Progress.save(game,best):
		status_label.text="Could not save on this device. Play continues, but progress may be lost."


# ---------------------------------------------------------------- layout

func _build_ui()->void:
	var backdrop:=ColorRect.new()
	backdrop.color=BG
	backdrop.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var scroll:=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	SafeArea.attach(scroll)
	var margin:=MarginContainer.new()
	margin.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left",16)
	margin.add_theme_constant_override("margin_right",16)
	margin.add_theme_constant_override("margin_top",12)
	margin.add_theme_constant_override("margin_bottom",24)
	scroll.add_child(margin)
	var column:=VBoxContainer.new()
	column.add_theme_constant_override("separation",10)
	margin.add_child(column)
	_build_header(column)
	_build_board(column)
	_build_arrows(column)
	_build_actions(column)
	_build_panels(column)


func _build_header(column:VBoxContainer)->void:
	column.add_child(_label("SPARK & ORE  •  ELEMENT FORGE",16,ACCENT))
	column.add_child(_label("Reactions beat simple adding.",26))
	var stats:=HBoxContainer.new()
	stats.add_theme_constant_override("separation",10)
	score_label=_label("",16)
	best_label=_label("",16)
	moves_label=_label("",16)
	stats.add_child(score_label)
	stats.add_child(best_label)
	stats.add_child(moves_label)
	column.add_child(stats)
	log_label=_label("",16,MUTED,true)
	column.add_child(log_label)
	pending_label=_label("Lodestone pending: your next swipe pulls Iron and Steel toward it. Thick gold edge marks it.",16,ACCENT,true)
	column.add_child(pending_label)
	status_label=_label("",16,MUTED,true)
	column.add_child(status_label)


func _build_board(column:VBoxContainer)->void:
	var center:=CenterContainer.new()
	column.add_child(center)
	board_panel=PanelContainer.new()
	board_panel.add_theme_stylebox_override("panel",_tray_style())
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
	var glyph:=_label("",26)
	glyph.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var element_name:=_label("",16)
	element_name.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	element_name.clip_text=true
	var info:=_label("",16)
	info.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	info.clip_text=true
	stack.add_child(glyph)
	stack.add_child(element_name)
	stack.add_child(info)
	return {"panel":panel,"glyph":glyph,"name":element_name,"info":info}


func _build_arrows(column:VBoxContainer)->void:
	var row:=_row()
	for d in range(4):
		var button:=_button(ARROW_TEXT[d],_try_move.bind(d))
		button.accessibility_name=ARROW_NAME[d]
		arrow_buttons.append(button)
		row.add_child(button)
	column.add_child(row)


func _build_actions(column:VBoxContainer)->void:
	var row:=_row()
	undo_button=_button("Undo",_undo)
	row.add_child(undo_button)
	row.add_child(_button("Restart",_ask_restart))
	row.add_child(_button("How to play",_toggle_help))
	column.add_child(row)
	reduce_check=CheckButton.new()
	reduce_check.text="Reduce motion"
	reduce_check.accessibility_name="Reduce motion"
	reduce_check.custom_minimum_size=Vector2(0,48)
	reduce_check.add_theme_font_size_override("font_size",16)
	reduce_check.add_theme_color_override("font_color",INK)
	reduce_check.button_pressed=reduce_motion
	reduce_check.toggled.connect(_on_reduce_toggled)
	column.add_child(reduce_check)
	column.add_child(_label("Swipe on the board or press an arrow. Keyboard arrows or WASD also work. No timer, no account, no ads. Progress stays on this device.",16,MUTED,true))


func _build_panels(column:VBoxContainer)->void:
	how_panel=PanelContainer.new()
	how_panel.add_theme_stylebox_override("panel",_tray_style())
	how_panel.visible=false
	var how:=VBoxContainer.new()
	how.add_theme_constant_override("separation",8)
	how.add_child(_label("How to play",22,ACCENT))
	for line in Reactions.HOW:
		how.add_child(_label(String(line),16,INK,true))
	how_panel.add_child(how)
	column.add_child(how_panel)
	over_panel=PanelContainer.new()
	over_panel.add_theme_stylebox_override("panel",_tray_style())
	over_panel.visible=false
	var over:=VBoxContainer.new()
	over.add_theme_constant_override("separation",8)
	over_label=_label("",18,INK,true)
	over.add_child(over_label)
	over.add_child(_button("New board",_new_game,true))
	over_panel.add_child(over)
	column.add_child(over_panel)
	confirm=ConfirmationDialog.new()
	confirm.title="Start a new board?"
	confirm.dialog_text="Your current board and score will be lost. Your best score is kept."
	confirm.confirmed.connect(_new_game)
	add_child(confirm)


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
		pending=pending or _is_pending(cell)
		if not reduce_motion and prev_ids.size()==ids.size() and prev_ids[i]!=ids[i] and not cell.is_empty():
			_pop(cell_parts[i]["panel"])
	prev_ids=ids
	score_label.text="Score %d" % int(game["score"])
	best_label.text="Best %d" % maxi(best,int(game["score"]))
	moves_label.text="Moves %d" % int(game["moves"])
	log_label.text=last_log
	pending_label.visible=pending
	undo_button.disabled=history.is_empty()
	over_panel.visible=bool(game["over"])
	over_label.text="No tile can move. Final score %d." % int(game["score"])


func _paint(i:int,cell:Dictionary,dim:int)->void:
	var parts:Dictionary=cell_parts[i]
	var panel:PanelContainer=parts["panel"]
	var glyph:Label=parts["glyph"]
	var element_name:Label=parts["name"]
	var info:Label=parts["info"]
	var where:String="Row %d, column %d" % [i/dim+1,i%dim+1]
	if cell.is_empty():
		panel.add_theme_stylebox_override("panel",_cell_style(CELL_EMPTY,CELL_EMPTY,0))
		glyph.text=""
		element_name.text=""
		info.text=""
		panel.accessibility_name=where+", empty"
		return
	var id:String=cell["id"]
	var age:int=int(cell["age"])
	var pulling:bool=_is_pending(cell)
	var ink:Color=INK if LIGHT_INK.has(id) else INK_DARK
	panel.add_theme_stylebox_override("panel",_cell_style(FILLS[id],ACCENT if pulling else CELL_EDGE,3 if pulling else 1))
	glyph.text=String(Reactions.GLYPH.get(id,"?"))
	element_name.text=Reactions.name_of(id)
	info.text=_info_text(id,age)
	for label in [glyph,element_name,info]:
		label.add_theme_color_override("font_color",ink)
	panel.accessibility_name="%s, %s, %s" % [where,Reactions.name_of(id),info.text]


func _info_text(id:String,age:int)->String:
	if id=="steam" or id=="sapling":
		return "Left: %d" % age
	if _is_pending({"id":id,"age":age}):
		return "Pulling"
	return "Tier %d" % Reactions.value_of(id)


func _is_pending(cell:Dictionary)->bool:
	return not cell.is_empty() and cell["id"]=="lodestone" and int(cell["age"])==0


func _pop(panel:Control)->void:
	panel.pivot_offset=panel.custom_minimum_size/2.0
	panel.scale=Vector2(0.9,0.9)
	var tween:=panel.create_tween()
	tween.tween_property(panel,"scale",Vector2.ONE,POP_SECONDS)


# ---------------------------------------------------------------- helpers

func _label(text:String,px:int,color:Color=INK,wrap:bool=false)->Label:
	var item:=Label.new()
	item.text=text
	item.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	item.add_theme_font_size_override("font_size",px)
	item.add_theme_color_override("font_color",color)
	return item


func _button(title:String,cb:Callable,primary:bool=false)->Button:
	var button:=Button.new()
	button.text=title
	button.accessibility_name=title
	button.custom_minimum_size=Vector2(0,54)
	button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size",16)
	_style_button(button,ACCENT if primary else BUTTON,INK_DARK if primary else INK)
	button.pressed.connect(cb)
	return button


func _style_button(button:Button,bg:Color,ink:Color)->void:
	var shape:=StyleBoxFlat.new()
	shape.bg_color=bg
	shape.border_color=CELL_EDGE
	shape.set_border_width_all(1)
	shape.set_corner_radius_all(12)
	shape.set_content_margin_all(6)
	var hover:=shape.duplicate() as StyleBoxFlat
	hover.bg_color=bg.lightened(0.08)
	var pressed:=shape.duplicate() as StyleBoxFlat
	pressed.bg_color=bg.darkened(0.12)
	button.add_theme_stylebox_override("normal",shape)
	button.add_theme_stylebox_override("hover",hover)
	button.add_theme_stylebox_override("pressed",pressed)
	button.add_theme_stylebox_override("disabled",shape)
	var focus:=StyleBoxFlat.new()
	focus.bg_color=Color.TRANSPARENT
	focus.border_color=FOCUS
	focus.set_border_width_all(3)
	focus.set_corner_radius_all(12)
	button.add_theme_stylebox_override("focus",focus)
	for mode in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		button.add_theme_color_override(mode,ink)
	button.add_theme_color_override("font_disabled_color",MUTED)


func _row()->HBoxContainer:
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",8)
	return row


func _cell_style(fill:Color,edge:Color,width:int)->StyleBoxFlat:
	var shape:=StyleBoxFlat.new()
	shape.bg_color=fill
	shape.border_color=edge
	shape.set_border_width_all(width)
	shape.set_corner_radius_all(10)
	shape.set_content_margin_all(4)
	return shape


func _tray_style()->StyleBoxFlat:
	var shape:=StyleBoxFlat.new()
	shape.bg_color=TRAY
	shape.set_corner_radius_all(16)
	shape.set_content_margin_all(8)
	shape.shadow_color=Color(0,0,0,0.3)
	shape.shadow_size=8
	shape.shadow_offset=Vector2(0,4)
	return shape


# ---------------------------------------------------------------- settings

func _load_reduce_motion()->bool:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return false
	var file:=FileAccess.open(SETTINGS_PATH,FileAccess.READ)
	if file==null:
		return false
	var parser:=JSON.new()
	if parser.parse(file.get_as_text())!=OK or typeof(parser.data)!=TYPE_DICTIONARY:
		return false
	return (parser.data as Dictionary).get("reduced_motion",false)==true


func _save_settings()->void:
	var file:=FileAccess.open(SETTINGS_PATH,FileAccess.WRITE)
	if file==null:
		push_warning(TITLE+" could not save display settings.")
		return
	file.store_string(JSON.stringify({"reduced_motion":reduce_motion}))
	file.close()
