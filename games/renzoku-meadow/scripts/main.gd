extends Control
## Standalone numeric/letter puzzle: distinct rules and art direction per game.
const SafeArea = preload("res://scripts/safe_area.gd")
const Feedback = preload("res://scripts/feedback.gd")
const Factory=preload("res://scripts/level_factory.gd")
const Rules=preload("res://scripts/rules.gd")
const Progress=preload("res://scripts/progress.gd")
const Motion=preload("res://scripts/motion.gd")
const Hints=preload("res://scripts/hints.gd")
const HintLog=preload("res://scripts/hint_log.gd")
const Daily=preload("res://scripts/daily.gd")
const Milestones=preload("res://scripts/milestones.gd")
const DailyBoard=preload("res://scripts/daily_board.gd")
const Chapters=preload("res://scripts/chapters.gd")
const MODE:String="renzoku"
const TITLE:String="Renzoku Meadow"
const SETTINGS_PATH:String="user://settings.json"
# Tokens (see DESIGN.md): paper/surface/soft from the icon's cream tiles and olive field.
const PAPER:Color=Color("#F6F1DE")
const SURFACE:Color=Color("#FBF6E7")
const SOFT:Color=Color("#E6E9C9")
const INK:Color=Color("#262C24")
const INK_MUTED:Color=Color("#4F5643")
const ACCENT:Color=Color("#5C6B25")
const WHITE:Color=Color("#FFFFFF")
const SUCCESS:Color=Color("#33601F")
const ERROR:Color=Color("#9A3324")
const GOLD:Color=Color("#F2CC45")
const EDGE:Color=Color("#BFC4A2")

var motion:=Motion.new()
var state:Dictionary={}
var level:Dictionary={}
var history:Array=[]
var selected:int=-1
var cells:Array=[]
var upper_cells:Dictionary={}
var grid:GridContainer
var board:Control
var overlay:Control
const BAR_LEN:float=21.0
const BAR_THICK:float=7.0
var holder:VBoxContainer
var heading:Label
var feedback:Label
var progress_label:Label
var preview:Label
var next_button:Button
var prev_button:Button
var undo_button:Button
var hint_button:Button
var journey_label:Label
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
    state=Progress.load_saved()
    motion.reduced_motion=_read_reduced_motion()
    _build_ui()
    _load_level()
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

func _label(value:String,px:int,color:Color=INK)->Label:
    var item:=Label.new()
    item.text=value
    item.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
    item.add_theme_font_size_override("font_size",px)
    item.add_theme_color_override("font_color",color)
    return item

## `focused` here means the cell is the selected one (state, not keyboard focus).
func _style(item:Button,background:Color,color:Color,focused:bool=false)->void:
    var raised:=not item.disabled
    var normal:=_tile(background,ACCENT if focused else EDGE,3 if focused else 1,raised)
    var hover:=_tile(background.lerp(WHITE,0.35) if background!=SURFACE else WHITE,ACCENT,3 if focused else 2,raised)
    var pressed:=_tile(background.darkened(0.08),ACCENT,3,false)
    var disabled:=_tile(background,EDGE if not focused else ACCENT,1,false)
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
    for mode in ["font_color","font_hover_color","font_pressed_color","font_disabled_color"]:
        item.add_theme_color_override(mode,color)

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

func _button(value:String,action:Callable,primary:bool=false)->Button:
    var item:=Button.new()
    item.text=value
    item.accessibility_name=value
    item.custom_minimum_size=Vector2(0,54)
    item.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    item.add_theme_font_size_override("font_size",17)
    _style(item,ACCENT if primary else SOFT,WHITE if primary else INK)
    item.pressed.connect(action)
    return item

func _row()->HBoxContainer:
    var row:=HBoxContainer.new()
    row.add_theme_constant_override("separation",8)
    return row

func _build_ui()->void:
    var bg:=ColorRect.new()
    bg.color=PAPER
    bg.mouse_filter=Control.MOUSE_FILTER_IGNORE
    add_child(bg)
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var scroll:=ScrollContainer.new()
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
    column.add_child(_label("RENZOKU / THE SPACES BETWEEN",16,ACCENT))
    column.add_child(_label("Every neighbor tells a story.",27))
    column.add_child(_label("Fill 1–4 in every row and column. A marked edge means the two numbers differ by exactly one. An unmarked edge means they do NOT differ by one.",16))
    heading=_label("",16)
    column.add_child(heading)
    chapter_label=_label("",16,INK_MUTED)
    column.add_child(chapter_label)
    journey_label=_label("",16,INK_MUTED)
    column.add_child(journey_label)
    var centered:=CenterContainer.new()
    column.add_child(centered)
    holder=VBoxContainer.new()
    holder.add_theme_constant_override("separation",7)
    centered.add_child(holder)
    grid=GridContainer.new()
    grid.columns=7 if MODE=="vowel" else 4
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
    keypad.columns=5 if MODE=="vowel" else (3 if MODE=="pyramid" else 4)
    keypad.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    keypad.add_theme_constant_override("h_separation",7)
    keypad.add_theme_constant_override("v_separation",7)
    var labels:Array=["A","E","I","O","U"] if MODE=="vowel" else (
        ["1","2","3","4","5","6","7","8","9"] if MODE=="pyramid" else ["1","2","3","4"])
    for i in range(labels.size()):
        keypad.add_child(_button(str(labels[i]),_enter.bind(i+1),true))
    column.add_child(keypad)
    column.add_child(_label("A gold bar between two squares means their numbers differ by one. No bar means they must not. Tap a square, then choose its digit.",16))
    var reduce:=CheckButton.new()
    reduce.text="Reduce motion"
    reduce.accessibility_name="Reduce motion"
    reduce.custom_minimum_size=Vector2(0,48)
    reduce.add_theme_font_size_override("font_size",16)
    reduce.add_theme_color_override("font_color",INK)
    reduce.button_pressed=motion.reduced_motion
    reduce.toggled.connect(_on_reduce_motion_toggled)
    column.add_child(reduce)
    var actions:=_row()
    undo_button=_button("Undo",_undo)
    actions.add_child(undo_button)
    hint_button=_button("Hint",_hint)
    hint_button.accessibility_description="First press shows where to look. Press again to fill in one number."
    actions.add_child(hint_button)
    actions.add_child(_button("Erase",_enter.bind(0)))
    actions.add_child(_button("Restart",_restart))
    column.add_child(actions)
    var navigation:=_row()
    prev_button=_button("Previous",_previous)
    next_button=_button("Next",_next,true)
    navigation.add_child(prev_button)
    navigation.add_child(next_button)
    column.add_child(navigation)
    daily_button=_button("Today's board",_toggle_daily)
    daily_button.accessibility_description="Plays the same board as everyone today. Does not change your progress."
    column.add_child(daily_button)
    daily_label=_label("",16,INK_MUTED)
    column.add_child(daily_label)
    column.add_child(_button("Copy challenge",_share))

func _cell(label:String,size_px:int,action:Callable)->Button:
    var item:=Button.new()
    item.text=label
    item.custom_minimum_size=Vector2(76,76) if MODE!="vowel" else Vector2(43,51)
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
        line=(line+" " if line!="" else "")+"Chapter complete: %s."%Chapters.name_of(board_number)
    return line

## "Badges: ...  •  N more boards to the ... badge." for the level heading.
func _journey_text()->String:
    var parts:PackedStringArray=[]
    for line in [Milestones.badges_text(Factory.COUNT),Milestones.next_text(Factory.COUNT)]:
        if line!="":parts.append(line)
    return "  •  ".join(parts)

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
    upper_cells.clear()
    board=null
    overlay=null
    if MODE=="renzoku":
        # The board is a fixed square: the grid fills it and the marker overlay sits on top.
        board=Control.new()
        board.custom_minimum_size=Vector2(4*76+3*12,4*76+3*12)
        holder.add_child(board)
        grid=GridContainer.new()
        grid.columns=4
        grid.add_theme_constant_override("h_separation",12)
        grid.add_theme_constant_override("v_separation",12)
        board.add_child(grid)
        grid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        overlay=Control.new()
        overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE
        board.add_child(overlay)
        overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        overlay.draw.connect(_draw_markers)
        overlay.resized.connect(overlay.queue_redraw)
    else:
        grid=GridContainer.new()
        grid.columns=7 if MODE=="vowel" else 4
        grid.add_theme_constant_override("h_separation",3)
        grid.add_theme_constant_override("v_separation",4)
        holder.add_child(grid)
    if MODE=="renzoku":
        var fixed:Dictionary=Rules.givens(level)
        for i in range(16):
            var item:Button=_cell("",21,_select.bind(i))
            item.disabled=fixed.has(i)
            grid.add_child(item)
            cells.append(item)
            if selected<0 and not fixed.has(i):selected=i
    elif MODE=="vowel":
        var vowel_index:int=0
        for ch in str(level["pattern"]):
            var item:Button=_cell("",18,Callable())
            if ch=="_":
                item.pressed.connect(_select.bind(vowel_index))
                cells.append(item)
                vowel_index+=1
            else:
                item.disabled=true
                item.text=ch if ch!=" " else " "
                _style(item,Color.TRANSPARENT,INK)
            grid.add_child(item)
        selected=0
    else:
        for r in [[9],[7,8],[4,5,6],[0,1,2,3]]:
            var row:=_row()
            row.alignment=BoxContainer.ALIGNMENT_CENTER
            holder.add_child(row)
            for pos in r:
                var item:Button=_cell("",19,_select.bind(pos))
                item.custom_minimum_size=Vector2(69,65)
                if int(pos)>=4:item.disabled=true
                row.add_child(item)
                upper_cells[int(pos)]=item
                if int(pos)<4:cells.append(item)
        selected=Rules.blank(level).find(0)
        if selected<0:selected=0
    # Navigation slides the board in; first load and restart stagger the cells in reading order.
    if direction!=0:motion.slide_swap(holder,direction)
    else:motion.stagger_in(cells)
    _refresh()

func _select(index:int)->void:
    if MODE=="pyramid" and (index>=4 or {}.has(index)):return
    if MODE=="renzoku" and Rules.givens(level).has(index):return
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

## Visual only: the state has already changed. Pop the placed cell, then sweep any
## row/column that just completed, or the whole board when it is solved.
func _animate_entry(before:Array,value:int)->void:
    if selected>=cells.size():return
    if value>0:motion.pop(cells[selected])
    var after:Array=_entries()
    var board:Dictionary=level
    if Rules.complete(board,after) and not Rules.complete(board,before):
        motion.sweep(cells,GOLD)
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
    feedback.add_theme_color_override("font_color",INK)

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
        heading.text="TODAY'S BOARD  •  %s"%str(level["name"])
    else:
        heading.text="PUZZLE %d OF %d  •  %s"%[int(state["level"])+1,Factory.COUNT,str(level["name"])]
    journey_label.text=_journey_text()
    var filled:int=0
    for value in _entries():
        if int(value)>0:filled+=1
    if MODE=="renzoku":
        var dots:Dictionary={}
        var clues:Dictionary=Rules.givens(level)
        for pair in level["dots"]:
            dots["%d-%d"%[int(pair[0]),int(pair[1])]]=true
        for i in range(16):
            var item:Button=cells[i]
            var marks:PackedStringArray=[]
            if i%4<3 and dots.has("%d-%d"%[i,i+1]):marks.append("right")
            if i<12 and dots.has("%d-%d"%[i,i+4]):marks.append("below")
            var val:int=int(_entries()[i])
            var clue:bool=clues.has(i)
            # Markers are drawn by the overlay in the gaps; the tile shows its digit.
            # A clue also says "clue" on the tile, so it differs from a player digit by more than colour.
            item.text=(str(val)+"\nclue" if clue else str(val)) if val>0 else ""
            item.accessibility_name="Row %d column %d, %s%s%s"%[
                int(i/4)+1,i%4+1,str(val) if val>0 else "empty",", clue, locked" if clue else "",", difference-one bars to "+(", ".join(marks) if not marks.is_empty() else "none")]
            item.tooltip_text=item.accessibility_name
            _style(item,SOFT if item.disabled else SURFACE,INK,i==selected)
        progress_label.text="%d/16 numbers entered"%filled
        preview.text="Selected row %d, column %d. Dots indicate difference 1."%[int(selected/4)+1,selected%4+1]
    elif MODE=="vowel":
        for i in range(cells.size()):
            var item:Button=cells[i]
            var id:int=int(state["entries"][i])
            item.text="AEIOU"[id-1] if id>0 else "_"
            item.accessibility_name="Missing vowel %d, %s"%[i+1,item.text]
            _style(item,Color("#F5E1BD"),INK,i==selected)
        progress_label.text="%d/%d vowel slots filled"%[filled,level["size"]]
        preview.text=""
    else:
        var all:Array=[]
        var known:Dictionary={}
        for i in range(10):
            var item:Button=upper_cells[i]
            var number:int=int(all[i])
            var visible:bool=true
            if i>=4:
                if i<=6:
                    visible=int(state["entries"][i-4])>0 and int(state["entries"][i-3])>0
                elif i<=8:
                    var a:int=i-7
                    visible=int(state["entries"][a])>0 and int(state["entries"][a+1])>0 and int(state["entries"][a+2])>0
                else:
                    visible=not state["entries"].has(0)
            item.text=str(known[i]) if known.has(i) else (str(number) if visible else "?")
            item.disabled=i>=4 or known.has(i)
            item.accessibility_name="Stone %d, %s%s"%[i,item.text," clue" if known.has(i) else ""]
            _style(item,SOFT if known.has(i) else WHITE,INK,i==selected)
        progress_label.text="%d/4 bottom stones filled"%filled
        preview.text="The pyramid uses adjacent sums; numbers above update as you build."
    var solved:bool=Rules.complete(level,_entries())
    var status_text:String=Rules.status(level,_entries())
    if solved:
        if solve_message!="":status_text+=" "+solve_message
        if HintLog.used(_hint_key())>0:status_text+=" "+HintLog.solved_note(_hint_key())
    feedback.text=status_text
    # Colour supports the text cue; the words alone already carry the meaning.
    var tone:Color=INK
    if solved:tone=SUCCESS
    elif feedback.text.begins_with("Check"):tone=ERROR
    feedback.add_theme_color_override("font_color",tone)
    if overlay!=null:
        overlay.queue_redraw()
        overlay.queue_redraw.call_deferred()
    chapter_label.text="" if daily_session else Chapters.line(int(state["level"])+1,Factory.COUNT)
    daily_button.text="Back to my boards" if daily_session else "Today's board"
    daily_button.accessibility_name=daily_button.text
    daily_label.text=Daily.status_text(Daily.today())
    undo_button.disabled=history.is_empty()
    hint_button.disabled=solved
    next_button.disabled=daily_session or not Progress.can_advance(state)
    prev_button.disabled=daily_session or int(state["level"])==0

## Draws one gold bar per dotted edge in the gap between its two tiles (see DESIGN.md §5).
## Satisfied bars are success green, broken ones error red; an undotted pair that is
## consecutive is also drawn as a broken bar. Open edges are gold until both are filled.
func _draw_markers()->void:
    if overlay==null or cells.size()!=16:return
    var origin:Vector2=overlay.get_global_rect().position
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
        var ra:Rect2=Rect2(cells[a].get_global_rect().position-origin,cells[a].size)
        var rb:Rect2=Rect2(cells[b].get_global_rect().position-origin,cells[b].size)
        var rect:Rect2
        if b==a+1:
            # Horizontal neighbours: a vertical bar centred in the vertical gap.
            var gap_x:float=(ra.end.x+rb.position.x)*0.5
            rect=Rect2(gap_x-BAR_THICK*0.5,ra.get_center().y-BAR_LEN*0.5,BAR_THICK,BAR_LEN)
        else:
            # Vertical neighbours: a horizontal bar centred in the horizontal gap.
            var gap_y:float=(ra.end.y+rb.position.y)*0.5
            rect=Rect2(ra.get_center().x-BAR_LEN*0.5,gap_y-BAR_THICK*0.5,BAR_LEN,BAR_THICK)
        # The shape carries the state as well as the colour: open = one solid bar, satisfied = solid
        # with a white centre dot, broken = two pieces with a gap (see DESIGN.md, section 5).
        var pieces:Array=[rect]
        if status=="bad":pieces=_broken_pieces(rect,b==a+1)
        for piece in pieces:
            var shape:=StyleBoxFlat.new()
            shape.bg_color=fill
            shape.set_corner_radius_all(4)
            shape.border_color=fill.darkened(0.45)
            shape.set_border_width_all(1)
            overlay.draw_style_box(shape,piece)
        if status=="ok":overlay.draw_circle(rect.get_center(),2.0,WHITE)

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
    var message:String=TITLE+": try puzzle %d"%(int(state["level"])+1)
    if OS.has_feature("web"):
        var base:Variant=JavaScriptBridge.eval("window.location.origin + window.location.pathname",true)
        if typeof(base)==TYPE_STRING and str(base).begins_with("http"):
            message+="\n"+str(base)+"?level="+str(int(state["level"])+1)
    DisplayServer.clipboard_set(message)
    feedback.text="Challenge text prepared (clipboard permission may vary)."
