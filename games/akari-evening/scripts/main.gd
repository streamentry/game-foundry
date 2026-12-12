extends Control
## Akari Evening: an original, touch-first Light Up puzzle. Pure rules live in rules.gd.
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
## Design board width (414-pt phones). Narrower viewports shrink the cells via _cell_side.
const BOARD_WIDTH:float=343.0
## Board cells fit the viewport: 16 px page gutter each side plus 10 px well padding each side.
const PAGE_AND_WELL_INSET:float=52.0
const CELL_MIN:int=44
const CELL_MAX:int=76
const CELL_GAP:int=4
const CELL_GAP_TIGHT:int=2
const TITLE:String="Akari Evening"
const SETTINGS_PATH:String="user://settings.json"
## Palette drawn from the app icon: night navy, amber tiles, lamp gold. See DESIGN.md section 2.
const BG:Color=Color("#1C1A2B")
const WELL:Color=Color("#15132A")
const SURFACE:Color=Color("#2F3347")
const LIT:Color=Color("#696763")
const LAMP:Color=Color("#F1DFA6")
const WALL:Color=Color("#F6F1E3")
const INK:Color=Color("#1C1A2B")
const PAPER:Color=Color("#F6F1E3")
const INK_MUTED:Color=Color("#C9C2D9")
const ACCENT:Color=Color("#AD7B3C")
const ACCENT_INK:Color=Color("#1C1A2B")
const SUCCESS:Color=Color("#9BE3B9")
const ERROR:Color=Color("#F5A8A2")
const FOCUS:Color=Color("#F6F1E3")
const DISABLED_BG:Color=Color("#3A3E52")
const TONAL:Color=Color("#D8CDB4")
const HISTORY_LIMIT:int=60

var state:Dictionary={}
## The saved journey while a daily board is open (empty otherwise). The journey is
## never written while a daily board is open, so the daily board cannot move it.
var journey_state:Dictionary={}
var daily_index:int=-1
## Milestone line for the latest journey solve, shown with the solve message.
var solve_note:String=""
var level:Dictionary={}
var history:Array=[]
var cells:Array=[]
var grid:GridContainer
var heading:Label
var chapter_label:Label
var badge_label:Label
var help_label:Label
var daily_button:Button
var daily_label:Label
var status_label:Label
var progress_label:Label
var next_button:Button
var prev_button:Button
var undo_button:Button
var hint_button:Button
var reduce_check:CheckButton
## Hint state is display-only: it highlights one square and is cleared by any move.
var hint_cell:int=-1
var hint_text:String=""
var motion:=Motion.new()
var solution:Array=[]

func _ready()->void:
    motion.watch_buttons(self)
    state=Progress.load_saved()
    motion.reduced_motion=_load_reduced_motion()
    _build_ui()
    _load_level()
    get_viewport().size_changed.connect(_fit_board)
    if DailyBoard.was_open(Daily.today()):_toggle_daily()

## Gap between cells: the normal gap, or the tight gap when the normal one would push cells under 44 px.
func _board_gap(n:int)->int:
    return CELL_GAP if _fit_px(n,CELL_GAP)>=CELL_MIN else CELL_GAP_TIGHT

## Unclamped cell size that fills the viewport width for n columns at this gap.
func _fit_px(n:int,gap:int)->int:
    var width:float=get_viewport().get_visible_rect().size.x if is_inside_tree() else BOARD_WIDTH+PAGE_AND_WELL_INSET
    return int(floor((width-PAGE_AND_WELL_INSET-gap*(n-1))/float(n)))

## Cell size for n columns: fits the viewport, never below 44 px, never above the design size (414+ px phones unchanged).
func _cell_side(n:int,gap:int)->int:
    var design:int=mini(CELL_MAX,floori((BOARD_WIDTH-4.0*(n-1))/n))
    return clampi(_fit_px(n,gap),CELL_MIN,design)

## Re-applies the gap and cell sizes for the current board (on load and on viewport resize).
func _fit_board()->void:
    if grid==null:return
    var n:int=grid.columns
    var gap:int=_board_gap(n)
    grid.add_theme_constant_override("h_separation",gap)
    grid.add_theme_constant_override("v_separation",gap)
    var side:int=_cell_side(n,gap)
    for item in cells:(item as Button).custom_minimum_size=Vector2(side,side)

func _load_reduced_motion()->bool:
    if not FileAccess.file_exists(SETTINGS_PATH):return false
    var file:=FileAccess.open(SETTINGS_PATH,FileAccess.READ)
    if file==null:return false
    var parser:=JSON.new()
    if parser.parse(file.get_as_text())!=OK:return false
    if typeof(parser.data)!=TYPE_DICTIONARY:return false
    var data:Dictionary=parser.data
    var value:Variant=data.get("reduced_motion",false)
    return typeof(value)==TYPE_BOOL and bool(value)

func _save_reduced_motion(on:bool)->void:
    var file:=FileAccess.open(SETTINGS_PATH,FileAccess.WRITE)
    if file==null:
        push_warning(TITLE+" could not save the reduce-motion setting.")
        return
    file.store_string(JSON.stringify({"reduced_motion":on}))
    file.close()

func _on_reduce_toggled(on:bool)->void:
    motion.reduced_motion=on
    _save_reduced_motion(on)

func _label(value:String,px:int,color:Color=PAPER)->Label:
    var item:=Label.new()
    item.text=value
    item.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
    item.add_theme_font_size_override("font_size",px)
    item.add_theme_color_override("font_color",color)
    item.add_theme_color_override("font_focus_color", color)
    item.add_theme_color_override("font_hover_pressed_color", color)
    return item

## glow: a candle halo drawn as the box shadow (lamps and lit squares only).
func _shape(fill:Color,edge:Color,width:int,shadow:int,glow:Color=Color(0,0,0,0))->StyleBoxFlat:
    var box:=StyleBoxFlat.new()
    box.bg_color=fill
    box.border_color=edge
    box.set_border_width_all(width)
    box.set_corner_radius_all(11)
    if glow.a>0.0:
        box.shadow_size=12 if glow.a>0.5 else 8
        box.shadow_color=glow
    elif shadow>0:
        box.shadow_size=shadow
        box.shadow_color=Color(INK,0.18)
    return box

## ring: a thick ink ring on a lamp that shines on another lamp (a shape, not only a colour).
func _style(item:Button,bg:Color,ink:Color,active:bool=false,raised:bool=false,disabled_fill:Color=DISABLED_BG,glow:Color=Color(0,0,0,0),ring:bool=false)->void:
    var edge:Color=ACCENT if active else (INK if ring else Color(PAPER,0.25))
    var width:int=3 if (active or ring) else 1
    var shadow:int=3 if raised else 0
    item.add_theme_stylebox_override("normal",_shape(bg,edge,width,shadow,glow))
    item.add_theme_stylebox_override("hover",_shape(bg.lerp(WALL,0.08),edge,width,shadow,glow))
    item.add_theme_stylebox_override("pressed",_shape(bg.lerp(INK,0.08),edge,width,0,glow))
    item.add_theme_stylebox_override("disabled",_shape(disabled_fill,edge,width,0,glow))
    var focus:=StyleBoxFlat.new()
    focus.bg_color=Color.TRANSPARENT
    focus.border_color=FOCUS
    focus.set_border_width_all(3)
    focus.set_corner_radius_all(11)
    item.add_theme_stylebox_override("focus",focus)
    for mode in ["font_color","font_hover_color","font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
        item.add_theme_color_override(mode,ink)
    item.add_theme_color_override("font_disabled_color",INK_MUTED)

## Three button roles (DESIGN.md section 5). primary: the one filled action. Default: outline
## (secondary). quiet: text only, for navigation. Every role keeps the same node and callback.
func _button(title:String,cb:Callable,primary:bool=false,quiet:bool=false)->Button:
    var button:=Button.new()
    button.text=title
    button.accessibility_name=title
    button.custom_minimum_size=Vector2(0,54)
    button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    button.add_theme_font_size_override("font_size",17)
    if quiet:
        _style_quiet(button)
    elif primary:
        _style(button,ACCENT,ACCENT_INK,false,true)
    else:
        _style_outline(button)
    button.pressed.connect(cb)
    return button

func _box(fill:Color,edge:Color,width:int)->StyleBoxFlat:
    var box:=StyleBoxFlat.new()
    box.bg_color=fill
    box.border_color=edge
    box.set_border_width_all(width)
    box.set_corner_radius_all(11)
    return box

func _focus_ring(item:Button)->void:
    var focus:=_box(Color.TRANSPARENT,FOCUS,3)
    item.add_theme_stylebox_override("focus",focus)

func _ink(item:Button,ink:Color)->void:
    for mode in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color"]:
        item.add_theme_color_override(mode,ink)
    item.add_theme_color_override("font_disabled_color",INK_MUTED)

## Secondary: transparent, 2 px paper outline, paper text.
func _style_outline(item:Button)->void:
    item.add_theme_stylebox_override("normal",_box(Color(0,0,0,0),PAPER,2))
    item.add_theme_stylebox_override("hover",_box(Color(PAPER,0.08),PAPER,2))
    item.add_theme_stylebox_override("pressed",_box(Color(PAPER,0.16),PAPER,2))
    item.add_theme_stylebox_override("disabled",_box(Color(0,0,0,0),INK_MUTED,2))
    _focus_ring(item)
    _ink(item,PAPER)

## Tonal (Undo only, DESIGN.md section 5): soft warm fill, ink text, 1 px paper edge.
func _style_tonal(item:Button)->void:
    item.add_theme_stylebox_override("normal",_box(TONAL,PAPER,1))
    item.add_theme_stylebox_override("hover",_box(TONAL.lerp(WALL,0.12),PAPER,1))
    item.add_theme_stylebox_override("pressed",_box(TONAL.lerp(INK,0.1),PAPER,1))
    item.add_theme_stylebox_override("disabled",_box(DISABLED_BG,PAPER,1))
    _focus_ring(item)
    _ink(item,INK)
    item.add_theme_color_override("font_disabled_color",INK_MUTED)

## Navigation: no fill, no border, muted text; the hit area stays 54 px tall.
func _style_quiet(item:Button)->void:
    item.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
    item.add_theme_stylebox_override("hover",_box(Color(PAPER,0.08),Color(0,0,0,0),0))
    item.add_theme_stylebox_override("pressed",_box(Color(PAPER,0.16),Color(0,0,0,0),0))
    item.add_theme_stylebox_override("disabled",StyleBoxEmpty.new())
    _focus_ring(item)
    _ink(item,INK_MUTED)

func _row()->HBoxContainer:
    var row:=HBoxContainer.new()
    row.add_theme_constant_override("separation",8)
    return row

func _build_ui()->void:
    var background:=ColorRect.new()
    background.color=BG
    background.mouse_filter=Control.MOUSE_FILTER_IGNORE
    add_child(background)
    background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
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
    for kv in [["margin_left",16],["margin_right",16],["margin_top",20],["margin_bottom",24]]:
        margin.add_theme_constant_override(kv[0],kv[1])
    var column:=VBoxContainer.new()
    margin.add_child(column)
    column.add_theme_constant_override("separation",12)
    column.add_child(_label("AKARI EVENING / LAMPS IN THE DARK",16,INK_MUTED))
    column.add_child(_label("Light every open square.",28))
    column.add_child(_label("Place lamps to light every open square. Light shines across and down until a wall stops it. No two lamps may shine on each other. A numbered wall needs exactly that many lamps next to it.",16))
    heading=_label("",16)
    column.add_child(heading)
    chapter_label=_label("",16,INK_MUTED)
    column.add_child(chapter_label)
    # The chapter and badge lines share one muted meta line (chapter_label). badge_label keeps the
    # badge text and stays hidden.
    badge_label=_label("",16,INK_MUTED)
    badge_label.visible=false
    column.add_child(badge_label)
    var well:=PanelContainer.new()
    var well_box:=StyleBoxFlat.new()
    well_box.bg_color=WELL
    well_box.set_corner_radius_all(14)
    well_box.set_content_margin_all(10)
    well.add_theme_stylebox_override("panel",well_box)
    well.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
    column.add_child(well)
    grid=GridContainer.new()
    grid.add_theme_constant_override("h_separation",4)
    grid.add_theme_constant_override("v_separation",4)
    well.add_child(grid)
    progress_label=_label("",16)
    column.add_child(progress_label)
    status_label=_label("",16)
    column.add_child(status_label)
    # Shown on journey board 1 only (see _refresh).
    help_label=_label("Tap an open square: lamp → cross note → blank.",16)
    column.add_child(help_label)
    var actions:=_row()
    undo_button=_button("Undo",_undo)
    _style_tonal(undo_button)
    actions.add_child(undo_button)
    hint_button=_button("Hint",_hint)
    hint_button.accessibility_description="First press shows where to look. Press again to make that one step."
    actions.add_child(hint_button)
    actions.add_child(_button("Restart",_restart))
    column.add_child(actions)
    # A flow row: one line at normal text, wrapping (never clipping) at larger text.
    var nav:=HFlowContainer.new()
    nav.add_theme_constant_override("h_separation",16)
    nav.add_theme_constant_override("v_separation",0)
    prev_button=_button("Previous",_previous,false,true)
    next_button=_button("Next",_next,false,true)
    daily_button=_button("Today's board",_toggle_daily,false,true)
    daily_button.accessibility_description="Plays the same board as everyone today. Does not change your progress."
    nav.add_child(prev_button)
    nav.add_child(next_button)
    nav.add_child(daily_button)
    column.add_child(nav)
    column.add_child(_button("Copy challenge",_share,false,true))
    daily_label=_label("",16,INK_MUTED)
    column.add_child(daily_label)
    reduce_check=CheckButton.new()
    reduce_check.text="Reduce motion"
    reduce_check.accessibility_name="Reduce motion"
    reduce_check.custom_minimum_size=Vector2(0,48)
    reduce_check.add_theme_font_size_override("font_size",17)
    reduce_check.add_theme_color_override("font_color",PAPER)
    reduce_check.add_theme_color_override("font_focus_color", PAPER)
    reduce_check.add_theme_color_override("font_hover_pressed_color", PAPER)
    reduce_check.set_pressed_no_signal(motion.reduced_motion)
    reduce_check.toggled.connect(_on_reduce_toggled)
    column.add_child(reduce_check)
    column.add_child(_label("No timer, no account, no ads. Your progress stays on this device.",16))

func _load_level()->void:
    level=Factory.make(int(state["level"]))
    solution=Rules.lamps(Factory.reference_solution(int(state["level"])))
    solve_note=""
    HintLog.reset_pending()
    history.clear()
    _clear_hint()
    for old in grid.get_children():
        grid.remove_child(old)
        old.queue_free()
    cells.clear()
    var n:int=int(level["size"])
    grid.columns=n
    for id in range(n*n):
        var item:=Button.new()
        item.add_theme_font_size_override("font_size",19)
        item.focus_mode=Control.FOCUS_ALL
        item.pressed.connect(_tap.bind(id))
        grid.add_child(item)
        cells.append(item)
    _fit_board()
    _refresh()
    motion.stagger_in(cells)

func _lit_cells()->Array:
    var out:Array=[]
    for p in range(cells.size()):
        if Rules.illuminated(level,state["entries"],p):out.append(p)
    return out

func _newly_lit(before:Array)->Array:
    var out:Array=[]
    for p in _lit_cells():
        if not before.has(p):out.append(cells[p])
    return out

func _push_history(snapshot:Array)->void:
    history.append(snapshot)
    if history.size()>HISTORY_LIMIT:history.pop_front()

func _tap(index:int)->void:
    if Rules.wall_map(level).has(index):return
    var cell:Button=cells[index]
    motion.press(cell)
    if not _set_entry(index,(int(state["entries"][index])+1)%3):
        motion.shake(cell)

## One undoable board change, shared by taps and hints. Returns false if refused.
func _set_entry(index:int,next:int)->bool:
    _clear_hint()
    var cell:Button=cells[index]
    _push_history(state["entries"].duplicate())
    var was_complete:bool=Rules.complete(level,state["entries"])
    var lit_before:Array=_lit_cells()
    var success:bool=Progress.update(state,index,next)
    if not success:
        history.pop_back()
        return false
    if _in_daily():
        state["unlocked"]=journey_state["unlocked"]   # a daily board never unlocks journey boards
    if not was_complete and Rules.complete(level,state["entries"]):
        _on_solved()
    _save()
    _refresh()
    motion.pop(cell)
    if int(state["entries"][index])==1:
        motion.sweep(_newly_lit(lit_before),LAMP)
    if not was_complete and Rules.complete(level,state["entries"]):
        motion.sweep(cells,LAMP)
        motion.celebrate(self,grid.get_global_rect().get_center(),[ACCENT,LAMP,BG])
    return true

## Records a solve once: a daily board counts toward the streak, a journey board
## toward the badges. Neither changes the other or the journey's unlocked boards.
func _on_solved()->void:
    solve_note=""
    if _in_daily():
        Daily.record_solve(Daily.today())
    else:
        solve_note=Milestones.record(str(int(state["level"])),Factory.COUNT)
        var board:int=int(state["level"])+1
        if Chapters.is_last_in_chapter(board,Factory.COUNT):
            solve_note=_joined(solve_note,TranslationServer.translate("Chapter complete: %s.")%Chapters.name_of(board))

## Joins two short sentences with one space, skipping an empty first one.
func _joined(first:String,second:String)->String:
    return second if first=="" else first+" "+second

## The Hint button: nudge first (the square to look at, nothing changes), reveal on a
## second press of the same board. A mistake comes first; then the calm forced step.
func _hint()->void:
    if Rules.complete(level,state["entries"]):return
    var hint:Dictionary=_next_step()
    var action:=HintLog.step(_level_key(),str(state["entries"]),hint)
    if action=="reveal":
        var cell_index:=int(hint["cells"][0])
        _set_entry(cell_index,int(hint["value"]))
        if not Rules.complete(level,state["entries"]):
            status_label.text=str(hint["reveal_text"])
            status_label.add_theme_color_override("font_color",ACCENT)
            status_label.add_theme_color_override("font_focus_color", ACCENT)
            status_label.add_theme_color_override("font_hover_pressed_color", ACCENT)
        cells[cell_index].grab_focus()
        return
    _show_nudge(hint)

## The step the Hint button works from: a mistake from Hints, else a forced deduction
## from Rules.hint (a lamp or a cross note), else Hints' own next step.
func _next_step()->Dictionary:
    var hint:Dictionary=Hints.next_hint(level,state["entries"],solution)
    if hint["kind"]=="mistake":return hint
    var calm:Dictionary=Rules.hint(level,state["entries"])
    if calm.is_empty():return hint
    var n:int=int(level["size"])
    var cell:int=int(calm["cell"])
    var lamp:bool=str(calm["kind"])=="lamp"
    var template:String=TranslationServer.translate("A lamp belongs in row %d, column %d.") if lamp else TranslationServer.translate("A cross note marks row %d, column %d as dark.")
    return {"kind":"reveal","cells":[cell],"value":Hints.LAMP if lamp else Hints.CROSS,
        "area":[int(calm["wall"]),cell],"text":str(calm["text"]),
        "reveal_text":template%[int(cell/n)+1,cell%n+1]}

## Shows a nudge: the square to look at and the words for it. The board does not change.
func _show_nudge(hint:Dictionary)->void:
    hint_cell=int(hint["cells"][0]) if not hint["cells"].is_empty() else -1
    hint_text=str(hint["text"])
    _refresh()
    Feedback.play("tap",self)
    for i in hint["area"]:motion.pulse(cells[int(i)],0.08)
    if hint_cell>=0:cells[hint_cell].grab_focus()

func _undo()->void:
    if history.is_empty():return
    _clear_hint()
    state["entries"]=history.pop_back()
    _save()
    _refresh()

## Restart is itself undoable: the board before the restart goes on the history stack.
func _restart()->void:
    HintLog.reset_pending()
    _clear_hint()
    var blank:Array=Rules.blank(level)
    if state["entries"]!=blank:
        _push_history(state["entries"].duplicate())
        state["entries"]=blank
        _save()
    _refresh()
    motion.stagger_in(cells)

func _clear_hint()->void:
    hint_cell=-1
    hint_text=""

func _next()->void:
    if _in_daily() or not Progress.can_advance(state):return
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
    return not journey_state.is_empty()

## Key for hint bookkeeping: the journey board number, or today's daily key.
func _level_key()->String:
    if _in_daily():return Daily.level_key(Daily.today())
    return str(int(state["level"]))

## Today's board: remember the journey, then play the shared daily board in a copy
## of the state. Pressing the same button again returns to the journey board.
func _toggle_daily()->void:
    if _in_daily():_leave_daily()
    else:_enter_daily()

func _enter_daily()->void:
    journey_state=state.duplicate(true)
    daily_index=Daily.index_for(Daily.today(),Factory.COUNT)
    state=state.duplicate(true)
    Progress.set_level(state,daily_index)
    _resume_daily()
    _load_level()
    DailyBoard.save(Daily.today(),true,state)

## Restores today's board from its own save when that save passes the game's validation
## and is for today's index. The journey's unlocked count is not checked here: validated()
## is given the full count, and a rejected save comes back as fresh() with unlocked 1.
func _resume_daily()->void:
    var saved:Dictionary=DailyBoard.state_for(Daily.today())
    if saved.is_empty():return
    var checked:Dictionary=Progress.validated(saved.merged({"unlocked":Factory.COUNT},true))
    if int(checked["unlocked"])!=Factory.COUNT or int(checked["level"])!=daily_index:return
    state["entries"]=checked["entries"]

func _leave_daily()->void:
    DailyBoard.save(Daily.today(),false,state)
    state=journey_state
    journey_state={}
    daily_index=-1
    _load_level()

## Badges earned and the next goal, joined on one line under the heading.
func _refresh_badges()->void:
    var parts:PackedStringArray=[]
    for line in [Milestones.badges_text(Factory.COUNT),Milestones.next_text(Factory.COUNT)]:
        if line!="":parts.append(line)
    badge_label.text="  •  ".join(parts)

## One muted meta line under the heading: the chapter (journey only) and the badge goal.
func _refresh_meta(on_journey:bool)->void:
    var parts:PackedStringArray=[]
    if on_journey:parts.append(Chapters.line(int(state["level"])+1,Factory.COUNT))
    if badge_label.text!="":parts.append(badge_label.text)
    chapter_label.text="  •  ".join(parts)
    chapter_label.visible=not parts.is_empty()

## Lamps that shine on another lamp. They get the ring so the warning is not colour alone.
func _clashing_lamps()->Array:
    var n:int=int(level["size"])
    var walls:Dictionary=Rules.wall_map(level)
    var placed:Array=Rules.lamps(state["entries"])
    var clashing:Array=[]
    for lamp in placed:
        for other in placed:
            if int(other)!=int(lamp) and Rules.visible(int(lamp),int(other),walls,n):
                clashing.append(int(lamp))
                break
    return clashing

func _refresh_daily()->void:
    var caption:="Back to my boards" if _in_daily() else "Today's board"
    daily_button.text=caption
    daily_button.accessibility_name=caption
    daily_label.text=Daily.status_text(Daily.today())

func _refresh()->void:
    if _in_daily():
        heading.text=TranslationServer.translate("TODAY'S BOARD  •  %s")%str(level["name"])
    else:
        heading.text=TranslationServer.translate("PUZZLE %d OF %d  •  %s")%[int(state["level"])+1,Factory.COUNT,str(level["name"])]
    var on_journey:bool=not _in_daily()
    _refresh_badges()
    _refresh_meta(on_journey)
    _refresh_daily()
    help_label.visible=on_journey and int(state["level"])==0
    var clashing:Array=_clashing_lamps()
    for i in range(cells.size()):
        var item:Button=cells[i]
        var value:int=int(state["entries"][i])
        var tile:String=""
        var spoken:String=""
        var background:Color=SURFACE
        var foreground:Color=PAPER
        var glow:Color=Color(0,0,0,0)
        var ring:bool=value==1 and clashing.has(i)
        var fixed:bool=value==3
        if fixed:
            for pair in level["walls"]:
                if int(pair[0])==i:
                    tile=str(pair[1])
                    spoken=TranslationServer.translate("wall with number %d")%int(pair[1])
            background=WALL
            foreground=INK
        else:
            # Each state has its own glyph and shape as well as its fill (DESIGN.md section 2, X1):
            # lamp = sun on a glowing square, cross note = ×, lit with no lamp = dot on a warm
            # square with a faint halo, dark = no mark on the slate.
            var lit:bool=Rules.illuminated(level,state["entries"],i)
            tile="☀" if value==1 else ("×" if value==2 else ("•" if lit else ""))
            spoken=TranslationServer.translate("lamp in conflict") if ring else (TranslationServer.translate("lamp") if value==1 else (TranslationServer.translate("cross note") if value==2 else (TranslationServer.translate("lit, no lamp") if lit else TranslationServer.translate("open, not lit"))))
            if value==1:
                background=LAMP
                foreground=INK
                glow=Color(LAMP,0.7)
            elif value==2:
                foreground=INK_MUTED
            elif lit:
                background=LIT
                glow=Color(LAMP,0.35)
        if i==hint_cell:spoken+=", "+TranslationServer.translate("hint")
        item.text=tile
        item.disabled=fixed
        item.accessibility_name=TranslationServer.translate("Row %d, column %d, %s")%[
            int(i/int(level["size"]))+1,i%int(level["size"])+1,spoken if spoken!="" else tile.replace("\n"," ")]
        _style(item,background,foreground,i==hint_cell,false,background,glow,ring)
        if fixed:
            # Walls are disabled so they cannot be tapped; their number still needs dark ink on the light block.
            item.add_theme_color_override("font_disabled_color",INK)
    progress_label.text=TranslationServer.translate("%d lamps placed  •  %d of %d open squares lit")%[
        Rules.lamps(state["entries"]).size(),_lit_cells().size(),cells.size()-level["walls"].size()]
    var status:String=Rules.status(level,state["entries"])
    var done:bool=Rules.complete(level,state["entries"])
    var broken:bool=not Rules.no_collision(level,state["entries"]) or status.begins_with(TranslationServer.translate("A numbered wall has more bulbs than allowed."))
    if done and HintLog.used(_level_key())>0:
        status+=" "+HintLog.solved_note(_level_key())
    if done and solve_note!="":
        status+=" "+solve_note
    var can_next:bool=not _in_daily() and Progress.can_advance(state)
    if done and can_next:
        status+=" "+TranslationServer.translate("Tap Next for the next board.")
    elif hint_text!="" and not done:
        status=hint_text
    status_label.text=("✓ " if done else ("⚠ " if broken else ""))+status
    status_label.add_theme_color_override("font_color",SUCCESS if done else (ERROR if broken else (ACCENT if hint_text!="" else PAPER)))
    status_label.add_theme_color_override("font_focus_color", SUCCESS if done else (ERROR if broken else (ACCENT if hint_text!="" else PAPER)))
    status_label.add_theme_color_override("font_hover_pressed_color", SUCCESS if done else (ERROR if broken else (ACCENT if hint_text!="" else PAPER)))
    undo_button.disabled=history.is_empty()
    hint_button.disabled=done
    prev_button.disabled=_in_daily() or int(state["level"])==0
    next_button.disabled=not can_next
    next_button.text=TranslationServer.translate("Next puzzle") if done and not next_button.disabled else TranslationServer.translate("Next")
    next_button.accessibility_name=next_button.text
    # After a solve, Next is the one filled action; otherwise it reads as navigation.
    if done and not next_button.disabled:_style(next_button,ACCENT,ACCENT_INK,false,true)
    else:_style_quiet(next_button)

## Writes the journey while on a journey board, and the saved journey (never the copy) while on today's board.
func _save()->void:
    var saved:Dictionary=journey_state if _in_daily() else state
    if not Progress.save(saved):push_warning(TITLE+" failed to save local progress.")
    if _in_daily() and not DailyBoard.save(Daily.today(),true,state):push_warning(TITLE+" failed to save today's board.")

func _share()->void:
    var challenge:String=TITLE+TranslationServer.translate(": play puzzle %d")%(int(state["level"])+1)
    if OS.has_feature("web"):
        var base:Variant=JavaScriptBridge.eval("window.location.origin + window.location.pathname",true)
        if typeof(base)==TYPE_STRING and str(base).begins_with("http"):
            challenge+="\n"+str(base)+"?level="+str(int(state["level"])+1)
    DisplayServer.clipboard_set(challenge)
    status_label.text=TranslationServer.translate("Challenge text prepared where clipboard access allows.")
