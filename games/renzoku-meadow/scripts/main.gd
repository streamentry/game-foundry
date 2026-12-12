extends Control
## Standalone numeric/letter puzzle: distinct rules and art direction per game.
const SafeArea = preload("res://scripts/safe_area.gd")
const Feedback = preload("res://scripts/feedback.gd")
const Factory=preload("res://scripts/level_factory.gd")
const Rules=preload("res://scripts/rules.gd")
const Conflict=preload("res://scripts/conflict.gd")
const Progress=preload("res://scripts/progress.gd")
const Motion=preload("res://scripts/motion.gd")
const Hints=preload("res://scripts/hints.gd")
const HintLog=preload("res://scripts/hint_log.gd")
const Daily=preload("res://scripts/daily.gd")
const Milestones=preload("res://scripts/milestones.gd")
const DailyBoard=preload("res://scripts/daily_board.gd")
const Chapters=preload("res://scripts/chapters.gd")
const NeighboursText=preload("res://scripts/neighbours_text.gd")
const Bloom=preload("res://scripts/bloom.gd")
const MODE:String="renzoku"
const TITLE:String="Renzoku Meadow"
const SETTINGS_PATH:String="user://settings.json"
# Tokens (see DESIGN.md): paper/surface/soft from the icon's cream tiles and olive field.
const MEADOW:Color=Color("#3E5A2A")
const BED:Color=Color("#2B4220")
const PAPER:Color=Color("#F6F1DE")
const SURFACE:Color=Color("#FBF6E7")
const GIVEN:Color=Color("#CBD6A8")
const SOFT:Color=Color("#E6E9C9")
const INK:Color=Color("#262C24")
const INK_MUTED:Color=Color("#D5DCC0")
const ACCENT:Color=Color("#F2CC45")
const WHITE:Color=Color("#FFFFFF")
const SUCCESS:Color=Color("#A8DC8A")
const ERROR:Color=Color("#F2A190")
const GOLD:Color=Color("#F2CC45")
const EDGE:Color=Color("#BFC4A2")

var motion:=Motion.new()
var state:Dictionary={}
var level:Dictionary={}
var history:Array=[]
var selected:int=-1
var cells:Array=[]
var grid:GridContainer
var board:Control
var overlay:Control
const BAR_LEN:float=21.0
const BAR_THICK:float=7.0
var holder:VBoxContainer
var bed:PanelContainer
var bold_face:SystemFont
var title_face:SystemFont
var heading:Label
var feedback:Label
var progress_label:Label
var preview:Label
var next_button:Button
var prev_button:Button
var undo_button:Button
var erase_button:Button
var hint_button:Button
var tap_help:Label
var daily_button:Button
var daily_label:Label
var chapter_label:Label
## Today's board session. While open, the journey (state["level"], state["entries"],
## state["unlocked"]) is untouched; the daily board keeps its own entries.
var daily_session:bool=false
var daily_date:String=""
var daily_index:int=-1
var daily_entries:Array=[]
var daily_entries_date:String=""
## Extra line for the solve message (a newly earned badge), shown while solved.
var solve_message:String=""

func _ready()->void:
    motion.watch_buttons(self)
    state=Progress.load_saved()
    motion.reduced_motion=_read_reduced_motion()
    _build_ui()
    _load_level()
    get_viewport().size_changed.connect(_fit_board)
    # A player who closed the app mid-daily comes back to today's board (G7).
    if DailyBoard.was_open(Daily.today()):
        _toggle_daily()

static func _read_reduced_motion()->bool:
    if not FileAccess.file_exists(SETTINGS_PATH):return false
    var file:=FileAccess.open(SETTINGS_PATH,FileAccess.READ)
    if file==null:return false
    var parser:=JSON.new()
    if parser.parse(file.get_as_text())!=OK or typeof(parser.data)!=TYPE_DICTIONARY:return false
    var flag:Variant=parser.data.get("reduced_motion",false)
    return typeof(flag)==TYPE_BOOL and bool(flag)

func _on_reduce_motion_toggled(on:bool)->void:
    motion.reduced_motion=on
    var file:=FileAccess.open(SETTINGS_PATH,FileAccess.WRITE)
    if file==null:
        push_warning(TITLE+" could not save its motion setting.")
        return
    file.store_string(JSON.stringify({"reduced_motion":on}))
    file.close()

func _label(value:String,px:int,color:Color=PAPER)->Label:
    var item:=Label.new()
    item.text=value
    item.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
    item.add_theme_font_size_override("font_size",px)
    item.add_theme_color_override("font_color",color)
    item.add_theme_color_override("font_focus_color", color)
    item.add_theme_color_override("font_hover_pressed_color", color)
    return item

## `focused` here means the cell is the selected one (state, not keyboard focus).
func _style(item:Button,background:Color,color:Color,focused:bool=false)->void:
    var raised:=not item.disabled
    # The selected square has a 5 px frame and a gold halo, heavier than a given's 3 px
    # frame, so selection and givens differ by weight in grayscale as well as by colour.
    var normal:=_tile(background,INK if focused else EDGE,5 if focused else 1,raised)
    var hover:=_tile(background.lerp(WHITE,0.35) if background!=SURFACE else WHITE,INK,5 if focused else 2,raised)
    if focused:
        for box in [normal,hover]:
            box.shadow_color=GOLD
            box.shadow_size=4
            box.shadow_offset=Vector2.ZERO
    var pressed:=_tile(background.darkened(0.08),INK,3,false)
    # A given (disabled) tile has the heavy frame: its weight, not its tint alone, marks it.
    var disabled:=_tile(background,INK,3,false)
    item.add_theme_stylebox_override("normal",normal)
    item.add_theme_stylebox_override("hover",hover)
    item.add_theme_stylebox_override("pressed",pressed)
    item.add_theme_stylebox_override("disabled",disabled)
    var focus:=StyleBoxFlat.new()
    focus.bg_color=Color.TRANSPARENT
    focus.border_color=INK
    focus.set_border_width_all(3)
    focus.set_corner_radius_all(11)
    focus.shadow_color=GOLD
    focus.shadow_size=2
    item.add_theme_stylebox_override("focus",focus)
    for mode in ["font_color","font_hover_color","font_pressed_color","font_disabled_color","font_hover_pressed_color"]:
        item.add_theme_color_override(mode,color)
    # The focus box is drawn with a gold halo fill, so focused text is always ink (U4).
    item.add_theme_color_override("font_focus_color",INK)

func _tile(background:Color,border:Color,width:int,raised:bool)->StyleBoxFlat:
    var shape:=StyleBoxFlat.new()
    shape.bg_color=background
    shape.border_color=border
    shape.set_border_width_all(width)
    shape.set_corner_radius_all(11)
    if raised:
        shape.shadow_color=Color(0.15,0.17,0.1,0.18)
        shape.shadow_size=3
        shape.shadow_offset=Vector2(0,2)
    return shape

## Button weights (DESIGN.md section 5): the keypad is the one filled group; outline for
## the tools; quiet text for navigation and sharing.
const KIND_PRIMARY:="primary"
const KIND_OUTLINE:="outline"
const KIND_QUIET:="quiet"
const KIND_TONAL:="tonal"

func _button(value:String,action:Callable,kind:String=KIND_OUTLINE)->Button:
    var item:=Button.new()
    item.text=value
    item.accessibility_name=tr(value)
    item.custom_minimum_size=Vector2(0,54)
    item.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    item.add_theme_font_size_override("font_size",17)
    item.pressed.connect(action)
    _restyle(item,kind)
    return item

func _restyle(item:Button,kind:String)->void:
    if kind==KIND_PRIMARY:
        _style(item,GOLD,INK)
        return
    if kind==KIND_TONAL:
        # The one tonal tool (Undo): the outline weight plus a soft fill, so it reads heavier.
        _style(item,SOFT,INK)
        item.add_theme_stylebox_override("normal",_tile(SOFT,INK,2,true))
        item.add_theme_stylebox_override("hover",_tile(SOFT.lerp(WHITE,0.5),INK,2,false))
        item.add_theme_stylebox_override("pressed",_tile(SOFT.darkened(0.08),ACCENT,3,false))
        item.add_theme_stylebox_override("disabled",_tile(SOFT,EDGE,2,false))
        return
    if kind==KIND_OUTLINE:
        _style(item,PAPER,INK)
        item.add_theme_stylebox_override("normal",_tile(PAPER,INK,2,true))
        item.add_theme_stylebox_override("hover",_tile(SOFT,INK,2,false))
        item.add_theme_stylebox_override("pressed",_tile(SOFT,ACCENT,3,false))
        item.add_theme_stylebox_override("disabled",_tile(PAPER,EDGE,2,false))
        return
    # Quiet text on the meadow: no fill and no frame until hovered or pressed.
    _style(item,MEADOW,INK_MUTED)
    item.add_theme_stylebox_override("normal",_tile(MEADOW,MEADOW,0,false))
    item.add_theme_stylebox_override("hover",_tile(BED,BED,0,false))
    item.add_theme_stylebox_override("pressed",_tile(BED,ACCENT,2,false))
    item.add_theme_stylebox_override("disabled",_tile(MEADOW,MEADOW,0,false))

func _row()->HBoxContainer:
    var row:=HBoxContainer.new()
    row.add_theme_constant_override("separation",8)
    return row

func _build_ui()->void:
    var bg:=ColorRect.new()
    bg.color=MEADOW
    bg.mouse_filter=Control.MOUSE_FILTER_IGNORE
    add_child(bg)
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var scroll:=ScrollContainer.new()
    scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER  # scrolls by touch; no permanent bar
    add_child(scroll)
    scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    SafeArea.attach(scroll)
    (func() -> void: Feedback.attach_toggles(self)).call_deferred()
    scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
    var margin:=MarginContainer.new()
    scroll.add_child(margin)
    margin.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    for kv in [["margin_left",16],["margin_right",16],["margin_top",22],["margin_bottom",24]]:
        margin.add_theme_constant_override(kv[0],kv[1])
    var column:=VBoxContainer.new()
    margin.add_child(column)
    column.add_theme_constant_override("separation",12)
    column.add_child(_label("RENZOKU MEADOW / THE SPACES BETWEEN",16,ACCENT))
    title_face=SystemFont.new()
    title_face.font_names=PackedStringArray(["Georgia","Noto Serif","serif"])  # z4: not ui
    title_face.font_weight=700
    bold_face=SystemFont.new()
    bold_face.font_names=PackedStringArray(["Georgia","Noto Serif","serif"])  # z4: not ui
    bold_face.font_weight=700
    var title:=_label("Every neighbor tells a story.",28)
    title.add_theme_font_override("font",title_face)
    column.add_child(title)
    column.add_child(_label("Fill 1 to 4 in every row and column. A gold bar between two squares means their numbers differ by exactly one. No bar means they must not.",16))
    heading=_label("",16)
    column.add_child(heading)
    # One muted meta line: the chapter, then the badges and the next goal.
    chapter_label=_label("",16,INK_MUTED)
    column.add_child(chapter_label)
    var centered:=CenterContainer.new()
    column.add_child(centered)
    holder=VBoxContainer.new()
    holder.add_theme_constant_override("separation",7)
    bed=PanelContainer.new()
    var bed_box:=StyleBoxFlat.new()
    bed_box.bg_color=BED
    bed_box.set_corner_radius_all(16)
    bed_box.set_content_margin_all(12)
    bed.add_theme_stylebox_override("panel",bed_box)
    bed.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
    bed.add_child(holder)
    centered.add_child(bed)
    grid=GridContainer.new()
    grid.columns=4
    grid.add_theme_constant_override("h_separation",3)
    grid.add_theme_constant_override("v_separation",4)
    holder.add_child(grid)
    preview=_label("",16,ACCENT)
    column.add_child(preview)
    progress_label=_label("",16)
    column.add_child(progress_label)
    feedback=_label("",16)
    column.add_child(feedback)
    var keypad:=GridContainer.new()
    keypad.columns=4
    keypad.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    keypad.add_theme_constant_override("h_separation",7)
    keypad.add_theme_constant_override("v_separation",7)
    for digit in range(1,5):
        keypad.add_child(_button(str(digit),_enter.bind(digit),KIND_PRIMARY))
    column.add_child(keypad)
    tap_help=_label("Tap a square, then choose its digit.",16)
    column.add_child(tap_help)
    # Utility row, always present from the start of a board, directly under the pad.
    # Button row wraps onto a second line when the text is too wide (QA Z4, Larger text).
    var actions:=HFlowContainer.new()
    actions.add_theme_constant_override("h_separation",8)
    actions.add_theme_constant_override("v_separation",8)
    undo_button=_button("Undo",_undo,KIND_TONAL)
    actions.add_child(undo_button)
    erase_button=_button("Erase",_enter.bind(0),KIND_OUTLINE)
    actions.add_child(erase_button)
    hint_button=_button("Hint",_hint,KIND_OUTLINE)
    hint_button.accessibility_description=tr("First press shows where to look. Press again to fill in one number.")
    actions.add_child(hint_button)
    actions.add_child(_button("Restart",_restart,KIND_OUTLINE))
    column.add_child(actions)
    var navigation:=_row()
    prev_button=_button("Previous",_previous,KIND_QUIET)
    next_button=_button("Next",_next,KIND_QUIET)
    navigation.add_child(prev_button)
    navigation.add_child(next_button)
    column.add_child(navigation)
    daily_button=_button("Today's board",_toggle_daily,KIND_QUIET)
    daily_button.accessibility_description=tr("Plays the same board as everyone today. Does not change your progress.")
    column.add_child(daily_button)
    daily_label=_label("",16,INK_MUTED)
    column.add_child(daily_label)
    column.add_child(_button("Copy challenge",_share,KIND_QUIET))
    # Settings last: the switches sit at the foot of the column.
    var reduce:=CheckButton.new()
    reduce.text="Reduce motion"
    reduce.accessibility_name=tr("Reduce motion")
    reduce.custom_minimum_size=Vector2(0,48)
    reduce.add_theme_font_size_override("font_size",16)
    reduce.add_theme_color_override("font_color",PAPER)
    reduce.add_theme_color_override("font_focus_color", PAPER)
    reduce.add_theme_color_override("font_hover_pressed_color", PAPER)
    reduce.button_pressed=motion.reduced_motion
    reduce.toggled.connect(_on_reduce_motion_toggled)
    column.add_child(reduce)

## Board squares are 76 px where the screen allows. On a narrow phone (375 px) the
## page margins (2 x 16) and the bed padding (2 x 12) leave less than 4 x 76 + 3 x 12,
## so the squares shrink to fit instead of pushing the board past the screen edge.
const CELL_MAX:=76
const CELL_MIN:=60
const CELL_GAP:=12
const PAGE_AND_BED_INSET:=2*16+2*12

func _cell_px()->int:
    var width:float=get_viewport().get_visible_rect().size.x if is_inside_tree() else 414.0
    var fit:int=int(floor((width-PAGE_AND_BED_INSET-3*CELL_GAP)/4.0))
    return clampi(fit,CELL_MIN,CELL_MAX)

func _board_px(cell:int)->float:
    return float(4*cell+3*CELL_GAP)

## Re-fits the board after a size change (rotation, split view).
func _fit_board()->void:
    if board==null:return
    var cell:int=_cell_px()
    for item in cells:
        (item as Button).custom_minimum_size=Vector2(cell,cell)
    board.custom_minimum_size=Vector2(_board_px(cell),_board_px(cell))

func _cell(label:String,size_px:int,action:Callable)->Button:
    var item:=Button.new()
    item.text=label
    var cell:int=_cell_px()
    item.custom_minimum_size=Vector2(cell,cell)
    item.add_theme_font_size_override("font_size",size_px)
    item.accessibility_name=label
    if action.is_valid():item.pressed.connect(action)
    return item

## Today's board. Opening it keeps the journey level; "Back to my boards" returns to it.
## Today's entries are kept in memory for the day (not saved between launches).
func _toggle_daily()->void:
    if daily_session:
        DailyBoard.save(daily_date,false,_daily_state())
        daily_session=false
    else:
        var today:String=Daily.today()
        daily_session=true
        daily_date=today
        daily_index=Daily.index_for(today,Factory.COUNT)
        if daily_entries_date!=today:
            daily_entries=_saved_daily_entries(daily_index)
            daily_entries_date=today
        if daily_entries.is_empty():
            daily_entries=Rules.blank(Factory.make(daily_index))
        DailyBoard.save(daily_date,true,_daily_state())
    _load_level()

## What is kept on disk for today's board (G7): its entries and the journey's unlocked count.
func _daily_state()->Dictionary:
    return {"version":Progress.VERSION,"level":daily_index,"unlocked":int(state["unlocked"]),"entries":daily_entries}

## Today's entries saved when the app last closed. Used only for the same board and only when
## the game's own check passes; a saved board for another date is never used.
func _saved_daily_entries(index:int)->Array:
    var raw:Dictionary=DailyBoard.state_for(Daily.today())
    if raw.is_empty() or typeof(raw.get("level"))!=TYPE_FLOAT and typeof(raw.get("level"))!=TYPE_INT:return []
    if int(raw["level"])!=index or not Rules.valid_entries(Factory.make(index),raw.get("entries",null)):return []
    var entries:Array=[]
    for value in raw["entries"]:entries.append(int(value))
    return entries

func _board_index()->int:
    return daily_index if daily_session else int(state["level"])

func _hint_key()->String:
    return Daily.level_key(daily_date) if daily_session else str(int(state["level"]))

func _entries()->Array:
    return daily_entries if daily_session else state["entries"]

func _store_entries(entries:Array)->void:
    if daily_session:
        daily_entries=entries
    else:
        state["entries"]=entries

func _place(index:int,value:int)->bool:
    if daily_session:
        return Progress.place(daily_entries,level,index,value)
    return Progress.update(state,index,value)

## Solve bookkeeping for the board just completed. Returns a line for the solve message.
func _on_solved()->String:
    if daily_session:
        Daily.record_solve(daily_date)
        return ""
    var line:String=Milestones.record(str(int(state["level"])),Factory.COUNT)
    var board_number:int=int(state["level"])+1
    if Chapters.is_last_in_chapter(board_number,Factory.COUNT):
        line=(line+" " if line!="" else "")+tr("Chapter complete: %s.")%Chapters.name_of(board_number)
    return line

## "Badges: ...  •  N more boards to the ... badge." for the level heading.
func _journey_text()->String:
    var parts:PackedStringArray=[]
    for line in [Milestones.badges_text(Factory.COUNT),Milestones.next_text(Factory.COUNT)]:
        if line!="":parts.append(line)
    return "  •  ".join(parts)

## One muted meta line under the heading: the chapter (journey only), then the badges and next goal.
func _refresh_meta()->void:
    var parts:PackedStringArray=[]
    if not daily_session:
        parts.append(Chapters.line(int(state["level"])+1,Factory.COUNT))
    if _journey_text()!="":parts.append(_journey_text())
    chapter_label.text="  •  ".join(parts)
    chapter_label.visible=chapter_label.text!=""

func _load_level(direction:int=0)->void:
    level=Factory.make(_board_index())
    history.clear()
    HintLog.reset_pending()
    solve_message=""
    selected=-1
    for child in holder.get_children():
        holder.remove_child(child)
        child.queue_free()
    cells.clear()
    board=null
    overlay=null
    # The board is a fixed square: the grid fills it and the marker overlay sits on top.
    board=Control.new()
    board.custom_minimum_size=Vector2(_board_px(_cell_px()),_board_px(_cell_px()))
    holder.add_child(board)
    grid=GridContainer.new()
    grid.columns=4
    grid.add_theme_constant_override("h_separation",CELL_GAP)
    grid.add_theme_constant_override("v_separation",CELL_GAP)
    board.add_child(grid)
    grid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    overlay=Control.new()
    overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE
    board.add_child(overlay)
    overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    overlay.draw.connect(_draw_markers)
    overlay.resized.connect(overlay.queue_redraw)
    var fixed:Dictionary=Rules.givens(level)
    for i in range(16):
        var item:Button=_cell("",21,_select.bind(i))
        item.disabled=fixed.has(i)
        grid.add_child(item)
        cells.append(item)
        if selected<0 and not fixed.has(i):selected=i
    # Navigation slides the board in; first load and restart stagger the cells in reading order.
    if direction!=0:motion.slide_swap(bed,direction)
    else:motion.stagger_in(cells)
    _refresh()

func _select(index:int)->void:
    if Rules.givens(level).has(index):return
    selected=index
    if index>=0 and index<cells.size():motion.press(cells[index])
    _refresh()

func _enter(value:int)->void:
    if selected<0 or selected>=_entries().size():return
    _set_entry(selected,value)

## The one move path for typed digits, the keypad and Hint reveals (undoable).
func _set_entry(index:int,value:int)->void:
    if index<0 or index>=_entries().size():return
    if int(_entries()[index])==value:return
    selected=index
    var before:Array=_entries().duplicate()
    history.append(before.duplicate())
    if history.size()>60:history.pop_front()
    if not _place(index,value):
        history.pop_back()
        if index<cells.size():motion.shake(cells[index])
        return
    var solved_now:bool=Rules.complete(level,_entries()) and not Rules.complete(level,before)
    if solved_now:solve_message=_on_solved()
    _save()
    _animate_entry(before,value)
    _refresh()
    var conflict:Dictionary=Conflict.first(level,_entries())
    if not conflict.is_empty():
        for c in conflict["cells"]:
            if int(c)<cells.size():motion.pulse(cells[int(c)],0.06)

## Visual only: the state has already changed. Pop the placed cell, then sweep any
## row/column that just completed, or the whole board when it is solved.
func _animate_entry(before:Array,value:int)->void:
    if selected>=cells.size():return
    if value>0:motion.pop(cells[selected])
    var after:Array=_entries()
    var board:Dictionary=level
    if Rules.complete(board,after) and not Rules.complete(board,before):
        motion.sweep(cells,GOLD)
        motion.celebrate(self,grid.get_global_rect().get_center(),[ACCENT,SUCCESS,GOLD])
        return
    for group in _groups():
        if _full(after,group) and not _full(before,group):
            var group_cells:Array=[]
            for index in group:group_cells.append(cells[index])
            motion.sweep(group_cells,GOLD)

static func _groups()->Array:
    var out:Array=[]
    for k in range(4):
        out.append([k*4,k*4+1,k*4+2,k*4+3])
        out.append([k,k+4,k+8,k+12])
    return out

static func _full(entries:Array,group:Array)->bool:
    for index in group:
        if int(entries[index])==0:return false
    return true

## Sides of square i that carry a gold bar (raw keys: right, left, below, above).
func _bar_sides(i:int,dots:Dictionary)->PackedStringArray:
    var out:PackedStringArray=[]
    if i%4<3 and dots.has("%d-%d"%[i,i+1]):out.append("right")
    if i%4>0 and dots.has("%d-%d"%[i-1,i]):out.append("left")
    if i<12 and dots.has("%d-%d"%[i,i+4]):out.append("below")
    if i>=4 and dots.has("%d-%d"%[i-4,i]):out.append("above")
    return out

func _side_words(sides:PackedStringArray)->PackedStringArray:
    var out:PackedStringArray=[]
    for side in sides:out.append(tr(side))
    return out

## Hint: the first press points at a wrong digit or at the row and column to look at;
## the second press (same board) fills in one digit through _set_entry.
func _hint()->void:
    var index:int=_board_index()
    var hint:Dictionary=Hints.next_hint(level,_entries(),Factory.reference_solution(index))
    var action:String=HintLog.step(_hint_key(),str(_entries()),hint)
    if action=="reveal":
        var cell_index:int=int(hint["cells"][0])
        _set_entry(cell_index,int(hint["value"]))
        if not Rules.complete(level,_entries()):_say(str(hint["reveal_text"]))
        cells[cell_index].grab_focus()
        return
    if action=="mistake":
        selected=int(hint["cells"][0])
        _refresh()
        motion.pulse(cells[selected],0.08)
        cells[selected].grab_focus()
        Feedback.play("tap",self)
    elif action=="nudge":
        for i in hint["area"]:motion.pulse(cells[int(i)],0.08)
        Feedback.play("tap",self)
    _say(str(hint["text"]))

## Status line for hint text: ink colour, never the error colour.
func _say(text:String)->void:
    feedback.text=text
    feedback.add_theme_color_override("font_color",PAPER)
    feedback.add_theme_color_override("font_focus_color", PAPER)
    feedback.add_theme_color_override("font_hover_pressed_color", PAPER)

func _undo()->void:
    if history.is_empty():return
    _store_entries(history.pop_back())
    HintLog.reset_pending()
    _save()
    _refresh()

func _restart()->void:
    history.clear()
    HintLog.reset_pending()
    _store_entries(Rules.blank(level))
    _save()
    _refresh()
    motion.stagger_in(cells)

func _next()->void:
    if daily_session or not Progress.can_advance(state):return
    Progress.set_level(state,int(state["level"])+1)
    _save()
    _load_level(1)

func _previous()->void:
    if daily_session or int(state["level"])==0:return
    Progress.set_level(state,int(state["level"])-1)
    _save()
    _load_level(-1)

func _refresh()->void:
    if daily_session:
        heading.text=tr("TODAY'S BOARD  •  %s")%str(level["name"])
    else:
        heading.text=tr("PUZZLE %d OF %d  •  %s")%[int(state["level"])+1,Factory.COUNT,str(level["name"])]
    var filled:int=0
    for value in _entries():
        if int(value)>0:filled+=1
    var dots:Dictionary={}
    var clues:Dictionary=Rules.givens(level)
    for pair in level["dots"]:
        dots["%d-%d"%[int(pair[0]),int(pair[1])]]=true
    for i in range(16):
        var item:Button=cells[i]
        var marks:PackedStringArray=_bar_sides(i,dots)
        var val:int=int(_entries()[i])
        var clue:bool=clues.has(i)
        # Markers are drawn by the overlay in the gaps; the tile shows its digit.
        # A clue is a heavy frame with a bold numeral (no word on the tile), so it differs from a player digit by shape.
        item.text=str(val) if val>0 else ""
        if clue:item.add_theme_font_override("font",bold_face)
        else:item.remove_theme_font_override("font")
        item.accessibility_name=tr("Row %d column %d, %s%s%s")%[
            int(i/4)+1,i%4+1,str(val) if val>0 else tr("empty"),tr(", clue, locked") if clue else "",tr(", gold bars to ")+(", ".join(_side_words(marks)) if not marks.is_empty() else tr("none"))]
        item.tooltip_text=item.accessibility_name
        _style(item,GIVEN if item.disabled else SURFACE,INK,i==selected)
    progress_label.text=tr("%d of %d numbers entered")%[filled,_entries().size()]
    preview.text=NeighboursText.sentence(level,selected) if selected>=0 else ""
    var solved:bool=Rules.complete(level,_entries())
    var status_text:String=Rules.status(level,_entries())
    if solved:
        if solve_message!="":status_text+=" "+solve_message
        if HintLog.used(_hint_key())>0:status_text+=" "+HintLog.solved_note(_hint_key())
    elif Rules.conflicting(level,_entries()):
        var conflict:Dictionary=Conflict.first(level,_entries())
        if not conflict.is_empty():status_text=str(conflict["text"])
    feedback.text=status_text
    # Colour supports the text cue; the words alone already carry the meaning.
    var tone:Color=PAPER
    if solved:tone=SUCCESS
    elif Rules.conflicting(level,_entries()):tone=ERROR
    feedback.add_theme_color_override("font_color",tone)
    feedback.add_theme_color_override("font_focus_color", tone)
    feedback.add_theme_color_override("font_hover_pressed_color", tone)
    if overlay!=null:
        overlay.queue_redraw()
        overlay.queue_redraw.call_deferred()
    _refresh_meta()
    # The tap help is for the first journey board only.
    tap_help.visible=not daily_session and int(state["level"])==0
    daily_button.text="Back to my boards" if daily_session else "Today's board"
    daily_button.accessibility_name=tr(daily_button.text)
    daily_label.text=Daily.status_text(Daily.today())
    undo_button.disabled=history.is_empty()
    erase_button.disabled=selected<0 or Rules.givens(level).has(selected)
    hint_button.disabled=solved
    next_button.disabled=daily_session or not Progress.can_advance(state)
    prev_button.disabled=daily_session or int(state["level"])==0

## Draws one gold bar per dotted edge in the gap between its two tiles (see DESIGN.md §5).
## Satisfied bars are success green, broken ones error red; an undotted pair that is
## consecutive is also drawn as a broken bar. Open edges are gold until both are filled.
func _draw_markers()->void:
    if overlay==null or cells.size()!=16:return
    var origin:Vector2=overlay.get_global_rect().position
    var solved:bool=Rules.complete(level,_entries())
    for edge in Rules.edges():
        var a:int=int(edge[0])
        var b:int=int(edge[1])
        var marked:bool=Rules.marked(level,a,b)
        var status:String=Rules.edge_state(level,_entries(),a,b)
        # Dotted edges always show a bar (gold while open); undotted edges show only a broken rule.
        if not marked and status!="bad":continue
        var fill:Color=GOLD
        if status=="ok":fill=SUCCESS
        elif status=="bad":fill=ERROR
        var rect:Rect2=_bar_rect(a,b,origin)
        # The shape carries the state as well as the colour: open = one solid bar, satisfied = solid
        # with a dark centre dot, broken = two pieces with a gap (see DESIGN.md, section 5).
        var pieces:Array=[rect]
        if status=="bad":pieces=_broken_pieces(rect,b==a+1)
        for piece in pieces:
            var shape:=StyleBoxFlat.new()
            shape.bg_color=fill
            shape.set_corner_radius_all(4)
            shape.border_color=fill.darkened(0.45)
            shape.set_border_width_all(1)
            overlay.draw_style_box(shape,piece)
        if status=="ok":
            # A solved board blooms: the flower replaces the centre dot (DESIGN.md section 6).
            if solved:_draw_bloom(rect.get_center())
            else:overlay.draw_circle(rect.get_center(),2.5,INK)

## Overlay-local bar rectangle for the edge between cells a and b (a < b).
func _bar_rect(a:int,b:int,origin:Vector2)->Rect2:
    var ra:Rect2=Rect2(cells[a].get_global_rect().position-origin,cells[a].size)
    var rb:Rect2=Rect2(cells[b].get_global_rect().position-origin,cells[b].size)
    if b==a+1:
        # Horizontal neighbours: a vertical bar centred in the vertical gap.
        var gap_x:float=(ra.end.x+rb.position.x)*0.5
        return Rect2(gap_x-BAR_THICK*0.5,ra.get_center().y-BAR_LEN*0.5,BAR_THICK,BAR_LEN)
    # Vertical neighbours: a horizontal bar centred in the horizontal gap.
    var gap_y:float=(ra.end.y+rb.position.y)*0.5
    return Rect2(ra.get_center().x-BAR_LEN*0.5,gap_y-BAR_THICK*0.5,BAR_LEN,BAR_THICK)

## Flower centres (overlay-local) that _draw_markers draws for the current board; empty unless solved.
func bloom_centers()->Array:
    var out:Array=[]
    if overlay==null or cells.size()!=16 or not Rules.complete(level,_entries()):return out
    var origin:Vector2=overlay.get_global_rect().position
    for edge in Rules.edges():
        var a:int=int(edge[0])
        var b:int=int(edge[1])
        if not Rules.marked(level,a,b):continue
        out.append(_bar_rect(a,b,origin).get_center())
    return out

## Static five-petal flower: cream petals with a green outline and a gold heart. No tween, no timer,
## so it looks the same with Reduce motion on.
func _draw_bloom(center:Vector2)->void:
    var petal_centres:Array=Bloom.petals(center)
    for petal in petal_centres:
        overlay.draw_circle(petal,Bloom.PETAL_R,SURFACE)
    for petal in petal_centres:
        overlay.draw_arc(petal,Bloom.PETAL_R,0.0,TAU,16,SUCCESS,1.0)
    overlay.draw_circle(center,Bloom.HEART_R,GOLD)
    overlay.draw_arc(center,Bloom.HEART_R,0.0,TAU,16,SUCCESS,1.0)

## A broken bar: the bar split into two pieces with a small gap in the middle.
static func _broken_pieces(rect:Rect2,vertical:bool)->Array:
    var gap:float=5.0
    if vertical:
        var half_y:float=(rect.size.y-gap)*0.5
        return [Rect2(rect.position,Vector2(rect.size.x,half_y)),
            Rect2(rect.position+Vector2(0.0,half_y+gap),Vector2(rect.size.x,half_y))]
    var half_x:float=(rect.size.x-gap)*0.5
    return [Rect2(rect.position,Vector2(half_x,rect.size.y)),
        Rect2(rect.position+Vector2(half_x+gap,0.0),Vector2(half_x,rect.size.y))]

func _save()->void:
    if not Progress.save(state):push_warning(TITLE+" could not save its offline progress.")
    if daily_session:DailyBoard.save(daily_date,true,_daily_state())

func _share()->void:
    var message:String=tr("%s: try puzzle %d")%[TITLE,int(state["level"])+1]
    if OS.has_feature("web"):
        var base:Variant=JavaScriptBridge.eval("window.location.origin + window.location.pathname",true)
        if typeof(base)==TYPE_STRING and str(base).begins_with("http"):
            message+="\n"+str(base)+"?level="+str(int(state["level"])+1)
    DisplayServer.clipboard_set(message)
    feedback.text=tr("Challenge text prepared (clipboard permission may vary).")
