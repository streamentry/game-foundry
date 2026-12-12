extends Control
## Independent touch-first original grid/movement research prototype.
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
const BestMoves=preload("res://scripts/best_moves.gd")
const TITLE:String="Sliding Tiles"
const SETTINGS_PATH:String="user://settings.json"
const SLIDE_SECONDS:float=0.14
# Warm walnut and wood palette sampled from icon.png (see DESIGN.md).
const BG:Color=Color("#3C2418")
const SURFACE:Color=Color("#54361E")
const SURFACE_ALT:Color=Color("#5C3A22")
const INK:Color=Color("#F6E7C8")
const INK_MUTED:Color=Color("#D9C3A0")
const ACCENT:Color=Color("#E0A458")
const DARK:Color=Color("#3C2418")
const TILE:Color=Color("#EACCA2")
const TILE_INK:Color=Color("#784E2A")
const EDGE:Color=Color("#7A5238")
const FOCUS:Color=Color("#FFD27A")
const SUCCESS:Color=Color("#B5D08A")
const ALERT:Color=Color("#F2977F")
# Tonal fill for Undo: the one soft-filled action, next to the outlined Hint and Restart.
const TONAL:Color=Color("#6A4628")
const PAPER:Color=BG

var state:Dictionary={}
var level:Dictionary={}
var history:Array=[]
## Slides made on this board. history is capped, so it cannot count them.
var moves:int=0
var cells:Array=[]
var grid:GridContainer
var heading:Label
var status_label:Label
var progress_label:Label
var next_button:Button
var prev_button:Button
var undo_button:Button
var hint_button:Button
## The saved journey while a daily board is open (empty otherwise). The journey is
## never written while a daily board is open, so the daily board cannot move it.
var journey_state:Dictionary={}
## Milestone line for the latest journey solve, shown with the solve message.
var solve_note:String=""
## Route line for the latest solve: shortest route, or the personal best.
var route_note:String=""
## False when the board was resumed mid-solve, so `moves` cannot show the true route.
var started_fresh:bool=true
## "IN ORDER" stamp under the board: its row is shown only on a solved board.
var stamp:Label
var stamp_row:CenterContainer
var stamp_tween:Tween
var chapter_label:Label
var daily_button:Button
var daily_label:Label
var tray:PanelContainer
var reduce_motion:CheckButton
var settings:Dictionary={}
var motion:=Motion.new()

func _ready()->void:
    motion.watch_buttons(self)
    state=Progress.load_saved()
    settings=_load_settings()
    motion.reduced_motion=bool(settings["reduced_motion"])
    _build_ui()
    _load_level()
    if DailyBoard.was_open(Daily.today()):
        _toggle_daily()

func _label(value:String,px:int,color:Color=INK)->Label:
    var item:=Label.new()
    item.text=value
    item.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
    item.add_theme_font_size_override("font_size",px)
    item.add_theme_color_override("font_color",color)
    item.add_theme_color_override("font_focus_color", color)
    item.add_theme_color_override("font_hover_pressed_color", color)
    return item

func _style(item:Button,bg:Color,ink:Color,active:bool=false)->void:
    var shape:=StyleBoxFlat.new()
    shape.bg_color=bg
    shape.border_color=ACCENT if active else EDGE
    shape.set_border_width_all(3 if active else 1)
    shape.set_corner_radius_all(12)
    var raised:bool=bg!=BG
    shape.shadow_color=Color(0,0,0,0.35)
    shape.shadow_size=4 if raised else 0
    shape.shadow_offset=Vector2(0,2)
    var hover:=shape.duplicate() as StyleBoxFlat
    hover.bg_color=bg.lightened(0.06)
    var pressed:=shape.duplicate() as StyleBoxFlat
    pressed.bg_color=bg.darkened(0.08)
    pressed.shadow_size=1 if raised else 0
    pressed.shadow_offset=Vector2(0,1)
    item.add_theme_stylebox_override("normal",shape)
    item.add_theme_stylebox_override("hover",hover)
    item.add_theme_stylebox_override("pressed",pressed)
    item.add_theme_stylebox_override("disabled",shape)
    var focus:=StyleBoxFlat.new()
    focus.bg_color=Color.TRANSPARENT
    focus.border_color=FOCUS
    focus.set_border_width_all(3)
    focus.set_corner_radius_all(12)
    item.add_theme_stylebox_override("focus",focus)
    for mode in ["font_color","font_hover_color","font_pressed_color", "font_focus_color", "font_hover_pressed_color","font_disabled_color"]:
        item.add_theme_color_override(mode,ink)

## Shape cue for a tile in its home slot: a 4 px engraved underline on every state.
## Call after _style, which builds fresh boxes each refresh.
func _mark_home(item:Button)->void:
    for mode in ["normal","hover","pressed","disabled"]:
        var shape:=item.get_theme_stylebox(mode) as StyleBoxFlat
        if shape==null:continue
        var marked:=shape.duplicate() as StyleBoxFlat
        marked.border_width_bottom=4
        if marked.border_width_top==1:marked.border_color=TILE_INK
        item.add_theme_stylebox_override(mode,marked)

## Secondary action: no fill at rest, a 2 px ink-muted outline, ink text, no shadow.
func _outline_button(title:String,cb:Callable)->Button:
    var button:=_button(title,cb)
    button.add_theme_stylebox_override("normal",_plain_box(Color.TRANSPARENT,INK_MUTED,2))
    button.add_theme_stylebox_override("hover",_plain_box(SURFACE,INK_MUTED,2))
    button.add_theme_stylebox_override("pressed",_plain_box(SURFACE_ALT,INK_MUTED,2))
    button.add_theme_stylebox_override("disabled",_plain_box(Color.TRANSPARENT,INK_MUTED,1))
    button.add_theme_stylebox_override("focus",_plain_box(Color.TRANSPARENT,FOCUS,3))
    for mode in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color","font_disabled_color"]:
        button.add_theme_color_override(mode,INK)
    return button

## Undo: the one tonal action (soft fill, ink text, the same 1 px ink-muted edge as the outlines).
func _tonal_button(title:String,cb:Callable)->Button:
    var button:=_button(title,cb)
    button.add_theme_stylebox_override("normal",_plain_box(TONAL,INK_MUTED,1))
    button.add_theme_stylebox_override("hover",_plain_box(TONAL.lightened(0.06),INK_MUTED,1))
    button.add_theme_stylebox_override("pressed",_plain_box(TONAL.darkened(0.08),INK_MUTED,1))
    button.add_theme_stylebox_override("disabled",_plain_box(TONAL,INK_MUTED,1))
    button.add_theme_stylebox_override("focus",_plain_box(Color.TRANSPARENT,FOCUS,3))
    for mode in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color","font_disabled_color"]:
        button.add_theme_color_override(mode,INK)
    return button

## Navigation: text only, no fill or border, muted ink (the quiet row under the actions).
func _nav_button(title:String,cb:Callable)->Button:
    var button:=_button(title,cb)
    for state_name in ["normal","hover","pressed","disabled"]:
        button.add_theme_stylebox_override(state_name,_plain_box(Color.TRANSPARENT,Color.TRANSPARENT,0))
    button.add_theme_stylebox_override("focus",_plain_box(Color.TRANSPARENT,FOCUS,3))
    for mode in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color","font_disabled_color"]:
        button.add_theme_color_override(mode,INK_MUTED)
    return button

func _plain_box(fill:Color,border:Color,width:int)->StyleBoxFlat:
    var shape:=StyleBoxFlat.new()
    shape.bg_color=fill
    shape.border_color=border
    shape.set_border_width_all(width)
    shape.set_corner_radius_all(12)
    return shape

func _button(title:String,cb:Callable,primary:bool=false)->Button:
    var button:=Button.new()
    button.text=title
    button.accessibility_name=tr(title)
    button.custom_minimum_size=Vector2(0,54)
    button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    button.add_theme_font_size_override("font_size",17)
    _style(button,ACCENT if primary else SURFACE_ALT,DARK if primary else INK)
    button.pressed.connect(cb)
    return button

## Built once with the board. Its row stays hidden until the board is solved.
func _stamp_label()->Label:
    stamp=_label(tr("IN ORDER"),22,DARK)
    stamp.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
    stamp.mouse_filter=Control.MOUSE_FILTER_IGNORE
    var shape:=StyleBoxFlat.new()
    shape.bg_color=ACCENT
    shape.border_color=EDGE
    shape.set_border_width_all(3)
    shape.set_corner_radius_all(6)
    shape.content_margin_left=10
    shape.content_margin_right=10
    shape.content_margin_top=4
    shape.content_margin_bottom=4
    stamp.add_theme_stylebox_override("normal",shape)
    stamp.rotation_degrees=-6
    return stamp

## Shows the stamp row on a solved board and resets the stamp otherwise. Scale is left
## alone while solved so the entrance tween from _play_stamp is not cut short.
func _refresh_stamp(solved:bool)->void:
    stamp_row.visible=solved
    if not solved:
        if stamp_tween!=null and stamp_tween.is_valid():stamp_tween.kill()
        stamp.scale=Vector2.ONE
        stamp.rotation_degrees=-6
        return
    stamp.rotation_degrees=-6

## Entrance on the tap that solves the board. Reduced motion lands at rest at once.
func _play_stamp()->void:
    if stamp_tween!=null and stamp_tween.is_valid():stamp_tween.kill()
    stamp.pivot_offset=stamp.get_combined_minimum_size()/2.0
    if motion.reduced_motion or not stamp.is_inside_tree():
        stamp.scale=Vector2.ONE
        return
    stamp.scale=Vector2(1.25,1.25)
    stamp_tween=stamp.create_tween()
    stamp_tween.tween_property(stamp,"scale",Vector2.ONE,0.22) \
        .set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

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
    column.add_child(_label("SLIDING TILES / A SIMPLE JOURNEY",16,ACCENT))
    column.add_child(_label("Bring the numbers home.",28))
    column.add_child(_label("Slide a tile into the empty space until the board reads 1 to 8, with the empty space at bottom right. Tiles move up, down, left or right, never corner to corner.",16))
    heading=_label("",16)
    column.add_child(heading)
    # One muted meta line: the chapter (journey only) and the badge goal.
    chapter_label=_label("",16,INK_MUTED)
    column.add_child(chapter_label)
    var center:=CenterContainer.new()
    column.add_child(center)
    grid=GridContainer.new()
    grid.add_theme_constant_override("h_separation",4)
    grid.add_theme_constant_override("v_separation",4)
    tray=PanelContainer.new()
    tray.add_theme_stylebox_override("panel",_tray_style())
    center.add_child(tray)
    tray.add_child(grid)
    stamp_row=CenterContainer.new()
    column.add_child(stamp_row)
    # A plain Control host keeps the stamp's tilt: containers reset rotation on their direct children.
    var stamp_host:=Control.new()
    stamp_row.add_child(stamp_host)
    stamp_host.add_child(_stamp_label())
    stamp.minimum_size_changed.connect(func() -> void:
        stamp_host.custom_minimum_size=stamp.get_combined_minimum_size())
    stamp_host.custom_minimum_size=stamp.get_combined_minimum_size()
    stamp_row.visible=false
    progress_label=_label("",16)
    column.add_child(progress_label)
    status_label=_label("",16)
    column.add_child(status_label)
    column.add_child(_label("Tap only a numbered tile beside the blank. Every starting arrangement is reachable and has a verified shortest solution.",16))
    var actions:=_row()
    undo_button=_tonal_button("Undo",_undo)
    actions.add_child(undo_button)
    hint_button=_outline_button("Hint",_hint)
    hint_button.accessibility_description=tr("First press shows which tile to slide next. Press again to make that slide.")
    actions.add_child(hint_button)
    actions.add_child(_outline_button("Restart",_restart))
    column.add_child(actions)
    # Wraps onto a second line instead of widening the column when the text grows (QA Z4).
    var nav:=HFlowContainer.new()
    nav.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    nav.add_theme_constant_override("h_separation",8)
    nav.add_theme_constant_override("v_separation",8)
    prev_button=_nav_button("Previous",_previous)
    next_button=_nav_button("Next",_next)
    daily_button=_nav_button("Today's board",_toggle_daily)
    daily_button.accessibility_description=tr("Plays the same board as everyone today. Does not change your progress.")
    nav.add_child(prev_button)
    nav.add_child(next_button)
    nav.add_child(daily_button)
    column.add_child(nav)
    daily_label=_label("",16,INK_MUTED)
    column.add_child(daily_label)
    # Extras sit in their own quiet text row, not as a bordered button.
    var extras:=HFlowContainer.new()
    extras.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    extras.add_child(_nav_button("Copy challenge",_share))
    column.add_child(extras)
    reduce_motion=CheckButton.new()
    reduce_motion.text="Reduce motion"
    reduce_motion.accessibility_name=tr("Reduce motion")
    reduce_motion.custom_minimum_size=Vector2(0,48)
    reduce_motion.add_theme_font_size_override("font_size",17)
    for mode in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
        reduce_motion.add_theme_color_override(mode,INK)
    reduce_motion.button_pressed=motion.reduced_motion
    reduce_motion.toggled.connect(_on_reduce_motion_toggled)
    column.add_child(reduce_motion)
    column.add_child(_label("No timer, no account, no ads. Your progress stays on this device.",16))

func _load_level()->void:
    level=Factory.make(int(state["level"]))
    history.clear()
    moves=0
    solve_note=""
    route_note=""
    started_fresh=state["entries"]==level["initial"]
    HintLog.reset_pending()
    for old in grid.get_children():
        grid.remove_child(old)
        old.queue_free()
    cells.clear()
    var n:int=int(level["size"])
    grid.columns=n
    for row in range(n):
        for col in range(n):
            var id:int=row*n+col
            var item:=Button.new()
            item.custom_minimum_size=Vector2(96,96) if n==3 else Vector2(76,76)
            item.add_theme_font_size_override("font_size",25)
            item.focus_mode=Control.FOCUS_ALL
            item.pressed.connect(_tap.bind(id))
            grid.add_child(item)
            cells.append(item)
    _refresh()
    motion.stagger_in(cells)

func _tap(index:int)->void:
    history.append(state["entries"].duplicate())
    if history.size()>60:history.pop_front()
    var was_solved:bool=Rules.complete(level,state["entries"])
    var success:bool=Progress.slide(state,index)
    if not success:
        history.pop_back()
        motion.shake(cells[index])
        return
    moves+=1
    if _in_daily():
        state["unlocked"]=journey_state["unlocked"]   # a daily board never unlocks journey boards
    if not was_solved and Rules.complete(level,state["entries"]):
        _on_solved()
    _save()
    _refresh()
    _animate_move(index,history.back())

func _undo()->void:
    if history.is_empty():return
    var current:Array=state["entries"]
    state["entries"]=history.pop_back()
    moves=maxi(0,moves-1)
    route_note=""
    _save()
    _refresh()
    _slide_between(state["entries"].find(0),current.find(0))

func _hint()->void:
    var key:String=_level_key()
    var hint:Dictionary=Hints.next_hint(level,state["entries"],Rules.GOAL)
    var action:String=HintLog.step(key,str(state["entries"]),hint)
    if action=="reveal":
        _tap(int(hint["cells"][0]))
        if not Rules.complete(level,state["entries"]):
            status_label.text=str(hint["reveal_text"])
            status_label.add_theme_color_override("font_color",ACCENT)
            status_label.add_theme_color_override("font_focus_color", ACCENT)
            status_label.add_theme_color_override("font_hover_pressed_color", ACCENT)
            (cells[int(hint["to"])] as Button).grab_focus()
        return
    status_label.text=str(hint["text"])
    status_label.add_theme_color_override("font_color",ACCENT)
    status_label.add_theme_color_override("font_focus_color", ACCENT)
    status_label.add_theme_color_override("font_hover_pressed_color", ACCENT)
    Feedback.play("tap",self)
    for i in hint["area"]:
        motion.pulse(cells[int(i)],0.08)
    if not hint["cells"].is_empty():
        (cells[int(hint["cells"][0])] as Button).grab_focus()

func _restart()->void:
    history.clear()
    moves=0
    route_note=""
    started_fresh=true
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
    motion.slide_swap(tray,1)

func _previous()->void:
    if _in_daily() or int(state["level"])==0:return
    Progress.set_level(state,int(state["level"])-1)
    _save()
    _load_level()
    motion.slide_swap(tray,-1)

func _refresh()->void:
    if _in_daily():
        heading.text=tr("TODAY'S BOARD  •  %s")%str(level["name"])
    else:
        heading.text=tr("PUZZLE %d OF %d  •  %s")%[int(state["level"])+1,Factory.COUNT,str(level["name"])]
    _refresh_meta()
    _refresh_daily()
    for i in range(cells.size()):
        var item:Button=cells[i]
        var value:int=int(state["entries"][i])
        var tile:String=" " if value==0 else str(value)
        var background:Color=BG
        var foreground:Color=INK
        var fixed:bool=value==0
        var highlighted:bool=false
        if value>0:
            highlighted=Rules.adjacent(i,state["entries"].find(0))
            background=TILE
            foreground=TILE_INK
            fixed=not highlighted
        item.text=tile
        item.disabled=fixed
        var home:bool=value>0 and value==int(Rules.GOAL[i])
        var spoken:String=tr("empty") if value==0 else "%s, %s"%[tile,tr("can slide") if highlighted else tr("locked")]
        if home:spoken+=", "+tr("home")
        item.accessibility_name=tr("Row %d, column %d, %s")%[
            int(i/int(level["size"]))+1,i%int(level["size"])+1,spoken]
        _style(item,background,foreground,highlighted)
        if home:_mark_home(item)
    var moves_key:String="%d move recorded. Verified minimum: %d" if moves==1 else "%d moves recorded. Verified minimum: %d"
    progress_label.text=tr(moves_key)%[moves,int(level["minimum"])]+"\n"+tr("Tiles home: %d of 8")%Rules.tiles_home(state["entries"])
    status_label.text=Rules.status(level,state["entries"])
    var solved:bool=Rules.complete(level,state["entries"])
    _refresh_stamp(solved)
    if solved and route_note!="":
        status_label.text+=" "+route_note
    var hint_key:String=_level_key()
    if solved and HintLog.used(hint_key)>0:
        status_label.text+=" "+HintLog.solved_note(hint_key)
    if solved and solve_note!="":
        status_label.text+=" "+solve_note
    undo_button.disabled=history.is_empty()
    hint_button.disabled=solved
    prev_button.disabled=_in_daily() or int(state["level"])==0
    next_button.disabled=_in_daily() or not Progress.can_advance(state)
    # Next stays quiet until the board is solved; then it is the one next action, so it takes the accent.
    if solved and not next_button.disabled:
        _style(next_button,ACCENT,DARK)
    else:
        for state_name in ["normal","hover","pressed","disabled"]:
            next_button.add_theme_stylebox_override(state_name,_plain_box(Color.TRANSPARENT,Color.TRANSPARENT,0))
        for mode in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color","font_disabled_color"]:
            next_button.add_theme_color_override(mode,INK_MUTED)

func _save()->void:
    var saved:Dictionary=journey_state if _in_daily() else state
    if not Progress.save(saved):push_warning(TITLE+" failed to save local progress.")
    if _in_daily():
        DailyBoard.save(Daily.today(),true,state)

## Records a solve once: a daily board counts toward the streak, a journey board
## toward the badges. Neither changes the other or the journey's unlocked boards.
func _on_solved()->void:
    solve_note=""
    route_note=""
    if started_fresh:
        var best_result:Dictionary=BestMoves.record(_level_key(),moves)
        var shortest:int=int(level["minimum"])
        if moves==shortest:
            route_note=tr("Solved in %d moves. You found the shortest route.")%moves
        else:
            route_note=tr("Solved in %d moves. Your best: %d. Shortest route: %d.")%[moves,int(best_result["best"]),shortest]
    if _in_daily():
        Daily.record_solve(Daily.today())
    else:
        var board:int=int(state["level"])+1
        solve_note=Milestones.record(str(int(state["level"])),Factory.COUNT)
        if Chapters.is_last_in_chapter(board,Factory.COUNT):
            var chapter_note:String=str(TranslationServer.translate("Chapter complete: %s.")) % Chapters.name_of(board)
            solve_note=(solve_note+" "+chapter_note).strip_edges()

## Board content on screen that is not UI text: the current board's name.
func localization_exempt()->Array:
    var board_name:String=str(level.get("name",""))
    return [] if board_name=="" else [board_name]

func _in_daily()->bool:
    return not journey_state.is_empty()

## Key for hint bookkeeping: the journey board number, or today's daily key.
func _level_key()->String:
    if _in_daily():
        return Daily.level_key(Daily.today())
    return str(int(state["level"]))

## Today's board: the journey is copied aside and the daily board plays in the copy.
## The same button then reads Back to my boards and returns to the journey board.
func _toggle_daily()->void:
    if _in_daily():
        _leave_daily()
    else:
        _enter_daily()

func _enter_daily()->void:
    journey_state=state.duplicate(true)
    state=state.duplicate(true)
    var index:int=Daily.index_for(Daily.today(),Factory.COUNT)
    Progress.set_level(state,index)
    var resumed:Array=_saved_daily_entries(index)
    if not resumed.is_empty():
        state["entries"]=resumed
    _load_level()
    DailyBoard.save(Daily.today(),true,state)

## Entries of today's board saved before the app closed, or [] to start fresh.
## The saved copy is checked with the game's own validation; a board for another
## index is ignored. Its unlocked count is the journey's, so it is not checked here.
func _saved_daily_entries(index:int)->Array:
    var raw:Dictionary=DailyBoard.state_for(Daily.today())
    if raw.is_empty() or int(raw.get("level",-1))!=index:return []
    raw["unlocked"]=Factory.COUNT
    var clean:Dictionary=Progress.validated(raw)
    if int(clean["level"])!=index:return []
    return clean["entries"]

func _leave_daily()->void:
    DailyBoard.save(Daily.today(),false,state)
    state=journey_state
    journey_state={}
    _load_level()

## One meta line under the heading: the chapter (journey only), then the badges and next goal.
func _refresh_meta()->void:
    var parts:PackedStringArray=[]
    if not _in_daily():
        parts.append(Chapters.line(int(state["level"])+1,Factory.COUNT))
    for line in [Milestones.badges_text(Factory.COUNT),Milestones.next_text(Factory.COUNT)]:
        if line!="":parts.append(line)
    chapter_label.text="  •  ".join(parts)
    chapter_label.visible=not parts.is_empty()

func _refresh_daily()->void:
    var caption:String="Back to my boards" if _in_daily() else "Today's board"
    daily_button.text=caption
    daily_button.accessibility_name=tr(caption)
    daily_label.text=Daily.status_text(Daily.today())

func _share()->void:
    var challenge:String=tr("%s: play puzzle %d")%[TITLE,int(state["level"])+1]
    if OS.has_feature("web"):
        var base:Variant=JavaScriptBridge.eval("window.location.origin + window.location.pathname",true)
        if typeof(base)==TYPE_STRING and str(base).begins_with("http"):
            challenge+="\n"+str(base)+"?level="+str(int(state["level"])+1)
    DisplayServer.clipboard_set(challenge)
    status_label.text=tr("Challenge text prepared where clipboard access allows.")

func _tray_style()->StyleBoxFlat:
    var shape:=StyleBoxFlat.new()
    shape.bg_color=SURFACE
    shape.set_corner_radius_all(16)
    shape.set_content_margin_all(12)
    shape.shadow_color=Color(0,0,0,0.3)
    shape.shadow_size=8
    shape.shadow_offset=Vector2(0,4)
    return shape

func _load_settings()->Dictionary:
    var result:Dictionary={"reduced_motion":false}
    if not FileAccess.file_exists(SETTINGS_PATH):return result
    var file:=FileAccess.open(SETTINGS_PATH,FileAccess.READ)
    if file==null:return result
    var parser:=JSON.new()
    if parser.parse(file.get_as_text())!=OK:return result
    if typeof(parser.data)==TYPE_DICTIONARY:
        result["reduced_motion"]=(parser.data as Dictionary).get("reduced_motion",false)==true
    return result

func _save_settings()->void:
    var file:=FileAccess.open(SETTINGS_PATH,FileAccess.WRITE)
    if file==null:
        push_warning(TITLE+" could not save display settings.")
        return
    file.store_string(JSON.stringify({"reduced_motion":motion.reduced_motion}))
    file.close()

func _on_reduce_motion_toggled(on:bool)->void:
    motion.reduced_motion=on
    _save_settings()

func _row_done(entries:Array,row:int)->bool:
    for col in range(3):
        if int(entries[row*3+col])!=int(Rules.GOAL[row*3+col]):return false
    return true

## Visual only: the moved tile starts at its old slot and tweens into the new one.
## Game state already holds the final board; reduced motion snaps at once.
func _slide_between(from_slot:int,to_slot:int)->void:
    if from_slot<0 or to_slot<0 or from_slot==to_slot:return
    var n:int=int(level["size"])
    var pitch:=Vector2(cells[0].custom_minimum_size.x+grid.get_theme_constant("h_separation"),
        cells[0].custom_minimum_size.y+grid.get_theme_constant("v_separation"))
    var from_pos:=Vector2(float(from_slot%n),float(int(from_slot/float(n))))*pitch
    var to_pos:=Vector2(float(to_slot%n),float(int(to_slot/float(n))))*pitch
    _slide_tile(cells[to_slot],from_pos-to_pos)

func _slide_tile(cell:Button,from_offset:Vector2)->void:
    cell.offset_transform_enabled=true
    if cell.has_meta(&"_m_slide"):
        var old:Variant=cell.get_meta(&"_m_slide")
        if old is Tween and (old as Tween).is_valid():(old as Tween).kill()
    if motion.reduced_motion or not cell.is_inside_tree():
        cell.offset_transform_position=Vector2.ZERO
        return
    cell.offset_transform_position=from_offset
    var tw:=cell.create_tween()
    cell.set_meta(&"_m_slide",tw)
    tw.tween_property(cell,"offset_transform_position",Vector2.ZERO,SLIDE_SECONDS) \
        .set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _animate_move(index:int,prior:Array)->void:
    var entries:Array=state["entries"]
    var dest:int=prior.find(0)
    motion.press(cells[index])
    motion.pop(cells[dest])
    _slide_between(index,dest)
    if Rules.complete(level,entries):
        _play_stamp()
        motion.sweep(cells,FOCUS)
        motion.celebrate(self,tray.get_global_rect().get_center(),[ACCENT,SUCCESS,TILE])
        return
    for row in range(3):
        if not _row_done(prior,row) and _row_done(entries,row):
            motion.sweep([cells[row*3],cells[row*3+1],cells[row*3+2]],FOCUS)
