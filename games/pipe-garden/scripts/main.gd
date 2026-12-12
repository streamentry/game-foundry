extends Control
## Independent touch-first original grid/movement research prototype.
const SafeArea = preload("res://scripts/safe_area.gd")
const Feedback = preload("res://scripts/feedback.gd")
const Factory=preload("res://scripts/level_factory.gd")
const Rules=preload("res://scripts/rules.gd")
const Progress=preload("res://scripts/progress.gd")
const Motion=preload("res://scripts/motion.gd")
const PipeTile=preload("res://scripts/pipe_tile.gd")
const Hints=preload("res://scripts/hints.gd")
const HintLog=preload("res://scripts/hint_log.gd")
const Daily=preload("res://scripts/daily.gd")
const Milestones=preload("res://scripts/milestones.gd")
const DailyBoard=preload("res://scripts/daily_board.gd")
const Chapters=preload("res://scripts/chapters.gd")
const Coach=preload("res://scripts/coach.gd")
const Records=preload("res://scripts/records.gd")
const MODE:String="pipe"
const TITLE:String="Pipe Garden"  # z4: not ui
const SETTINGS_PATH:String="user://settings.json"
const PAPER:Color=Color("#F3EEDD")
const INK:Color=Color("#1E3A2B")
const ACCENT:Color=Color("#A4572A")
const SOFT:Color=Color("#E6DCC2")
const WHITE:Color=Color("#FBF8EE")
const SUCCESS:Color=Color("#2F6B3A")
const EDGE:Color=Color("#C9BE9F")
const GLOW:Color=Color("#F2C9A0")
const MUTED:Color=Color("#4F5E4C")

var motion:=Motion.new()
var coach:=Coach.new()
var coach_panel:PanelContainer
var coach_label:Label
## Turns (presses) on the current board since it was loaded or restarted; hint turns count.
var turns:int=0
var reduce_toggle:CheckButton
var state:Dictionary={}
## The saved journey while a daily board is open (empty otherwise). The journey is
## never written while a daily board is open, so the daily board cannot move it.
var journey_state:Dictionary={}
## Milestone line for the latest journey solve, shown with the solve message.
var solve_note:String=""
var level:Dictionary={}
var history:Array=[]
var cells:Array=[]
var grid:GridContainer
var heading:Label
var chapter_label:Label
var tap_help:Label
var daily_button:Button
var daily_label:Label
var status_label:Label
var progress_label:Label
var next_button:Button
var prev_button:Button
var undo_button:Button
var hint_button:Button

func _ready()->void:
    motion.watch_buttons(self)
    state=Progress.load_saved()
    motion.reduced_motion=_load_reduced_motion()
    coach.load_from_disk()
    _build_ui()
    if DailyBoard.was_open(Daily.today()):
        _enter_daily()
    else:
        _load_level()

func _load_reduced_motion()->bool:
    if not FileAccess.file_exists(SETTINGS_PATH):return false
    var file:=FileAccess.open(SETTINGS_PATH,FileAccess.READ)
    if file==null:return false
    var parser:=JSON.new()
    if parser.parse(file.get_as_text())!=OK or typeof(parser.data)!=TYPE_DICTIONARY:return false
    return bool(parser.data.get("reduced_motion",false))

func _save_reduced_motion()->void:
    var file:=FileAccess.open(SETTINGS_PATH,FileAccess.WRITE)
    if file==null:
        push_warning(TITLE+" failed to save the reduce-motion setting.")
        return
    file.store_string(JSON.stringify({"reduced_motion":motion.reduced_motion}))
    file.close()

func _on_reduce_motion_toggled(on:bool)->void:
    motion.reduced_motion=on
    _save_reduced_motion()

func _label(value:String,px:int,color:Color=INK)->Label:
    var item:=Label.new()
    item.text=value
    item.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
    item.add_theme_font_size_override("font_size",px)
    item.add_theme_color_override("font_color",color)
    item.add_theme_color_override("font_focus_color", color)
    item.add_theme_color_override("font_hover_pressed_color", color)
    return item

func _shape(bg:Color,border:Color,border_px:int,shadow:int)->StyleBoxFlat:
    var shape:=StyleBoxFlat.new()
    shape.bg_color=bg
    shape.border_color=border
    shape.set_border_width_all(border_px)
    shape.set_corner_radius_all(12)
    shape.shadow_size=shadow
    shape.shadow_color=Color(0.1,0.2,0.15,0.14)
    shape.shadow_offset=Vector2(0,2 if shadow>0 else 0)
    return shape

func _style(item:Button,bg:Color,ink:Color)->void:
    var lighter:=bg.lightened(0.04)
    var darker:=bg.darkened(0.06)
    item.add_theme_stylebox_override("normal",_shape(bg,EDGE,1,2))
    item.add_theme_stylebox_override("hover",_shape(lighter,EDGE,1,2))
    item.add_theme_stylebox_override("pressed",_shape(darker,ACCENT,3,0))
    item.add_theme_stylebox_override("disabled",_shape(SOFT,EDGE,1,0))
    var focus:=StyleBoxFlat.new()
    focus.bg_color=Color.TRANSPARENT
    focus.border_color=INK
    focus.set_border_width_all(3)
    focus.set_corner_radius_all(12)
    item.add_theme_stylebox_override("focus",focus)
    item.add_theme_color_override("font_color",ink)
    item.add_theme_color_override("font_hover_pressed_color", ink)
    item.add_theme_color_override("font_hover_color",ink)
    item.add_theme_color_override("font_pressed_color",ink)
    item.add_theme_color_override("font_focus_color",ink)
    item.add_theme_color_override("font_disabled_color",Color("#4F5E4C"))

## Button weights (DESIGN.md section 4): one filled primary action at most; Undo is the
## tonal tool; Hint and Restart are outline; quiet text for navigation and sharing.
const KIND_PRIMARY:="primary"
const KIND_TONAL:="tonal"
const KIND_OUTLINE:="outline"
const KIND_QUIET:="quiet"

func _button(title:String,cb:Callable,kind:String=KIND_OUTLINE)->Button:
    var button:=Button.new()
    button.text=title
    button.accessibility_name=tr(title)
    button.custom_minimum_size=Vector2(0,54)
    button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    button.add_theme_font_size_override("font_size",17)
    button.pressed.connect(cb)
    _restyle(button,kind)
    return button

## Applies a button weight. Safe to call again: Next becomes the primary action once solved.
func _restyle(button:Button,kind:String)->void:
    if kind==KIND_PRIMARY:
        _style(button,ACCENT,WHITE)
        return
    if kind==KIND_OUTLINE:
        _style(button,PAPER,INK)
        button.add_theme_stylebox_override("normal",_shape(PAPER,INK,2,0))
        button.add_theme_stylebox_override("hover",_shape(SOFT,INK,2,0))
        button.add_theme_stylebox_override("pressed",_shape(SOFT,ACCENT,3,0))
        button.add_theme_stylebox_override("disabled",_shape(PAPER,EDGE,2,0))
        return
    if kind==KIND_TONAL:
        # The one soft-filled tool: a 1 px ink edge keeps it legible in grayscale.
        _style(button,SOFT,INK)
        button.add_theme_stylebox_override("normal",_shape(SOFT,INK,1,0))
        button.add_theme_stylebox_override("hover",_shape(EDGE,INK,1,0))
        button.add_theme_stylebox_override("pressed",_shape(EDGE,ACCENT,3,0))
        button.add_theme_stylebox_override("disabled",_shape(PAPER,EDGE,1,0))
        return
    _style(button,PAPER,MUTED)
    button.add_theme_stylebox_override("normal",_shape(Color.TRANSPARENT,Color.TRANSPARENT,0,0))
    button.add_theme_stylebox_override("hover",_shape(SOFT,Color.TRANSPARENT,0,0))
    button.add_theme_stylebox_override("pressed",_shape(SOFT,ACCENT,3,0))
    button.add_theme_stylebox_override("disabled",_shape(Color.TRANSPARENT,Color.TRANSPARENT,0,0))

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
    column.add_child(_label("PIPE GARDEN / ONE CONTINUOUS FLOW",16,ACCENT))
    column.add_child(_label("Turn the pipes into one path.",28))
    column.add_child(_label("Rotate each pipe tile so every open port joins the next. The two end pieces form one continuous route through every tile. No leaks or disconnected loops.",16))
    heading=_label("",16)
    column.add_child(heading)
    # One muted meta line: the chapter, then the badges and the next goal.
    chapter_label=_label("",16,MUTED)
    column.add_child(chapter_label)
    coach_panel=PanelContainer.new()
    var strip:=StyleBoxFlat.new()
    strip.bg_color=SOFT
    strip.border_color=ACCENT
    strip.border_width_left=3
    strip.set_corner_radius_all(8)
    strip.content_margin_left=12
    strip.content_margin_right=12
    strip.content_margin_top=8
    strip.content_margin_bottom=8
    coach_panel.add_theme_stylebox_override("panel",strip)
    coach_label=_label("",16)
    coach_panel.add_child(coach_label)
    column.add_child(coach_panel)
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
    tap_help=_label("Straight tiles have two orientations; corners and ends have four.",16)
    column.add_child(tap_help)
    var actions:=_row()
    undo_button=_button("Undo",_undo,KIND_TONAL)
    actions.add_child(undo_button)
    hint_button=_button("Hint",_hint)
    hint_button.accessibility_description=tr("First press shows where to look. Press again to turn one pipe into place.")
    actions.add_child(hint_button)
    actions.add_child(_button("Restart",_restart))
    column.add_child(actions)
    # One quiet navigation row: a flow row, so an item wraps at large text instead of
    # pushing the column off screen.
    var nav:=HFlowContainer.new()
    nav.alignment=FlowContainer.ALIGNMENT_CENTER
    nav.add_theme_constant_override("h_separation",16)
    prev_button=_button("Previous",_previous,KIND_QUIET)
    next_button=_button("Next",_next,KIND_QUIET)
    daily_button=_button("Today's board",_toggle_daily,KIND_QUIET)
    daily_button.accessibility_description=tr("Plays the same board as everyone today. Does not change your progress.")
    for item in [prev_button,next_button,daily_button]:
        item.size_flags_horizontal=Control.SIZE_FILL
        nav.add_child(item)
    column.add_child(nav)
    column.add_child(_button("Copy challenge",_share,KIND_QUIET))
    daily_label=_label("",16)
    column.add_child(daily_label)
    reduce_toggle=CheckButton.new()
    reduce_toggle.text="Reduce motion"
    reduce_toggle.accessibility_name=tr("Reduce motion")
    reduce_toggle.custom_minimum_size=Vector2(0,48)
    reduce_toggle.add_theme_font_size_override("font_size",16)
    reduce_toggle.add_theme_color_override("font_color",INK)
    reduce_toggle.add_theme_color_override("font_hover_pressed_color", INK)
    reduce_toggle.add_theme_color_override("font_hover_color",INK)
    reduce_toggle.add_theme_color_override("font_focus_color",INK)
    reduce_toggle.button_pressed=motion.reduced_motion
    reduce_toggle.toggled.connect(_on_reduce_motion_toggled)
    column.add_child(reduce_toggle)
    column.add_child(_label("No timer, no account, no ads. Your progress stays on this device.",16))

func _load_level()->void:
    level=Factory.make(int(state["level"]))
    history.clear()
    turns=0
    solve_note=""
    for old in grid.get_children():
        grid.remove_child(old)
        old.queue_free()
    cells.clear()
    HintLog.reset_pending()
    var n:int=int(level["size"])
    grid.columns=n
    for row in range(n):
        for col in range(n):
            var id:int=row*n+col
            var item:Button=PipeTile.new()
            item.custom_minimum_size=Vector2(96,96) if n==3 else (Vector2(76,76) if n==4 else Vector2(64,64))
            item.add_theme_font_size_override("font_size",25)
            item.focus_mode=Control.FOCUS_ALL
            item.pressed.connect(_tap.bind(id))
            grid.add_child(item)
            cells.append(item)
    _refresh()
    motion.stagger_in(cells)

func _tap(index:int)->void:
    _turn(index,1)

## Turns one tile `presses` times as a single undo step (a hint may need several).
func _turn(index:int,presses:int)->void:
    history.append(_snapshot())
    if history.size()>60:history.pop_front()
    var success:bool=false
    var was_solved:bool=Rules.complete(level,state["entries"])
    var water_before:int=Rules.connected(level,state["entries"]).count(true)
    for _press in range(presses):
        success=Progress.rotate(state,index)
    if not success:
        history.pop_back()
        return
    # A daily board never unlocks journey boards; restore the journey's count.
    if _in_daily():
        state["unlocked"]=journey_state["unlocked"]
    turns+=presses
    var newly_solved:bool=not was_solved and Rules.complete(level,state["entries"])
    coach.advance_on("turn",Rules.connected(level,state["entries"]).count(true)-water_before)
    if newly_solved:
        _on_solved()
    HintLog.reset_pending()
    _save()
    _refresh()
    (cells[index] as PipeTile).turn(motion.reduced_motion)
    motion.press(cells[index])
    motion.pop(cells[index])
    if newly_solved:
        # The glow follows the water from the source end to the far end.
        var flow:Array=[]
        for i in Rules.route_order(level,state["entries"]):
            flow.append(cells[int(i)])
        motion.sweep(flow if flow.size()==cells.size() else cells,GLOW)
        motion.celebrate(self,grid.get_global_rect().get_center(),[ACCENT,SUCCESS,SOFT])

## Records a solve once: a daily board counts toward the streak, a journey board
## toward the badges. Neither changes the other or the journey's unlocked boards.
func _on_solved()->void:
    solve_note=""
    coach.advance_on("solve")
    Records.record(_level_key(),turns)
    if _in_daily():
        Daily.record_solve(Daily.today())
    else:
        solve_note=Milestones.record(str(int(state["level"])),Factory.COUNT)
        var number:int=int(state["level"])+1
        if Chapters.is_last_in_chapter(number,Factory.COUNT):
            solve_note=(solve_note+" " if solve_note!="" else "")+tr("Chapter complete: %s.")%Chapters.name_of(number)

func _hint()->void:
    var index:int=int(state["level"])
    var hint:Dictionary=Hints.next_hint(level,state["entries"],Factory.reference_solution(index))
    var action:String=HintLog.step(_level_key(),str(state["entries"]),hint)
    if action=="nudge" or action=="reveal":
        coach.advance_on("hint")
        _refresh_coach()
    if action=="reveal":
        var cell:int=int(hint["cells"][0])
        var presses:int=Hints.turns_needed(str(level["types"][cell]),int(state["entries"][cell]),int(hint["value"]))
        _turn(cell,presses)
        if not Rules.complete(level,state["entries"]):
            status_label.text=str(hint["reveal_text"])
        cells[cell].grab_focus()
        return
    if action=="nudge":
        for i in hint["area"]:
            motion.pulse(cells[int(i)],0.08)
        Feedback.play("tap",self)
    status_label.text=str(hint["text"])

## One undo step: the pipes, the journey's unlocked count and the turn count.
func _snapshot()->Dictionary:
    return {"entries":state["entries"].duplicate(),"unlocked":int(state["unlocked"]),"turns":turns}

func _undo()->void:
    if history.is_empty():return
    var snap:Dictionary=history.pop_back()
    state["entries"]=snap["entries"]
    turns=int(snap["turns"])
    # Undoing the finishing turn re-locks the next board. A daily board never changes
    # the journey's count, so its snapshot already holds the journey's value.
    state["unlocked"]=int(snap["unlocked"])
    HintLog.reset_pending()
    _save()
    _refresh()

## Key for hint bookkeeping: the journey board number, or today's daily key.
func _level_key()->String:
    if _in_daily():
        return Daily.level_key(Daily.today())
    return str(int(state["level"]))

func _in_daily()->bool:
    return not journey_state.is_empty()

## Today's board: remember the journey, then play the shared daily board in a copy
## of the state. Pressing the same button again returns to the journey board.
func _toggle_daily()->void:
    if _in_daily():
        _leave_daily()
    else:
        _enter_daily()

func _enter_daily()->void:
    journey_state=state.duplicate(true)
    state=_daily_start()
    DailyBoard.save(Daily.today(),true,state)
    _load_level()

## Today's board resumes the entries saved for today when they pass the game's own validation
## and are for today's board; otherwise it starts fresh. The journey unlocks are kept.
func _daily_start()->Dictionary:
    var index:int=Daily.index_for(Daily.today(),Factory.COUNT)
    var fresh:Dictionary=Progress.fresh()
    Progress.set_level(fresh,index)
    fresh["unlocked"]=journey_state["unlocked"]
    var saved:Dictionary=DailyBoard.state_for(Daily.today())
    if saved.is_empty():return fresh
    # The saved copy's unlocked count can sit below the daily level, so validate it with the
    # count raised; the journey's own count is put back afterwards.
    saved["unlocked"]=Factory.COUNT
    var checked:Dictionary=Progress.validated(saved)
    if int(checked["level"])!=index:return fresh
    checked["unlocked"]=journey_state["unlocked"]
    return checked

func _leave_daily()->void:
    DailyBoard.save(Daily.today(),false,state)
    state=journey_state
    journey_state={}
    _load_level()

func _restart()->void:
    history.clear()
    turns=0
    HintLog.reset_pending()
    state["entries"]=Rules.blank(level)
    _save()
    _refresh()
    motion.stagger_in(cells)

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

func _refresh()->void:
    if _in_daily():
        heading.text=tr("TODAY'S BOARD  •  %s")%str(level["name"])
    else:
        heading.text=tr("PUZZLE %d OF %d  •  %s")%[int(state["level"])+1,Factory.COUNT,str(level["name"])]
    _refresh_meta()
    _refresh_daily()
    _refresh_coach()
    # The tap help is for the first journey board only.
    tap_help.visible=not _in_daily() and int(state["level"])==0
    var water:Array=Rules.connected(level,state["entries"])
    var spills:Array=Rules.leak_dirs(level,state["entries"])
    for i in range(cells.size()):
        var item:Button=cells[i]
        var value:int=int(state["entries"][i])
        var kind:String=str(level["types"][i])
        (item as PipeTile).set_piece(kind,value,bool(water[i]))
        (item as PipeTile).set_leaks(spills[i])
        var piece_name:String={"E":"end pipe","I":"straight pipe","L":"corner pipe"}.get(kind,"pipe")
        var tile:String=(tr("%s, carries water") if water[i] else tr("%s, not connected yet"))%tr(piece_name)
        if not (spills[i] as Array).is_empty():
            tile+=tr(", open end")
        item.text=""
        item.disabled=false
        item.accessibility_name=tr("Row %d, column %d, %s")%[
            int(i/int(level["size"]))+1,i%int(level["size"])+1,tile.replace("\n"," ")]
        item.tooltip_text=item.accessibility_name
        _style(item,SOFT if kind=="E" else WHITE,INK)
    progress_label.text=tr("Orient all %d tiles into one route.")%(int(level["size"])*int(level["size"]))
    var best_line:String=Records.best_line(Records.best(_level_key()))
    if best_line!="":
        progress_label.text+=" "+best_line
    status_label.text=Rules.status(level,state["entries"])
    var solved:bool=Rules.complete(level,state["entries"])
    if solved and turns>0:
        status_label.text+=" "+Records.solved_line(turns,Records.par(int(state["level"])))
    if solved and HintLog.used(_level_key())>0:
        status_label.text+=" "+HintLog.solved_note(_level_key())
    if solved and solve_note!="":
        status_label.text+=" "+solve_note
    hint_button.disabled=solved
    undo_button.disabled=history.is_empty()
    prev_button.disabled=_in_daily() or int(state["level"])==0
    next_button.disabled=_in_daily() or not Progress.can_advance(state)
    # After a solve, Next is the one primary action; before it, the board is the action.
    _restyle(next_button,KIND_PRIMARY if solved and not next_button.disabled else KIND_QUIET)

## The first-board coach strip: one calm line until the coach is finished.
func _refresh_coach()->void:
    coach_panel.visible=not coach.done
    coach_label.text="" if coach.done else coach.counter()+"  •  "+coach.text()

## One muted meta line under the heading: the chapter (journey only), then the badges
## earned and the next goal.
func _refresh_meta()->void:
    var parts:PackedStringArray=[]
    if not _in_daily():
        parts.append(Chapters.line(int(state["level"])+1,Factory.COUNT))
    for line in [Milestones.badges_text(Factory.COUNT),Milestones.next_text(Factory.COUNT)]:
        if line!="":
            parts.append(line)
    chapter_label.text="  •  ".join(parts)
    chapter_label.visible=chapter_label.text!=""

func _refresh_daily()->void:
    var caption:String="Back to my boards" if _in_daily() else "Today's board"
    daily_button.text=caption
    daily_button.accessibility_name=tr(caption)
    daily_label.text=Daily.status_text(Daily.today())

func _save()->void:
    var saved:Dictionary=journey_state if _in_daily() else state
    if not Progress.save(saved):push_warning(TITLE+" failed to save local progress.")
    if _in_daily():
        DailyBoard.save(Daily.today(),true,state)

## Board content that is not UI text: the current board's name, shown in the heading.
func localization_exempt()->Array:
    var board_name:String=str(level.get("name",""))
    return [] if board_name=="" else [board_name]

func _share()->void:
    var challenge:String=tr("Pipe Garden: play puzzle %d")%(int(state["level"])+1)
    if OS.has_feature("web"):
        var base:Variant=JavaScriptBridge.eval("window.location.origin + window.location.pathname",true)
        if typeof(base)==TYPE_STRING and str(base).begins_with("http"):
            challenge+="\n"+str(base)+"?level="+str(int(state["level"])+1)
    DisplayServer.clipboard_set(challenge)
    status_label.text=tr("Challenge text prepared where clipboard access allows.")
