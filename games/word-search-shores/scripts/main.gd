extends Control
## Original offline word search: straight horizontal/vertical/diagonal taps.
const SafeArea = preload("res://scripts/safe_area.gd")
const Feedback = preload("res://scripts/feedback.gd")
const Factory=preload("res://scripts/level_factory.gd")
const Rules=preload("res://scripts/rules.gd")
const Progress=preload("res://scripts/progress.gd")
const Motion=preload("res://scripts/motion.gd")
const Capsules=preload("res://scripts/capsule_layer.gd")
const Hints=preload("res://scripts/hints.gd")
const HintLog=preload("res://scripts/hint_log.gd")
const Daily=preload("res://scripts/daily.gd")
const Milestones=preload("res://scripts/milestones.gd")
const DailyBoard=preload("res://scripts/daily_board.gd")
const Chapters=preload("res://scripts/chapters.gd")
const SETTINGS_PATH:String="user://settings.json"
## Palette drawn from the icon: sea teal ground, sand-gold highlight, cream letters.
const BG=Color("#17525F")
const SURFACE=Color("#0F3F4C")
const SURFACE_ALT=Color("#226474")
# Tonal fill: found word chips and Undo, the one soft-filled action under the board.
const TONAL=Color("#1D6573")
const INK=Color("#FBF6EA")
const INK_MUTED=Color("#B7DCE4")
const TEXT_DISABLED=Color("#9DB8B9")
const ACCENT=Color("#F2C97D")
const ACCENT_INK=Color("#0C3440")
const SUCCESS=Color("#A7E8C4")
const FOCUS=Color("#A6E3EC")
const CLEAR:=Color(0,0,0,0)
const CELL_MAX:=58.0      # largest square letter cell, in points
const MARGIN_X:=28.0      # 14 pt side margin on each side of the column
const BOARD_PAD:=18.0     # 9 pt padding on each side of the board panel
const GAP:=4

var state:Dictionary={}
var level:Dictionary={}
var history:Array=[]
var selected:int=-1
var cells:Array=[]
var word_ends:Array=[]     # per target word: [start cell, end cell] from the level data
var word_cells:Array=[]    # per target word: every cell on its straight line
var shown:Array=[]         # word indices with a capsule on the board
var chip_labels:Array=[]
var chip_panels:Array=[]
var chip_marks:Array=[]
var count_label:Label
var motion:=Motion.new()
var capsules
var board:PanelContainer
var grid:GridContainer
var board_area:Control
var scroll:ScrollContainer
var cell_side:float=CELL_MAX
var hint_button:Button
var heading:Label
var chapter_label:Label
var result:Label
var chips:HFlowContainer
var note:Label
var reduce_check:CheckButton
var next_button:Button
var prev_button:Button
var undo_button:Button
var daily_button:Button
var daily_label:Label
var help_label:Label
var journey_state:Dictionary={}   # the saved journey while today's board is open (empty otherwise)
var daily_index:int=-1
var solve_note:String=""          # badge line for the latest journey solve

func _ready()->void:
    motion.watch_buttons(self)
    state=Progress.load_saved()
    motion.reduced_motion=_load_reduced_motion()
    _build_ui()
    capsules.reduced_motion=motion.reduced_motion
    _fit_board()
    get_viewport().size_changed.connect(_fit_board)
    _load_level()
    # A board left open on the last visit (G7) comes back as today's board.
    if DailyBoard.was_open(Daily.today()):
        _enter_daily()

func _label(message:String,px:int,color:Color=INK)->Label:
    var item:=Label.new()
    item.text=message
    item.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
    item.add_theme_font_size_override("font_size",px)
    item.add_theme_color_override("font_color",color)
    item.add_theme_color_override("font_focus_color", color)
    item.add_theme_color_override("font_hover_pressed_color", color)
    return item

func _box(fill:Color,border:Color,width:int,radius:int=14,shadow:int=0)->StyleBoxFlat:
    var box:=StyleBoxFlat.new()
    box.bg_color=fill
    box.border_color=border
    box.set_border_width_all(width)
    box.set_corner_radius_all(radius)
    box.shadow_size=shadow
    box.shadow_color=Color(0,0,0,0.28)
    box.shadow_offset=Vector2(0,2)
    return box

## Button roles: "primary" is the one filled action (Next, once a puzzle is solved);
## "tonal" is Undo, the soft-filled action under the chips; "outline" is the secondary
## row (Restart, Hint); "quiet" is text navigation with no fill and no border.
func _style(item:Button,variant:String)->void:
    item.add_theme_stylebox_override("focus",_box(CLEAR,FOCUS,3))
    if variant=="primary":
        item.add_theme_stylebox_override("normal",_box(ACCENT,CLEAR,0,14,4))
        item.add_theme_stylebox_override("hover",_box(ACCENT.lightened(0.08),CLEAR,0,14,4))
        item.add_theme_stylebox_override("pressed",_box(ACCENT.darkened(0.12),CLEAR,0))
        item.add_theme_stylebox_override("disabled",_box(SURFACE,CLEAR,0))
        _set_ink(item,ACCENT_INK)
    elif variant=="tonal":
        item.add_theme_stylebox_override("normal",_box(TONAL,INK_MUTED,1))
        item.add_theme_stylebox_override("hover",_box(TONAL.lightened(0.06),INK_MUTED,1))
        item.add_theme_stylebox_override("pressed",_box(TONAL.darkened(0.08),INK_MUTED,1))
        item.add_theme_stylebox_override("disabled",_box(TONAL,Color(INK_MUTED,0.5),1))
        _set_ink(item,INK)
        item.add_theme_color_override("font_hover_color",INK)
    elif variant=="outline":
        item.add_theme_stylebox_override("normal",_box(CLEAR,INK,2))
        item.add_theme_stylebox_override("hover",_box(CLEAR,INK_MUTED,2))
        item.add_theme_stylebox_override("pressed",_box(CLEAR,INK,2))
        item.add_theme_stylebox_override("disabled",_box(CLEAR,TEXT_DISABLED,2))
        _set_ink(item,INK)
        item.add_theme_color_override("font_hover_color",INK_MUTED)
    else:
        for mode in ["normal","hover","pressed","disabled"]:
            item.add_theme_stylebox_override(mode,_box(CLEAR,CLEAR,0))
        _set_ink(item,INK)
        item.add_theme_color_override("font_hover_color",ACCENT)
    item.add_theme_color_override("font_disabled_color",TEXT_DISABLED)

func _set_ink(item:Button,ink:Color)->void:
    for mode in ["font_color","font_pressed_color","font_focus_color"]:
        item.add_theme_color_override(mode,ink)

func _button(message:String,action:Callable,variant:String="outline")->Button:
    var item:=Button.new()
    item.text=message
    item.accessibility_name=tr(message)
    item.custom_minimum_size=Vector2(0,54)
    item.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    item.add_theme_font_size_override("font_size",17)
    _style(item,variant)
    item.pressed.connect(action)
    return item

func _row()->HBoxContainer:
    var row:=HBoxContainer.new()
    row.add_theme_constant_override("separation",9)
    return row

func _build_ui()->void:
    var bg:=ColorRect.new()
    bg.color=BG
    bg.mouse_filter=Control.MOUSE_FILTER_IGNORE
    add_child(bg)
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    scroll=ScrollContainer.new()
    scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER  # scrolls by touch; no permanent bar
    add_child(scroll)
    scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    SafeArea.attach(scroll)
    (func() -> void: Feedback.attach_toggles(self)).call_deferred()
    scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
    var margin:=MarginContainer.new()
    scroll.add_child(margin)
    margin.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    for kv in [["margin_left",14],["margin_right",14],["margin_top",20],["margin_bottom",23]]:
        margin.add_theme_constant_override(kv[0],kv[1])
    var column:=VBoxContainer.new()
    margin.add_child(column)
    column.add_theme_constant_override("separation",12)
    column.add_child(_label("WORD SEARCH SHORES / FIND WHAT IS HIDDEN",16,ACCENT))
    column.add_child(_label("Three words, one little shore.",27))
    column.add_child(_label("Find each word in the list. Words run across, down or on a slant, either way round.",16,INK_MUTED))
    heading=_label("",16)
    column.add_child(heading)
    chapter_label=_label("",16,INK_MUTED)   # one muted meta line: chapter and badge goal
    column.add_child(chapter_label)
    var panel:=_box(SURFACE,CLEAR,0,18,10)
    panel.set_content_margin_all(9.0)
    board=PanelContainer.new()
    board.add_theme_stylebox_override("panel",panel)
    board.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
    column.add_child(board)
    board_area=Control.new()
    board.add_child(board_area)
    capsules=Capsules.new()
    board_area.add_child(capsules)
    capsules.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    grid=GridContainer.new()
    grid.columns=6
    grid.add_theme_constant_override("h_separation",GAP)
    grid.add_theme_constant_override("v_separation",GAP)
    board_area.add_child(grid)
    grid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    help_label=_label("Tap the first letter, then the last.",16,INK_MUTED)
    column.add_child(help_label)
    note=_label("",16,INK_MUTED)
    note.visible=false  # empty until a tap or hint has something to say; no gap on load
    column.add_child(note)
    result=_label("",16)
    result.visible=false
    column.add_child(result)
    # The count sits right above the word chips; the chips sit right above the action row.
    count_label=_label("",16)
    column.add_child(count_label)
    chips=HFlowContainer.new()
    chips.add_theme_constant_override("h_separation",10)
    chips.add_theme_constant_override("v_separation",8)
    column.add_child(chips)
    var actions:=_row()
    undo_button=_button("Undo",_undo,"tonal")
    actions.add_child(undo_button)
    hint_button=_button("Hint",_hint)
    hint_button.accessibility_description=tr("First press shows where to look. Press again to mark one word found.")
    actions.add_child(hint_button)
    actions.add_child(_button("Restart",_restart))
    column.add_child(actions)
    # Navigation is one quiet text row: Previous, Next and Today's board together.
    var nav:=HFlowContainer.new()
    nav.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    nav.add_theme_constant_override("h_separation",8)
    nav.add_theme_constant_override("v_separation",8)
    prev_button=_button("Previous",_previous,"quiet")
    next_button=_button("Next puzzle",_next,"quiet")
    daily_button=_button("Today's board",_toggle_daily,"quiet")
    daily_button.accessibility_description=tr("Plays the same board as everyone today. Does not change your progress.")
    nav.add_child(prev_button)
    nav.add_child(next_button)
    nav.add_child(daily_button)
    column.add_child(nav)
    daily_label=_label("",16,INK_MUTED)
    column.add_child(daily_label)
    column.add_child(_button("Copy challenge",_share,"quiet"))
    reduce_check=CheckButton.new()
    reduce_check.text="Reduce motion"
    reduce_check.accessibility_name=tr("Reduce motion")
    reduce_check.custom_minimum_size=Vector2(0,48)
    reduce_check.add_theme_font_size_override("font_size",16)
    for mode in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
        reduce_check.add_theme_color_override(mode,INK)
    reduce_check.button_pressed=motion.reduced_motion
    reduce_check.toggled.connect(_set_reduced_motion)
    column.add_child(reduce_check)
    column.add_child(_label("Every target has one intended straight-line location. No timers, hidden penalties or account.",16,INK_MUTED))

## Sizes the letter cells so the 6x6 board fits the visible width (safe area
## included), up to CELL_MAX. Re-run whenever the viewport changes size.
func _fit_board()->void:
    if board_area==null:return
    var view:=get_viewport()
    var insets:=SafeArea.insets(view)
    # A ScrollContainer's minimum width includes its (hidden) vertical bar.
    var bar:float=scroll.get_v_scroll_bar().get_combined_minimum_size().x if scroll!=null else 0.0
    var column:float=view.get_visible_rect().size.x-float(insets["left"])-float(insets["right"])-MARGIN_X-bar
    cell_side=clampf(floorf((column-BOARD_PAD-5*GAP)/6.0),1.0,CELL_MAX)
    var span:=6*cell_side+5*GAP
    board_area.custom_minimum_size=Vector2(span,span)
    for cell in cells:
        (cell as Button).custom_minimum_size=Vector2(cell_side,cell_side)

func _build_chips()->void:
    for child in chips.get_children():
        chips.remove_child(child)
        child.queue_free()
    chip_panels.clear()
    chip_labels.clear()
    chip_marks.clear()
    for word in level["words"]:
        var panel:=PanelContainer.new()
        panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
        var row:=HBoxContainer.new()
        row.add_theme_constant_override("separation",8)
        var mark:=Control.new()
        mark.custom_minimum_size=Vector2(16,16)
        mark.mouse_filter=Control.MOUSE_FILTER_IGNORE
        mark.set_meta("found",false)
        mark.draw.connect(_draw_chip_mark.bind(mark))
        row.add_child(mark)
        var label:=RichTextLabel.new()
        label.bbcode_enabled=true
        label.fit_content=true
        label.scroll_active=false
        label.mouse_filter=Control.MOUSE_FILTER_IGNORE
        label.autowrap_mode=TextServer.AUTOWRAP_OFF
        label.add_theme_font_size_override("normal_font_size",18)
        label.add_theme_color_override("default_color",INK)
        row.add_child(label)
        panel.add_child(row)
        chips.add_child(panel)
        chip_panels.append(panel)
        chip_labels.append(label)
        chip_marks.append(mark)
        _set_chip(chip_labels.size()-1,str(word),false)

## One word chip. Open: an outline pill with an open ring and the word in ink. Found: a filled
## tonal pill with a drawn check mark and the word struck through, so the state is in shape and text.
func _set_chip(index:int,word:String,found:bool)->void:
    var panel:PanelContainer=chip_panels[index]
    var label:RichTextLabel=chip_labels[index]
    var mark:Control=chip_marks[index]
    var shape:=_box(TONAL if found else CLEAR,CLEAR if found else INK_MUTED,0 if found else 2,18)
    shape.content_margin_left=12.0
    shape.content_margin_right=12.0
    shape.content_margin_top=6.0
    shape.content_margin_bottom=6.0
    panel.add_theme_stylebox_override("panel",shape)
    label.text=("[s]%s[/s]"%word) if found else word
    mark.set_meta("found",found)
    mark.queue_redraw()
    panel.accessibility_name=tr("%s, found")%word if found else tr("%s, not found")%word

func _draw_chip_mark(mark:Control)->void:
    if bool(mark.get_meta("found",false)):
        mark.draw_polyline(PackedVector2Array([Vector2(2.5,8.5),Vector2(6.5,12.5),Vector2(13.5,3.5)]),ACCENT,2.6,true)
    else:
        mark.draw_arc(Vector2(8,8),5.5,0.0,TAU,32,INK_MUTED,2.0,true)

func _load_level()->void:
    level=Factory.make(int(state["level"]))
    selected=-1
    history.clear()
    solve_note=""
    HintLog.reset_pending()
    word_ends.clear()
    word_cells.clear()
    for word in level["words"]:
        var ends:Array=Rules.match_paths(level,str(word))[0]
        word_ends.append(ends)
        word_cells.append(Rules.path_between(level,int(ends[0]),int(ends[1])))
    for child in grid.get_children():
        grid.remove_child(child)
        child.queue_free()
    cells.clear()
    for id in range(36):
        var item:=Button.new()
        item.text=str(level["letters"])[id]
        item.custom_minimum_size=Vector2(cell_side,cell_side)
        item.add_theme_font_size_override("font_size",28)
        item.focus_mode=Control.FOCUS_ALL
        item.pressed.connect(_tap.bind(id))
        grid.add_child(item)
        cells.append(item)
    capsules.cells=cells
    capsules.clear()
    shown.clear()
    _build_chips()
    motion.stagger_in(cells)
    _refresh()

func _tap(index:int)->void:
    motion.press(cells[index])
    if selected<0:
        selected=index
        _set_line(note,tr("First letter at row %d, column %d. Tap its last letter.")%[int(index/6)+1,index%6+1])
        _refresh()
        return
    var word_index:int=Rules.matched_word(level,selected,index)
    var found_now:int=-1
    if word_index>=0 and int(state["entries"][word_index])==0:
        if _mark_found(word_index,selected,index):
            found_now=word_index
    else:
        _set_line(note,tr("No new word runs between those letters. Try another start."))
        motion.shake(cells[index])
    selected=-1
    _refresh(found_now)

## The one way a word becomes found, from a tap pair or from a hint reveal.
## Records undo history, saves, and plays the found effects. Returns false if
## the word was already found or the move is not valid.
func _mark_found(word_index:int,first:int,last:int)->bool:
    var was_solved:bool=Rules.complete(level,state["entries"])
    history.append(state["entries"].duplicate())
    if history.size()>24:history.pop_front()
    if not Progress.update(state,word_index,1):
        history.pop_back()
        return false
    if _in_daily():
        state["unlocked"]=journey_state["unlocked"]   # a daily board never unlocks journey boards
    if not was_solved and Rules.complete(level,state["entries"]):
        _on_solved()
    _save()
    _set_line(note,tr("Found %s. Choose another word.")%str(level["words"][word_index]))
    motion.pop(cells[first])
    motion.pop(cells[last])
    var line:Array=[]
    for cell in word_cells[word_index]:
        line.append(cells[int(cell)])
    motion.sweep(line,ACCENT)
    if Rules.complete(level,state["entries"]):
        motion.sweep(cells,ACCENT)
        motion.celebrate(self,board.get_global_rect().get_center(),[ACCENT,SUCCESS,SURFACE])
    return true

## Records a solve once: a daily board counts toward the streak, a journey board
## toward the badges. Neither changes the other or the journey's unlocked boards.
func _on_solved()->void:
    solve_note=""
    if _in_daily():
        Daily.record_solve(Daily.today())
    else:
        solve_note=Milestones.record(str(int(state["level"])),Factory.COUNT)
        if Chapters.is_last_in_chapter(int(state["level"])+1,Factory.COUNT):
            var done:=tr("Chapter complete: %s.")%Chapters.name_of(int(state["level"])+1)
            solve_note=(solve_note+" "+done) if solve_note!="" else done

func _in_daily()->bool:
    return not journey_state.is_empty()

## Key for hint bookkeeping: the journey board number, or today's daily key.
func _level_key()->String:
    if _in_daily():
        return Daily.level_key(Daily.today())
    return str(int(state["level"]))

## Today's board: remember the journey, then play the shared daily board in a copy
## of the state. Pressing the same button again returns to the journey board.
func _toggle_daily()->void:
    if _in_daily():
        _leave_daily()
    else:
        _enter_daily()

func _enter_daily()->void:
    journey_state=state.duplicate(true)
    daily_index=Daily.index_for(Daily.today(),Factory.COUNT)
    state=state.duplicate(true)
    Progress.set_level(state,daily_index)
    _resume_daily_entries()
    DailyBoard.save(Daily.today(),true,state)
    _load_level()

## Restores the entries saved for today's board (G7), if they were saved for this
## board. The entries pass the game's own validation; anything else starts fresh.
func _resume_daily_entries()->void:
    var saved:Dictionary=DailyBoard.state_for(Daily.today())
    if saved.is_empty() or int(saved.get("level",-1))!=daily_index:return
    # The journey's unlocked count does not apply to the daily copy, so only the
    # entries are checked here; the copy's unlocked count is never used.
    var candidate:Dictionary=saved.duplicate(true)
    candidate["unlocked"]=Factory.COUNT
    var checked:Dictionary=Progress.validated(candidate)
    if int(checked["level"])!=daily_index:return
    state["entries"]=checked["entries"]

func _leave_daily()->void:
    DailyBoard.save(Daily.today(),false,state)
    state=journey_state
    journey_state={}
    daily_index=-1
    _load_level()

## Two presses on the same board. The first ("nudge") changes nothing on the
## board: it points at a stray first letter, or at the line where the next word
## starts. The second reveals one word through _mark_found, so Undo still works.
func _hint()->void:
    var index:int=int(state["level"])
    var hint:Dictionary=Hints.next_hint(level,state["entries"],Factory.reference_paths(index),selected)
    var action:String=HintLog.step(_level_key(),str(state["entries"]),hint)
    if action=="reveal":
        var word:int=int(hint["cells"][0])
        var ends:Array=word_cells[word]
        selected=-1
        if not _mark_found(word,int(ends[0]),int(ends[ends.size()-1])):
            return
        _refresh(word)
        if not Rules.complete(level,state["entries"]):
            _set_line(note,str(hint["reveal_text"]))
        (cells[int(hint["focus"])] as Button).grab_focus()
        return
    _set_line(note,str(hint["text"]))
    if action!="none":
        Feedback.play("tap",self)
    for i in hint["area"]:
        motion.pulse(cells[int(i)],0.08)
    if int(hint["focus"])>=0:
        (cells[int(hint["focus"])] as Button).grab_focus()

func _undo()->void:
    if history.is_empty():return
    state["entries"]=history.pop_back()
    selected=-1
    HintLog.reset_pending()
    _save()
    _refresh()

func _restart()->void:
    history.clear()
    selected=-1
    state["entries"]=Rules.blank(level)
    _save()
    motion.stagger_in(cells)
    _refresh()

func _next()->void:
    if _in_daily() or not Progress.can_advance(state):return
    Progress.set_level(state,int(state["level"])+1)
    _save()
    _load_level()
    motion.slide_swap(board,1)

func _previous()->void:
    if _in_daily() or int(state["level"])==0:return
    Progress.set_level(state,int(state["level"])-1)
    _save()
    _load_level()
    motion.slide_swap(board,-1)

## A status line takes no space while it is empty: hidden when it has no text.
func _set_line(item:Label,value:String)->void:
    item.text=value
    item.visible=value!=""

func _refresh(animate_word:int=-1)->void:
    if _in_daily():
        heading.text=tr("TODAY'S BOARD  •  %s")%str(level["name"])
    else:
        heading.text=tr("SHORE %d OF %d  •  %s")%[int(state["level"])+1,Factory.COUNT,str(level["name"])]
    help_label.visible=not _in_daily() and int(state["level"])==0
    _refresh_badges()
    _refresh_daily()
    var solved_cells:Dictionary={}
    var found_count:int=0
    for i in range(level["words"].size()):
        var word:String=str(level["words"][i])
        var completed:bool=int(state["entries"][i])==1
        _set_chip(i,word,completed)
        if completed:
            found_count+=1
            for cell in word_cells[i]:
                solved_cells[int(cell)]=true
    for i in range(36):
        var button:Button=cells[i]
        var solved:bool=solved_cells.has(i)
        _style_cell(button,solved,selected==i)
        button.accessibility_name=_cell_name(i,solved)
    _sync_capsules(animate_word)
    var is_solved:bool=Rules.complete(level,state["entries"])
    count_label.text=tr("%d of %d words found.")%[found_count,state["entries"].size()]
    var result_text:String=Rules.status(level,state["entries"]) if is_solved else ""
    if is_solved and HintLog.used(_level_key())>0:
        result_text+=" "+HintLog.solved_note(_level_key())
    if is_solved and solve_note!="":
        result_text+=" "+solve_note
    _set_line(result,result_text)
    hint_button.disabled=is_solved
    undo_button.disabled=history.is_empty()
    next_button.disabled=_in_daily() or not Progress.can_advance(state)
    # After a solve an enabled Next is the one filled action; otherwise it is quiet text.
    if is_solved and not next_button.disabled:
        _style(next_button,"primary")
    else:
        _style(next_button,"quiet")
    prev_button.disabled=_in_daily() or int(state["level"])==0

## One muted meta line under the heading: the chapter (journey boards only), then the
## badges earned and the next goal.
func _refresh_badges()->void:
    var parts:PackedStringArray=[]
    if not _in_daily():
        parts.append(Chapters.line(int(state["level"])+1,Factory.COUNT))
    for line in [Milestones.badges_text(Factory.COUNT),Milestones.next_text(Factory.COUNT)]:
        if line!="":parts.append(line)
    chapter_label.text="  •  ".join(parts)
    chapter_label.visible=not parts.is_empty()

func _refresh_daily()->void:
    var caption:=tr("Back to my boards") if _in_daily() else tr("Today's board")
    daily_button.text=caption
    daily_button.accessibility_name=caption
    daily_label.text=Daily.status_text(Daily.today())

func _cell_box(fill:Color,border:Color,width:int)->StyleBoxFlat:
    var box:=_box(fill,border,width,12)
    return box

func _style_cell(button:Button,solved:bool,current:bool)->void:
    # Cell backgrounds stay transparent so the sand capsule behind them shows through.
    var ring:=FOCUS if current else CLEAR
    var ring_width:=3 if current else 0
    button.add_theme_stylebox_override("normal",_cell_box(Color(1,1,1,0.16) if current else CLEAR,ring,ring_width))
    button.add_theme_stylebox_override("hover",_cell_box(Color(1,1,1,0.10),ring,ring_width))
    button.add_theme_stylebox_override("pressed",_cell_box(Color(1,1,1,0.16),ring,ring_width))
    button.add_theme_stylebox_override("disabled",_cell_box(CLEAR,CLEAR,0))
    button.add_theme_stylebox_override("focus",_cell_box(CLEAR,FOCUS,3))
    var ink:=ACCENT_INK if solved else INK
    for mode in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_disabled_color"]:
        button.add_theme_color_override(mode,ink)

func _cell_name(index:int,solved:bool)->String:
    var label:=tr("Row %d, column %d, letter %s")%[int(index/6)+1,index%6+1,str(cells[index].text)]
    if index==selected:
        label+=tr(", first letter chosen, tap its last letter")
    return label+(tr(", part of a found word") if solved else "")

## Keeps one capsule per found word. Adding a word animates only that word;
## anything removed (undo, restart) rebuilds the capsules at rest.
func _sync_capsules(animate_word:int=-1)->void:
    var wanted:Array=[]
    for i in range(level["words"].size()):
        if int(state["entries"][i])==1:
            wanted.append(i)
    var stale:bool=false
    for s in shown:
        if not wanted.has(s):
            stale=true
    if stale:
        capsules.clear()
        shown.clear()
    for i in wanted:
        if not shown.has(i):
            var ends:Array=word_ends[i]
            capsules.add_word(int(ends[0]),int(ends[1]),i==animate_word)
            shown.append(i)

func _set_reduced_motion(on:bool)->void:
    motion.reduced_motion=on
    capsules.reduced_motion=on
    reduce_check.set_pressed_no_signal(on)
    _save_settings(on)

func _load_reduced_motion()->bool:
    if not FileAccess.file_exists(SETTINGS_PATH):return false
    var file:=FileAccess.open(SETTINGS_PATH,FileAccess.READ)
    if file==null:return false
    var parser:=JSON.new()
    if parser.parse(file.get_as_text())!=OK:return false
    var data:Dictionary=parser.data if typeof(parser.data)==TYPE_DICTIONARY else {}
    return typeof(data.get("reduced_motion",null))==TYPE_BOOL and bool(data["reduced_motion"])

func _save_settings(on:bool)->void:
    var file:=FileAccess.open(SETTINGS_PATH,FileAccess.WRITE)
    if file==null:
        push_warning("Word Search Shores could not save settings.")
        return
    file.store_string(JSON.stringify({"reduced_motion":on}))
    file.close()

## Board content on screen that is not UI text: the board name and its target words.
func localization_exempt()->Array:
    var out:Array=[]
    if level.is_empty():return out
    out.append(str(level.get("name","")))
    for word in level.get("words",[]):
        out.append(str(word))
    return out.filter(func(item:String)->bool: return item!="")

func _save()->void:
    var saved:Dictionary=journey_state if _in_daily() else state
    if not Progress.save(saved):push_warning("Word Search Shores could not save progress.")
    if _in_daily():
        DailyBoard.save(Daily.today(),true,state)

func _share()->void:
    var message:String=tr("Word Search Shores: find three words on shore %d")%(int(state["level"])+1)
    if OS.has_feature("web"):
        var base:Variant=JavaScriptBridge.eval("window.location.origin + window.location.pathname",true)
        if typeof(base)==TYPE_STRING and str(base).begins_with("http"):
            message+="\n"+str(base)+"?level="+str(int(state["level"])+1)
    DisplayServer.clipboard_set(message)
    _set_line(result,"Challenge text prepared where clipboard access allows.")
