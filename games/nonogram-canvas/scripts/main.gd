extends Control
## Independent touch-first original grid/movement research prototype.
const SafeArea = preload("res://scripts/safe_area.gd")
const Feedback = preload("res://scripts/feedback.gd")
const Factory=preload("res://scripts/level_factory.gd")
const Rules=preload("res://scripts/rules.gd")
const Progress=preload("res://scripts/progress.gd")
const Motion=preload("res://scripts/motion.gd")
const Hints = preload("res://scripts/hints.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Daily = preload("res://scripts/daily.gd")
const Milestones = preload("res://scripts/milestones.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Chapters = preload("res://scripts/chapters.gd")
const TapMode = preload("res://scripts/tap_mode.gd")
const Gallery = preload("res://scripts/gallery.gd")
const Coach = preload("res://scripts/coach.gd")
const TITLE:String="Nonogram Canvas"
const SETTINGS_PATH:String="user://settings.json"
const PAPER:Color=Color("#F7F0E1")
const SURFACE:Color=Color("#FFFBF2")
const SOFT:Color=Color("#EAE1CB")
const INK:Color=Color("#27343D")
const INK_MUTED:Color=Color("#5B6670")
const ACCENT:Color=Color("#C4452F")
const ACCENT_HOVER:Color=Color("#B23E29")
const ACCENT_PRESSED:Color=Color("#A83A27")
const WHITE:Color=Color("#FFFFFF")
const SUCCESS:Color=Color("#2F6B5A")
const ERROR:Color=Color("#A32A2A")
const FOCUS:Color=Color("#2B5F8C")
const BORDER:Color=Color("#6F7A83")
const GLOW:Color=Color("#F7C9A6")

var state:Dictionary={}
var level:Dictionary={}
var history:Array=[]
var cells:Array=[]
var grid:GridContainer
var heading:Label
var chapter_label:Label
var status_label:Label
var progress_label:Label
var next_button:Button
var prev_button:Button
var undo_button:Button
var hint_button:Button
var reduce_check:CheckButton
var motion:=Motion.new()
var badge_label:Label
var daily_button:Button
var daily_label:Label
## Today's board: the board index while it is open (-1 for the journey), its marks
## (kept for this visit only, never saved as journey progress) and the date they belong to.
var daily_index:int=-1
var daily_entries:Array=[]
var daily_date:String=""
## Celebration line for the solve on screen, e.g. "3 boards solved. You earned ...".
var milestone_line:String=""
## Clue buttons of the board on screen, one per row and one per column (the corner is not a clue).
var row_clues:Array=[]
var col_clues:Array=[]
## The square last tapped (-1 for none). Its row and column are the "current lines".
var current_cell:int=-1
## What a tap on a square does (cycle by default). Saved with the motion setting.
var tap_mode:int=TapMode.CYCLE
var tap_mode_button:Button
## My pictures: the button, and the sheet while it is open (null when closed) with the parts it updates.
var gallery_button:Button
var gallery_sheet:Control=null
var gallery_page:int=0
var gallery_solved:Dictionary={}
var gallery_grid:GridContainer=null
var gallery_chapter_label:Label=null
var gallery_count_label:Label=null
var gallery_prev:Button=null
var gallery_next:Button=null
var gallery_close:Button=null
## First-board coach: the current step, and the card above the board that shows it.
var coach_step:int=Coach.FILL
var coach_card:PanelContainer
var coach_label:Label
var coach_button:Button

func _ready()->void:
    state=Progress.load_saved()
    # A journey that already unlocked board 2 was solved before the coach existed.
    coach_step=Coach.DONE if (Coach.load_done() or int(state["unlocked"])>1) else Coach.FILL
    _build_ui()
    _apply_settings(_load_settings())
    _load_level()
    if DailyBoard.was_open(Daily.today()):
        _daily_pressed()   # the player closed the app mid-daily: come back to it
    motion.stagger_in(cells)

func _label(value:String,px:int,color:Color=INK)->Label:
    var item:=Label.new()
    item.text=value
    item.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
    item.add_theme_font_size_override("font_size",px)
    item.add_theme_color_override("font_color",color)
    return item

func _shape(bg:Color,mode:String,raised:bool,hover:Color,pressed:Color)->StyleBoxFlat:
    var shape:=StyleBoxFlat.new()
    var tone:=bg
    if mode=="hover":
        tone=hover if hover.a>0.0 else bg.lightened(0.06)
    elif mode=="pressed":
        tone=pressed if pressed.a>0.0 else bg.darkened(0.08)
    elif mode=="disabled" and raised:
        tone=PAPER
    shape.bg_color=tone
    var edge:Color=ACCENT if (bg==ACCENT and mode!="disabled") else BORDER
    shape.border_color=edge
    shape.set_border_width_all(1)
    shape.set_corner_radius_all(12)
    if raised and mode in ["normal","hover"]:
        shape.shadow_color=Color(0.0,0.0,0.0,0.14)
        shape.shadow_size=3
        shape.shadow_offset=Vector2(0.0,2.0)
    return shape

func _style(item:Button,bg:Color,ink:Color,raised:bool=false,hover:Color=Color(0,0,0,0),pressed:Color=Color(0,0,0,0))->void:
    for mode in ["normal","hover","pressed","disabled"]:
        item.add_theme_stylebox_override(mode,_shape(bg,mode,raised,hover,pressed))
    var focus:=StyleBoxFlat.new()
    focus.bg_color=Color.TRANSPARENT
    focus.border_color=FOCUS
    focus.set_border_width_all(3)
    focus.set_corner_radius_all(12)
    item.add_theme_stylebox_override("focus",focus)
    for mode in ["font_color","font_hover_color","font_pressed_color","font_disabled_color"]:
        item.add_theme_color_override(mode,ink)

func _button(title:String,cb:Callable,primary:bool=false)->Button:
    var button:=Button.new()
    button.text=title
    button.accessibility_name=tr(title)
    button.custom_minimum_size=Vector2(0,54)
    button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    button.add_theme_font_size_override("font_size",17)
    if primary:
        _style(button,ACCENT,WHITE,true,ACCENT_HOVER,ACCENT_PRESSED)
    else:
        _style(button,SOFT,INK,true)
    button.add_theme_color_override("font_disabled_color",INK_MUTED)
    button.pressed.connect(cb)
    return button

func _row()->HBoxContainer:
    var row:=HBoxContainer.new()
    row.add_theme_constant_override("separation",8)
    return row

func _build_ui()->void:
    var background:=ColorRect.new()
    background.color=PAPER
    background.mouse_filter=Control.MOUSE_FILTER_IGNORE
    add_child(background)
    background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var scroll:=ScrollContainer.new()
    add_child(scroll)
    scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    SafeArea.attach(scroll)
    (func() -> void: Feedback.attach_toggles(self)).call_deferred()
    scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
    var margin:=MarginContainer.new()
    scroll.add_child(margin)
    margin.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    for kv in [["margin_left",16],["margin_right",16],["margin_top",20],["margin_bottom",24]]:
        margin.add_theme_constant_override(kv[0],kv[1])
    var column:=VBoxContainer.new()
    margin.add_child(column)
    column.add_theme_constant_override("separation",12)
    column.add_child(_label("NONOGRAM CANVAS / PICTURE IN NUMBERS",16,INK_MUTED))
    column.add_child(_label("Let the picture appear.",28))
    column.add_child(_label("Each row and column lists consecutive runs of filled squares. Separate runs by at least one empty square. Mark every cell filled or empty.",16))
    heading=_label("",16)
    column.add_child(heading)
    chapter_label=_label("",16,INK_MUTED)
    column.add_child(chapter_label)
    badge_label=_label("",16)
    column.add_child(badge_label)
    column.add_child(_build_coach_card())
    var center:=CenterContainer.new()
    column.add_child(center)
    grid=GridContainer.new()
    grid.add_theme_constant_override("h_separation",4)
    grid.add_theme_constant_override("v_separation",4)
    center.add_child(grid)
    progress_label=_label("",16)
    column.add_child(progress_label)
    status_label=_label("",16)
    column.add_child(status_label)
    column.add_child(_label("Tap a square: filled → crossed empty → unknown. All clue lines must match.",16))
    tap_mode_button=_button(TapMode.label(tap_mode),_cycle_tap_mode)
    var mode_row:=_row()
    mode_row.add_child(tap_mode_button)
    column.add_child(mode_row)
    var actions:=_row()
    undo_button=_button("Undo",_undo)
    actions.add_child(undo_button)
    actions.add_child(_button("Restart",_restart))
    hint_button=_button("Hint",_hint)
    hint_button.accessibility_description=tr("First press shows where to look. Press again to fill in one square.")
    actions.add_child(hint_button)
    column.add_child(actions)
    var nav:=_row()
    prev_button=_button("Previous",_previous)
    next_button=_button("Next",_next,true)
    nav.add_child(prev_button)
    nav.add_child(next_button)
    column.add_child(nav)
    daily_button=_button("Today's board",_daily_pressed)
    daily_button.accessibility_description=tr("Plays the same board as everyone today. Does not change your progress.")
    column.add_child(daily_button)
    daily_label=_label("",16)
    column.add_child(daily_label)
    gallery_button=_button("My pictures",_open_gallery)
    column.add_child(gallery_button)
    column.add_child(_button("Copy challenge",_share))
    reduce_check=CheckButton.new()
    reduce_check.text="Reduce motion"
    reduce_check.accessibility_name=tr("Reduce motion")
    reduce_check.custom_minimum_size=Vector2(0,48)
    reduce_check.add_theme_font_size_override("font_size",17)
    for mode in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
        reduce_check.add_theme_color_override(mode,INK)
    reduce_check.toggled.connect(_set_reduced_motion)
    column.add_child(reduce_check)
    column.add_child(_label("No timer, no account, no ads. Your progress stays on this device.",16))

## The coach card sits above the board. It is not modal: board input is never blocked.
func _build_coach_card()->PanelContainer:
    coach_card=PanelContainer.new()
    var shape:=StyleBoxFlat.new()
    shape.bg_color=SURFACE
    shape.border_color=FOCUS
    shape.set_border_width_all(1)
    shape.border_width_left=3
    shape.set_corner_radius_all(12)
    shape.set_content_margin_all(12)
    coach_card.add_theme_stylebox_override("panel",shape)
    var row:=_row()
    coach_card.add_child(row)
    coach_label=_label(Coach.text(coach_step),16)
    coach_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    coach_label.size_flags_vertical=Control.SIZE_SHRINK_CENTER
    row.add_child(coach_label)
    coach_button=_button("Got it",_coach_dismiss)
    coach_button.size_flags_horizontal=Control.SIZE_SHRINK_END
    coach_button.custom_minimum_size=Vector2(96,48)
    row.add_child(coach_button)
    return coach_card

func _coach_dismiss()->void:
    _coach_event("dismissed")

## Advances the coach. Finishing it is saved once, so the card never returns.
func _coach_event(event:String)->void:
    var next:int=Coach.step_after(coach_step,event)
    if next==coach_step:return
    coach_step=next
    if coach_step==Coach.DONE and not Coach.save_done():
        push_warning(TITLE+" failed to save coach progress.")
    _refresh()

## The coach follows the first journey board only; Today's board and later boards never count.
func _coach_applies()->bool:
    return not _in_daily() and int(state["level"])==0

func _format_clue(values:Array)->String:
    if values.is_empty():return "0"
    var parts:PackedStringArray=[]
    for value in values:
        parts.append(str(int(value)))
    return " ".join(parts)

## Boards are at most 6x6. A 6x6 board plus its clue column is 7 squares wide:
## 7*48 + 6*4 = 360 px, inside the 382 px content width at 414 px.
func _cell_px(n:int)->int:
    if n<=5:return 55
    return 48

## Clue text is 16 px on every board size, as required for readable clues.
func _clue_font(_n:int)->int:
    return 16

func _new_clue(text_value:String,px:int,font:int)->Button:
    var button:=Button.new()
    button.text=text_value
    button.disabled=true
    button.custom_minimum_size=Vector2(px,px)
    button.add_theme_font_size_override("font_size",font)
    _style(button,SOFT,INK)
    return button

func _load_level()->void:
    level=Factory.make(_board_index())
    history.clear()
    milestone_line=""
    current_cell=-1
    for old in grid.get_children():
        grid.remove_child(old)
        old.queue_free()
    cells.clear()
    row_clues.clear()
    col_clues.clear()
    var n:int=int(level["size"])
    grid.columns=n+1
    var px:int=_cell_px(n)
    var font:int=_clue_font(n)
    grid.add_child(_new_clue("↘",px,font))
    for col in range(n):
        var col_clue:=_new_clue(_format_clue(level["cols"][col]),px,font)
        col_clues.append(col_clue)
        grid.add_child(col_clue)
    for row in range(n):
        var row_clue:=_new_clue(_format_clue(level["rows"][row]),px,font)
        row_clues.append(row_clue)
        grid.add_child(row_clue)
        for col in range(n):
            var id:int=row*n+col
            var item:=Button.new()
            item.custom_minimum_size=Vector2(px,px)
            item.add_theme_font_size_override("font_size",22)
            item.focus_mode=Control.FOCUS_ALL
            item.pressed.connect(_tap.bind(id))
            grid.add_child(item)
            cells.append(item)
    _refresh()

func _tap(index:int)->void:
    current_cell=index
    motion.press(cells[index])
    if not _set_entry(index,TapMode.next_value(tap_mode,int(_entries()[index]))):
        motion.shake(cells[index])

## Board content on screen that is not UI text (translators leave these as they are).
func localization_exempt()->Array:
    var board_name:String=str(level.get("name",""))
    return [] if board_name=="" else [board_name]

## Every change to a square goes through here, taps and hint reveals alike, so Undo covers both.
func _set_entry(index:int,next:int)->bool:
    var solved_before:bool=Rules.complete(level,_entries())
    var lines_before:Array=_line_states(_entries())
    history.append(_entries().duplicate())
    if history.size()>60:history.pop_front()
    var success:bool=_write(index,next)
    if not success:
        history.pop_back()
        return false
    motion.pop(cells[index])
    _save()
    _refresh()
    _celebrate_changes(solved_before,lines_before)
    var coach_event:String=""
    if _coach_applies():
        if next==1:coach_event="filled"
        elif next==2:coach_event="crossed"
    if not solved_before and Rules.complete(level,_entries()):
        _record_solve()
        if _coach_applies():coach_event="solved"
    if coach_event!="":_coach_event(coach_event)
    return true

## Journey boards save through Progress (which can unlock the next board). Today's board only
## checks the rules and never changes the journey, so it cannot unlock or skip anything.
func _write(index:int,value:int)->bool:
    if not _in_daily():
        return Progress.update(state,index,value)
    if index<0 or index>=daily_entries.size() or value<0 or value>Progress.MAX_VALUE:return false
    var previous:int=int(daily_entries[index])
    daily_entries[index]=value
    if not Rules.valid_entries(level,daily_entries):
        daily_entries[index]=previous
        return false
    return true

func _hint()->void:
    var key:String=_hint_key()
    var hint:Dictionary=Hints.next_hint(level,_entries(),Factory.reference_solution(_board_index()))
    var action:String=HintLog.step(key,str(_entries()),hint)
    if action=="reveal":
        var cell_index:int=int(hint["cells"][0])
        _set_entry(cell_index,int(hint["value"]))
        if not Rules.complete(level,_entries()):
            status_label.text=str(hint["reveal_text"])
            status_label.add_theme_color_override("font_color",ACCENT)
        (cells[cell_index] as Button).grab_focus()
        return
    status_label.text=str(hint["text"])
    status_label.add_theme_color_override("font_color",ACCENT)
    Feedback.play("tap",self)
    for i in hint["area"]:
        motion.pulse(cells[int(i)],0.08)
    if not hint["cells"].is_empty():
        (cells[int(hint["cells"][0])] as Button).grab_focus()

func _undo()->void:
    if history.is_empty():return
    _set_current_entries(history.pop_back())
    _save()
    _refresh()

func _restart()->void:
    history.clear()
    _set_current_entries(Rules.blank(level))
    milestone_line=""
    _save()
    _refresh()
    motion.stagger_in(cells)

func _next()->void:
    if _in_daily() or not Progress.can_advance(state):return
    if int(state["level"])==0:_coach_event("left")
    Progress.set_level(state,int(state["level"])+1)
    _save()
    _load_level()
    motion.slide_swap(grid,1)

func _previous()->void:
    if _in_daily() or int(state["level"])==0:return
    Progress.set_level(state,int(state["level"])-1)
    _save()
    _load_level()
    motion.slide_swap(grid,-1)

func _in_daily()->bool:
    return daily_index>=0

## The board on screen: today's board during a daily session, otherwise the journey level.
func _board_index()->int:
    return daily_index if _in_daily() else int(state["level"])

func _entries()->Array:
    return daily_entries if _in_daily() else state["entries"]

func _set_current_entries(entries:Array)->void:
    if _in_daily():
        daily_entries=entries
    else:
        state["entries"]=entries

## Hint and streak keys: the journey level number, or the date key for today's board.
func _hint_key()->String:
    if _in_daily():
        return Daily.level_key(Daily.today())
    return str(int(state["level"]))

## Toggles Today's board. Leaving it returns to the saved journey level, which was never changed.
func _daily_pressed()->void:
    if _in_daily():
        DailyBoard.save(Daily.today(),false,_daily_state())
        daily_index=-1
    else:
        if _coach_applies():_coach_event("left")
        var today:String=Daily.today()
        daily_index=Daily.index_for(today,Factory.COUNT)
        if daily_date!=today:
            daily_date=today
            daily_entries=_restored_entries(daily_index)
        DailyBoard.save(today,true,_daily_state())
    _load_level()
    motion.stagger_in(cells)

## Today's board in the same shape as the journey save (G7). The journey is never taken from it.
func _daily_state()->Dictionary:
    return {"version":int(state["version"]),"level":daily_index,
        "unlocked":int(state["unlocked"]),"entries":daily_entries.duplicate(true)}

## Marks saved for today's board, when they are valid for this board; otherwise a blank board.
func _restored_entries(index:int)->Array:
    var saved:Dictionary=DailyBoard.state_for(Daily.today())
    var board:Dictionary=Factory.make(index)
    if int(saved.get("level",-1))==index and Rules.valid_entries(board,saved.get("entries",null)):
        var entries:Array=[]
        for v in saved["entries"]:entries.append(int(v))
        return entries
    return Rules.blank(board)

## Called once per solve. A daily solve feeds the streak; a journey solve feeds the badges.
func _record_solve()->void:
    if _in_daily():
        Daily.record_solve(Daily.today())
    else:
        milestone_line=Milestones.record(str(int(state["level"])),Factory.COUNT)
        if Chapters.is_last_in_chapter(int(state["level"]),Factory.COUNT):
            milestone_line=(milestone_line+" "+tr("Chapter complete: %s.")%Chapters.name_of(int(state["level"]))).strip_edges()
    _refresh()

func _badge_text()->String:
    var parts:PackedStringArray=[]
    for line in [Milestones.badges_text(Factory.COUNT),Milestones.next_text(Factory.COUNT)]:
        if str(line)!="":parts.append(str(line))
    return "  •  ".join(parts)

func _refresh()->void:
    var entries:Array=_entries()
    var daily:bool=_in_daily()
    var solved:bool=Rules.complete(level,entries)
    if daily:
        heading.text=tr("TODAY'S BOARD  •  %s")%str(level["name"])
    else:
        heading.text=tr("PUZZLE %d OF %d  •  %s")%[int(state["level"])+1,Factory.COUNT,str(level["name"])]
    chapter_label.visible=not daily
    chapter_label.text="" if daily else Chapters.line(int(state["level"]),Factory.COUNT)
    badge_label.text=_badge_text()
    var filled:int=0
    for i in range(cells.size()):
        var item:Button=cells[i]
        var value:int=int(entries[i])
        var tile:String="·"
        if value==1:
            tile="■"
        elif value==2:
            # A solved picture shows only its filled squares; crossed squares go blank.
            tile="" if solved else "×"
        var background:Color=SURFACE
        var foreground:Color=INK
        if value==1:
            background=ACCENT
            foreground=WHITE
        if value>0:filled+=1
        item.text=tile
        var spoken:String=[tr("unknown"),tr("filled"),tr("crossed empty")][value]
        item.accessibility_name=tr("Row %d, column %d, %s")%[
            int(i/int(level["size"]))+1,i%int(level["size"])+1,spoken]
        _style(item,background,foreground)
    _style_clues(entries)
    progress_label.text=tr("%d/%d squares marked")%[filled,int(level["size"])*int(level["size"])]
    status_label.text=Rules.status(level,entries)
    if solved:
        status_label.text=tr("Every row and column matches. Picture revealed! You drew: %s.")%str(level["name"])
    if not solved:
        milestone_line=""
    var key:String=_hint_key()
    if solved and HintLog.used(key)>0:
        status_label.text+=" "+HintLog.solved_note(key)
    if solved and milestone_line!="":
        status_label.text+=" "+milestone_line
    status_label.add_theme_color_override("font_color",SUCCESS if solved else INK)
    undo_button.disabled=history.is_empty()
    hint_button.disabled=solved
    daily_button.text="Back to my boards" if daily else "Today's board"
    daily_button.accessibility_name=daily_button.text
    daily_label.text=Daily.status_text(Daily.today())
    prev_button.disabled=daily or int(state["level"])==0
    next_button.disabled=daily or not Progress.can_advance(state)
    if coach_card!=null:
        coach_card.visible=coach_step!=Coach.DONE and _coach_applies()
        coach_label.text=Coach.text(coach_step)

func _line_done(entries:Array,index:int,vertical:bool)->bool:
    var n:int=int(level["size"])
    var seq:Array=[]
    for j in range(n):
        seq.append(int(entries[j*n+index]) if vertical else int(entries[index*n+j]))
    if seq.has(0):return false
    var clue:Array=level["cols"][index] if vertical else level["rows"][index]
    return Rules.runs(seq)==clue

## Clue cells confirm themselves. A matched line gets a success edge on the side facing the board
## and muted ink. The row and column of the current square get a focus ring. Clue cells are
## disabled, so one box is set on every mode.
func _style_clues(entries:Array)->void:
    var n:int=int(level["size"])
    for i in range(n):
        var row_current:bool=current_cell>=0 and current_cell/n==i
        var col_current:bool=current_cell>=0 and current_cell%n==i
        _style_clue(row_clues[i],i,false,_line_done(entries,i,false),row_current)
        _style_clue(col_clues[i],i,true,_line_done(entries,i,true),col_current)

func _style_clue(button:Button,index:int,vertical:bool,done:bool,current:bool)->void:
    button.accessibility_name=_clue_name(index,vertical,done)
    if not done and not current:
        _style(button,SOFT,INK)
        return
    var color:Color=FOCUS if current else SUCCESS
    var base:int=2 if current else 1
    var edge_width:int=3 if done else base
    var edge_side:int=SIDE_BOTTOM if vertical else SIDE_RIGHT
    var shape:=_clue_shape(PAPER if done else SOFT,color,base,edge_side,edge_width)
    for mode in ["normal","hover","pressed","disabled"]:
        button.add_theme_stylebox_override(mode,shape)
    for mode in ["font_color","font_hover_color","font_pressed_color","font_disabled_color"]:
        button.add_theme_color_override(mode,INK_MUTED if done else INK)

## One stylebox for a clue: every side at base width, and the board-facing side at edge_width.
## StyleBoxFlat has a single border colour, so the edge is drawn in the same colour as the rest.
func _clue_shape(bg:Color,color:Color,base:int,edge_side:int,edge_width:int)->StyleBoxFlat:
    var shape:=StyleBoxFlat.new()
    shape.bg_color=bg
    shape.border_color=color
    shape.set_border_width_all(base)
    shape.set_border_width(edge_side,edge_width)
    shape.set_corner_radius_all(10)
    return shape

func _clue_name(index:int,vertical:bool,done:bool)->String:
    var clue:String=_format_clue(level["cols"][index] if vertical else level["rows"][index])
    var label:String=(tr("Column %d clue %s") if vertical else tr("Row %d clue %s"))%[index+1,clue]
    return tr("%s, done")%label if done else label

## 2n booleans: rows 0..n-1, then columns 0..n-1. True when that line matches its clue.
func _line_states(entries:Array)->Array:
    var n:int=int(level["size"])
    var out:Array=[]
    for i in range(n):out.append(_line_done(entries,i,false))
    for i in range(n):out.append(_line_done(entries,i,true))
    return out

## Line lock: a row or column that newly matches its clue sweeps its own squares.
## Solving sweeps the whole board and bursts once.
func _celebrate_changes(solved_before:bool,before:Array)->void:
    if Rules.complete(level,_entries()):
        if not solved_before:
            motion.celebrate(self,grid.get_global_rect().get_center(),[ACCENT,SUCCESS,SURFACE])
            motion.sweep(cells,GLOW)
        return
    var after:Array=_line_states(_entries())
    var n:int=int(level["size"])
    for k in range(2*n):
        if bool(after[k]) and not bool(before[k]):
            var line_cells:Array=[]
            for j in range(n):
                line_cells.append(cells[k*n+j] if k<n else cells[j*n+(k-n)])
            motion.sweep(line_cells,GLOW)

## Settings keys: "reduced_motion" (bool) and "tap_mode" (0..2). Old files without tap_mode load as Cycle.
func _load_settings()->Dictionary:
    var settings:={"reduced_motion":false,"tap_mode":TapMode.CYCLE}
    if not FileAccess.file_exists(SETTINGS_PATH):return settings
    var file:=FileAccess.open(SETTINGS_PATH,FileAccess.READ)
    if file==null:return settings
    var parser:=JSON.new()
    if parser.parse(file.get_as_text())!=OK:return settings
    if typeof(parser.data)!=TYPE_DICTIONARY:return settings
    var data:Dictionary=parser.data
    settings["reduced_motion"]=bool(data.get("reduced_motion",false))
    settings["tap_mode"]=TapMode.valid(data.get("tap_mode",TapMode.CYCLE))
    return settings

func _save_settings()->bool:
    var file:=FileAccess.open(SETTINGS_PATH,FileAccess.WRITE)
    if file==null:return false
    file.store_string(JSON.stringify({"reduced_motion":motion.reduced_motion,"tap_mode":tap_mode}))
    file.close()
    return true

func _apply_settings(settings:Dictionary)->void:
    _apply_reduced_motion(bool(settings["reduced_motion"]))
    tap_mode=int(settings["tap_mode"])
    _update_tap_mode_text()

func _apply_reduced_motion(on:bool)->void:
    motion.reduced_motion=on
    reduce_check.set_pressed_no_signal(on)

func _set_reduced_motion(on:bool)->void:
    _apply_reduced_motion(on)
    if not _save_settings():push_warning(TITLE+" failed to save motion setting.")

func _cycle_tap_mode()->void:
    tap_mode=TapMode.next_mode(tap_mode)
    _update_tap_mode_text()
    if not _save_settings():push_warning(TITLE+" failed to save tap mode.")

func _update_tap_mode_text()->void:
    tap_mode_button.text=TapMode.label(tap_mode)
    tap_mode_button.accessibility_name=tap_mode_button.text

func _save()->void:
    if _in_daily():DailyBoard.save(Daily.today(),true,_daily_state())
    if not Progress.save(state):push_warning(TITLE+" failed to save local progress.")

## My pictures: a read-only sheet of solved journey boards. It opens on the page of the current
## board and never saves, changes the journey or touches Today's board.
func _open_gallery()->void:
    if gallery_sheet!=null:return
    gallery_solved=Gallery.solved_set(int(state["unlocked"]),Gallery.milestone_keys(),Factory.COUNT)
    _build_gallery()
    _gallery_page(Chapters.index_of(int(state["level"])))
    gallery_close.grab_focus()

func _build_gallery()->void:
    var sheet:=ColorRect.new()
    sheet.color=PAPER
    sheet.mouse_filter=Control.MOUSE_FILTER_STOP
    add_child(sheet)
    sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    gallery_sheet=sheet
    var scroll:=ScrollContainer.new()
    sheet.add_child(scroll)
    scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    SafeArea.attach(scroll)
    scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
    var margin:=MarginContainer.new()
    scroll.add_child(margin)
    margin.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    for kv in [["margin_left",16],["margin_right",16],["margin_top",20],["margin_bottom",24]]:
        margin.add_theme_constant_override(kv[0],kv[1])
    var column:=VBoxContainer.new()
    margin.add_child(column)
    column.add_theme_constant_override("separation",12)
    column.add_child(_label("My pictures",28))
    gallery_count_label=_label("",16)
    column.add_child(gallery_count_label)
    gallery_chapter_label=_label("",16,INK_MUTED)
    column.add_child(gallery_chapter_label)
    gallery_grid=GridContainer.new()
    gallery_grid.columns=3
    gallery_grid.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
    gallery_grid.add_theme_constant_override("h_separation",8)
    gallery_grid.add_theme_constant_override("v_separation",12)
    column.add_child(gallery_grid)
    var nav:=_row()
    gallery_prev=_button("‹ Previous chapter",_gallery_step.bind(-1))
    gallery_next=_button("Next chapter ›",_gallery_step.bind(1))
    nav.add_child(gallery_prev)
    nav.add_child(gallery_next)
    column.add_child(nav)
    gallery_close=_button("Close",_close_gallery,true)
    column.add_child(gallery_close)

func _gallery_step(delta:int)->void:
    _gallery_page(gallery_page+delta)

## Shows one chapter page (10 boards) of the sheet. Page 0 holds boards 1-10.
func _gallery_page(page:int)->void:
    if gallery_sheet==null:return
    var pages:int=Gallery.page_count(Factory.COUNT)
    gallery_page=clampi(page,0,pages-1)
    for old in gallery_grid.get_children():
        gallery_grid.remove_child(old)
        old.queue_free()
    var first:int=gallery_page*Chapters.SIZE
    for i in range(first,mini(first+Chapters.SIZE,Factory.COUNT)):
        gallery_grid.add_child(Gallery.build_thumb(i,gallery_solved.has(i)))
    gallery_chapter_label.text=Chapters.line(first,Factory.COUNT)
    gallery_count_label.text=tr("%d of %d pictures")%[gallery_solved.size(),Factory.COUNT]
    gallery_prev.disabled=gallery_page==0
    gallery_next.disabled=gallery_page>=pages-1

func _close_gallery()->void:
    if gallery_sheet==null:return
    remove_child(gallery_sheet)
    gallery_sheet.queue_free()
    gallery_sheet=null
    gallery_grid=null
    gallery_chapter_label=null
    gallery_count_label=null
    gallery_prev=null
    gallery_next=null
    gallery_close=null
    gallery_button.grab_focus()

func _share()->void:
    var challenge:String=tr("%s: play puzzle %d")%[TITLE,int(state["level"])+1]
    if OS.has_feature("web"):
        var base:Variant=JavaScriptBridge.eval("window.location.origin + window.location.pathname",true)
        if typeof(base)==TYPE_STRING and str(base).begins_with("http"):
            challenge+="\n"+str(base)+"?level="+str(int(state["level"])+1)
    DisplayServer.clipboard_set(challenge)
    status_label.text="Challenge text prepared where clipboard access allows."
