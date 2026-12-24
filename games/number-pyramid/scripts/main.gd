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
const Coach=preload("res://scripts/coach.gd")
const SETTINGS_PATH:String="user://settings.json"
const TITLE:String="Number Pyramid"
# DESIGN.md section 2: limestone blocks on a sunny quarry ledge.
const PAPER:Color=Color("#C3E7FC")       # morning sky: the top tone of the painting, also behind the notch
const SHEET:Color=Color("#FBF5E8")       # the cream sheet that holds keys and text
const SURFACE:Color=Color("#FFFFFF")
const SURFACE_ALT:Color=Color("#EFE4CC") # tools
const INK:Color=Color("#1D3140")
const INK_MUTED:Color=Color("#44596A")
const ACCENT:Color=Color("#2F6349")      # sage: number keys and the way on
const ACCENT_DEEP:Color=Color("#1F4633")
const ACCENT_INK:Color=Color("#FFFFFF")
const SUCCESS:Color=Color("#27613F")
const ERROR:Color=Color("#A5301F")
const FOCUS:Color=Color("#1F5FA8")       # chosen stone and focus: sky blue ring
const GLOW:Color=Color("#FFE9A8")
const STONES:Dictionary={
    "input":preload("res://assets/art/stone.png"),
    "sum":preload("res://assets/art/stone.png"),
    "clue":preload("res://assets/art/stone-carved.png"),
    "gold":preload("res://assets/art/stone-gold.png"),
}
const TITLE_FONT=preload("res://fonts/Arvo-Bold.ttf")
const BOLD=preload("res://theme/bold.tres")
const Display=preload("res://scripts/display.gd")
const QuarryView=preload("res://scripts/quarry_view.gd")
## Height kept on the first screen for everything that is not the pyramid.
const AROUND_PYRAMID:float=560.0

var motion:=Motion.new()
var coach=Coach.new()
var coach_done:bool=false   # saved in settings.json; true once the coach is finished or skipped
var coach_box:HBoxContainer
var coach_label:Label
var coach_skip:Button
var reduce_toggle:CheckButton
var board_items:Array=[]
var state:Dictionary={}
var level:Dictionary={}
var history:Array=[]
var selected:int=-1
var cells:Array=[]
var upper_cells:Dictionary={}
var grid:GridContainer
var holder:VBoxContainer
var heading:Label
var feedback:Label
var progress_label:Label
var preview:Label
var key_label:Label
var next_button:Button
## The way on after a win; it takes the place of the number keys.
var onward_button:Button
var keypad:GridContainer
var _wave:Tween=null
var plaque:PanelContainer
var plaque_label:Label
var prev_button:Button
var undo_button:Button
var hint_button:Button
var badge_label:Label
var daily_button:Button
var daily_label:Label
var chapter_label:Label
## The saved journey while a daily board is open (empty otherwise). The journey is
## never written while a daily board is open, so the daily board cannot move it.
var journey_state:Dictionary={}
## Solve line for the latest journey solve (milestone badge), shown with the message.
var solve_note:String=""

func _ready()->void:
    motion.watch_buttons(self)
    state=Progress.load_saved()
    _load_settings()
    # Players updating from a version without the coach already know the board.
    if int(state.get("unlocked",1))>1:coach_done=true
    if coach_done:coach.skip()
    _build_ui()
    _load_level()
    # A player who closed the app mid-daily comes back to today's board (QA G7).
    get_viewport().size_changed.connect(_fit_stones)
    if DailyBoard.was_open(Daily.today()):
        _toggle_daily()

func _load_settings()->void:
    motion.reduced_motion=false
    coach_done=false
    if not FileAccess.file_exists(SETTINGS_PATH):return
    var file:=FileAccess.open(SETTINGS_PATH,FileAccess.READ)
    if file==null:return
    var parser:=JSON.new()
    if parser.parse(file.get_as_text())!=OK or typeof(parser.data)!=TYPE_DICTIONARY:return
    motion.reduced_motion=bool(parser.data.get("reduced_motion",false))
    # Older settings files have no coach_done key; they keep reduced_motion and show the coach.
    var saved_done:Variant=parser.data.get("coach_done",false)
    coach_done=typeof(saved_done)==TYPE_BOOL and bool(saved_done)

func _save_settings()->void:
    var file:=FileAccess.open(SETTINGS_PATH,FileAccess.WRITE)
    if file==null:
        push_warning(TITLE+" could not save its display settings.")
        return
    file.store_string(JSON.stringify({"reduced_motion":motion.reduced_motion,"coach_done":coach_done}))
    file.close()

func set_reduced_motion(on:bool)->void:
    motion.reduced_motion=on
    if reduce_toggle!=null and reduce_toggle.button_pressed!=on:
        reduce_toggle.set_pressed_no_signal(on)
    _save_settings()

func _on_reduce_toggled(on:bool)->void:
    set_reduced_motion(on)

func _label(value:String,px:int,color:Color=INK)->Label:
    var item:=Label.new()
    item.text=value
    item.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
    item.add_theme_font_size_override("font_size",px)
    item.add_theme_color_override("font_color",color)
    item.add_theme_color_override("font_focus_color", color)
    item.add_theme_color_override("font_hover_pressed_color", color)
    return item

func _tint(background:Color,mode:String)->Color:
    match mode:
        "hover":return background.lerp(Color.WHITE,0.08)
        "pressed":return background.darkened(0.07)
        _:return background

## Painted stones. The picture sits behind the button's own number. Kinds differ by shape, not
## only by colour: a printed clue is a carved block with a border line, a sum that is not known
## yet is a see-through block, and your bottom stones are plain solid blocks.
func _style_stone(item:Button,i:int,chosen:bool,wrong:bool,solved:bool)->void:
    var kind:String=stone_kind(i)
    var open:bool=kind=="sum" and item.text=="?"
    var face:TextureRect=item.get_node("face")
    face.texture=STONES["gold" if solved else kind]
    var strong:bool=Display.high_contrast
    face.self_modulate=Color(1,1,1,0.5) if open else (Color(1.5,1.5,1.5) if strong and kind=="clue" and not solved else Color.WHITE)
    item.set_meta("open",open)
    for mode in ["normal","hover","pressed","disabled"]:
        var ring:=StyleBoxFlat.new()
        ring.bg_color=Color(1,1,1,0.14) if mode=="hover" else (Color(0,0,0,0.10) if mode=="pressed" else Color(1,1,1,0))
        ring.set_corner_radius_all(14)
        if kind=="clue" and not wrong:
            # The carved line marks a printed clue in grayscale and after the stones turn gold.
            ring.border_color=Color(INK,0.55)
            ring.set_border_width_all(2)
            ring.set_corner_radius_all(9)
            ring.set_expand_margin_all(-8.0)
        elif wrong or chosen:
            ring.border_color=ERROR if wrong else FOCUS
            ring.set_border_width_all(4)
        item.add_theme_stylebox_override(mode,ring)
    item.add_theme_stylebox_override("focus",_focus_ring())
    for mode in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color","font_disabled_color"]:
        item.add_theme_color_override(mode,Display.DARK_INK if strong else INK)

func _style(item:Button,background:Color,color:Color,edge:Color)->void:
    for mode in ["normal","hover","pressed","disabled"]:
        var shape:=StyleBoxFlat.new()
        shape.bg_color=_tint(background,mode)
        shape.border_color=edge
        shape.border_width_bottom=1 if mode=="pressed" else 4
        shape.set_corner_radius_all(14)
        if mode=="disabled":
            shape.bg_color=Color(background,0.5)
            shape.border_color=Color(edge,0.4)
        item.add_theme_stylebox_override(mode,shape)
    item.add_theme_stylebox_override("focus",_focus_ring())
    for mode in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color"]:
        item.add_theme_color_override(mode,color)
    item.add_theme_color_override("font_disabled_color",INK_MUTED)

## Undo, Erase, Hint and Restart share one width so they read as one row.
func _utility(item:Button)->Button:
    item.custom_minimum_size.x=78.0
    return item

## Navigation and copy: no fill, no border, muted ink text (on the cream sheet), 54 px tall.
func _quiet(item:Button)->void:
    for mode in ["normal","hover","pressed","disabled"]:
        var shape:=StyleBoxFlat.new()
        shape.bg_color=Color(0,0,0,0)
        shape.set_border_width_all(0)
        shape.set_corner_radius_all(12)
        item.add_theme_stylebox_override(mode,shape)
    item.add_theme_stylebox_override("focus",_focus_ring())
    for mode in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color","font_disabled_color"]:
        item.add_theme_color_override(mode,INK_MUTED)

func _focus_ring()->StyleBoxFlat:
    var ring:=StyleBoxFlat.new()
    ring.bg_color=Color.TRANSPARENT
    ring.border_color=FOCUS
    ring.set_border_width_all(3)
    ring.set_corner_radius_all(14)
    return ring

func _button(value:String,action:Callable,primary:bool=false)->Button:
    var item:=Button.new()
    item.text=value
    item.accessibility_name=tr(value)
    item.custom_minimum_size=Vector2(0,54)
    item.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    item.add_theme_font_size_override("font_size",17)
    _style(item,ACCENT if primary else SURFACE_ALT,ACCENT_INK if primary else INK,ACCENT_DEEP if primary else Color("#CDBD9A"))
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
    # The sheet's cream runs on behind the home indicator, below the scrolled content.
    var foot:=ColorRect.new()
    foot.color=SHEET
    foot.mouse_filter=Control.MOUSE_FILTER_IGNORE
    add_child(foot)
    foot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    foot.anchor_top=0.75
    var scroll:=ScrollContainer.new()
    scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER  # scrolls by touch; no permanent bar
    add_child(scroll)
    scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    SafeArea.attach(scroll)
    (func() -> void:
        Feedback.attach_toggles(self)
        # These two settings change the painted stones too, so the board is drawn again.
        for name in ["DisplayLargeTextToggle","DisplayHighContrastToggle"]:
            var toggle:=find_child(name,true,false) as BaseButton
            if toggle!=null:toggle.toggled.connect(func(_on:bool)->void:_redraw_board.call_deferred())).call_deferred()
    scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
    var page:=VBoxContainer.new()
    page.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    page.add_theme_constant_override("separation",-26)   # the sheet overlaps the ledge, so its corners show stone
    scroll.add_child(page)
    # The quarry: sky, name and tips on top, the pyramid standing on the ledge at the bottom.
    var stage:=PanelContainer.new()
    stage.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
    stage.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    page.add_child(stage)
    var view:=QuarryView.new()
    view.mouse_filter=Control.MOUSE_FILTER_IGNORE
    stage.add_child(view)
    var scene:=MarginContainer.new()
    for kv in [["margin_left",16],["margin_right",16],["margin_top",18],["margin_bottom",48]]:
        scene.add_theme_constant_override(kv[0],kv[1])
    stage.add_child(scene)
    var top:=VBoxContainer.new()
    top.add_theme_constant_override("separation",6)
    scene.add_child(top)
    heading=_label("",26)
    heading.add_theme_font_override("font",TITLE_FONT)
    top.add_child(heading)
    chapter_label=_label("",16,INK)
    top.add_child(chapter_label)
    badge_label=_label("",16,INK)
    top.add_child(badge_label)
    # Everything else lies on a cream sheet in front of the scene.
    var sheet:=PanelContainer.new()
    var sheet_style:=StyleBoxFlat.new()
    sheet_style.bg_color=SHEET
    sheet_style.corner_radius_top_left=26
    sheet_style.corner_radius_top_right=26
    sheet_style.shadow_color=Color(0.2,0.15,0.05,0.18)
    sheet_style.shadow_size=10
    sheet.add_theme_stylebox_override("panel",sheet_style)
    sheet.size_flags_vertical=Control.SIZE_EXPAND_FILL
    page.add_child(sheet)
    var margin:=MarginContainer.new()
    sheet.add_child(margin)
    margin.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    for kv in [["margin_left",16],["margin_right",16],["margin_top",14],["margin_bottom",24]]:
        margin.add_theme_constant_override(kv[0],kv[1])
    var column:=VBoxContainer.new()
    margin.add_child(column)
    column.add_theme_constant_override("separation",12)
    # Set-in-stone plaque: shown above the pyramid once a board is solved (outside holder).
    plaque=PanelContainer.new()
    var plaque_style:=StyleBoxFlat.new()
    plaque_style.bg_color=SURFACE
    plaque_style.border_color=Color("#C99A2E")
    plaque_style.set_border_width_all(2)
    plaque_style.set_corner_radius_all(12)
    plaque_style.content_margin_left=12
    plaque_style.content_margin_right=12
    plaque_style.content_margin_top=8
    plaque_style.content_margin_bottom=8
    plaque.add_theme_stylebox_override("panel",plaque_style)
    plaque_label=_label("",18)
    plaque_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
    plaque.add_child(plaque_label)
    plaque.visible=false
    top.add_child(plaque)
    coach_box=HBoxContainer.new()
    top.add_child(coach_box)
    var gap:=Control.new()
    gap.custom_minimum_size=Vector2(0,10)
    top.add_child(gap)
    var centered:=CenterContainer.new()
    top.add_child(centered)
    holder=VBoxContainer.new()
    holder.add_theme_constant_override("separation",0)
    centered.add_child(holder)
    grid=GridContainer.new()
    grid.columns=4
    grid.add_theme_constant_override("h_separation",3)
    grid.add_theme_constant_override("v_separation",4)
    holder.add_child(grid)
    coach_box.add_theme_constant_override("separation",8)
    coach_label=_label("",16)
    coach_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    coach_label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
    coach_box.add_child(coach_label)
    coach_skip=_button("Skip tips",_skip_coach)
    coach_skip.size_flags_horizontal=Control.SIZE_SHRINK_END
    coach_skip.custom_minimum_size=Vector2(112,48)
    coach_box.add_child(coach_skip)
    feedback=_label("",16)
    feedback.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
    column.add_child(feedback)
    keypad=GridContainer.new()
    keypad.columns=5
    keypad.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    keypad.add_theme_constant_override("h_separation",7)
    keypad.add_theme_constant_override("v_separation",7)
    var labels:Array=["1","2","3","4","5","6","7","8","9"]
    for i in range(labels.size()):
        var key:=_button(str(labels[i]),_enter.bind(i+1),true)
        key.custom_minimum_size.y=58
        key.add_theme_font_override("font",TITLE_FONT)
        key.add_theme_font_size_override("font_size",24)
        keypad.add_child(key)
    keypad.add_child(_button("Erase",_enter.bind(0)))
    column.add_child(keypad)
    onward_button=_button("Next",_onward,true)
    onward_button.custom_minimum_size.y=64
    onward_button.add_theme_font_override("font",BOLD)
    onward_button.add_theme_font_size_override("font_size",20)
    onward_button.clip_text=true
    onward_button.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
    onward_button.visible=false
    column.add_child(onward_button)
    reduce_toggle=CheckButton.new()
    reduce_toggle.text="Reduce motion"
    reduce_toggle.accessibility_name=tr("Reduce motion")
    reduce_toggle.custom_minimum_size=Vector2(0,48)
    reduce_toggle.add_theme_font_size_override("font_size",16)
    reduce_toggle.add_theme_color_override("font_color",INK)
    reduce_toggle.add_theme_color_override("font_hover_pressed_color", INK)
    reduce_toggle.add_theme_color_override("font_hover_color",INK)
    reduce_toggle.add_theme_color_override("font_pressed_color",INK)
    reduce_toggle.add_theme_color_override("font_focus_color",INK)
    reduce_toggle.add_theme_stylebox_override("focus",_focus_ring())
    reduce_toggle.set_pressed_no_signal(motion.reduced_motion)
    reduce_toggle.add_theme_icon_override("checked",preload("res://assets/art/switch-on.svg"))
    reduce_toggle.add_theme_icon_override("unchecked",preload("res://assets/art/switch-off.svg"))
    reduce_toggle.toggled.connect(_on_reduce_toggled)
    # One utility row right under the keypad, above the fold: Undo, Hint, Restart last.
    # It is always present; Undo and Hint disable when there is nothing to undo or hint.
    var actions:=HFlowContainer.new()   # one row at normal text; wraps onto a second line at Larger text (QA Z4)
    actions.add_theme_constant_override("h_separation",8)
    actions.add_theme_constant_override("v_separation",8)
    undo_button=_button("Undo",_undo)
    actions.add_child(_utility(undo_button))
    hint_button=_button("Hint",_hint)
    hint_button.accessibility_description=tr("First press shows where to look. Press again to fill in one bottom stone.")
    actions.add_child(_utility(hint_button))
    actions.add_child(_utility(_button("Restart",_restart)))
    column.add_child(actions)
    preview=_label("",16,INK_MUTED)
    column.add_child(preview)
    progress_label=_label("",16,INK_MUTED)
    column.add_child(progress_label)
    column.add_child(_label("Every upper stone is the sum of the two below it. Use the scattered printed clues to reconstruct the four bottom numbers: each 1 to 9.",16))
    key_label=_label("Carved stones are printed clues. The bottom row is yours. The rest are sums of the two below.",16,INK_MUTED)
    column.add_child(key_label)
    column.add_child(_label("There is no timer or penalty.",16,INK_MUTED))
    column.add_child(reduce_toggle)
    var navigation:=_row()
    prev_button=_button("Previous",_previous)
    next_button=_button("Next",_next)
    # A long board name is trimmed on screen; accessibility_name carries the full text.
    next_button.clip_text=true
    next_button.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
    navigation.add_child(prev_button)
    navigation.add_child(next_button)
    for item in navigation.get_children():
        _quiet(item)
    column.add_child(navigation)
    daily_button=_button("Today's board",_toggle_daily)
    daily_button.accessibility_description=tr("Plays the same board as everyone today. Does not change your progress.")
    _quiet(daily_button)
    column.add_child(daily_button)
    daily_label=_label("",16,INK_MUTED)
    column.add_child(daily_label)
    var share_button:=_button("Copy challenge",_share)
    _quiet(share_button)
    column.add_child(share_button)

func _cell(label:String,size_px:int,action:Callable)->Button:
    var item:=Button.new()
    item.text=label
    item.custom_minimum_size=Vector2(76,76)
    item.add_theme_font_size_override("font_size",size_px)
    item.accessibility_name=label
    item.add_theme_font_override("font",TITLE_FONT)
    var face:=TextureRect.new()
    face.name="face"
    face.show_behind_parent=true
    face.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
    face.mouse_filter=Control.MOUSE_FILTER_IGNORE
    item.add_child(face)
    face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    if action.is_valid():item.pressed.connect(action)
    return item

## Stones fill the width of a phone; on short or wide screens the height sets the size.
func _stone_size()->Vector2:
    var area:Vector2=get_viewport().get_visible_rect().size
    var inset:Dictionary=SafeArea.insets(get_viewport())
    area.y-=float(inset["top"])+float(inset["bottom"])
    var around:float=AROUND_PYRAMID+(90.0 if Display.large_text else 0.0)
    var high:float=clampf((area.y-around)/4.0,50.0,96.0)
    var wide:float=minf(floorf((area.x-32.0)/4.0),high*1.5)
    return Vector2(maxf(floorf(wide),64.0),floorf(high))

func _redraw_board()->void:
    _fit_stones()
    _refresh()
    Display.apply(self)

func _fit_stones()->void:
    var side:Vector2=_stone_size()
    for item in upper_cells.values():
        (item as Control).custom_minimum_size=side

func _load_level()->void:
    level=Factory.make(int(state["level"]))
    history.clear()
    solve_note=""
    selected=-1
    for child in holder.get_children():
        holder.remove_child(child)
        child.queue_free()
    grid=GridContainer.new()
    grid.columns=4
    grid.add_theme_constant_override("h_separation",3)
    grid.add_theme_constant_override("v_separation",4)
    holder.add_child(grid)
    cells.clear()
    upper_cells.clear()
    board_items.clear()
    for r in [[9],[7,8],[4,5,6],[0,1,2,3]]:
        var row:=_row()
        row.add_theme_constant_override("separation",0)
        row.alignment=BoxContainer.ALIGNMENT_CENTER
        holder.add_child(row)
        for pos in r:
            var item:Button=_cell("",26,_select.bind(pos))
            item.custom_minimum_size=_stone_size()
            if int(pos)>=4:item.disabled=true
            row.add_child(item)
            upper_cells[int(pos)]=item
            if int(pos)<4:cells.append(item)
            board_items.append(item)
    selected=Rules.blank(level).find(0)
    if selected<0:selected=0
    if board_items.is_empty():
        board_items=cells.duplicate()
    _refresh()
    motion.stagger_in(board_items)

func _select(index:int)->void:
    if index>=4 or Rules.clues(level).has(index):return
    if index>=0 and index<cells.size():motion.press(cells[index])
    selected=index
    if index>=0:_coach_event("select")
    _refresh()

func _enter(value:int)->void:
    if selected<0 or selected>=state["entries"].size():return
    _set_entry(selected,value)

func _set_entry(index:int,value:int)->bool:
    if index<0 or index>=state["entries"].size():return false
    if int(state["entries"][index])==value:return false
    var was_solved:bool=Rules.complete(level,state["entries"])
    var owner_now:Control=get_viewport().gui_get_focus_owner()
    var ring:bool=owner_now!=null and owner_now.has_focus(true)
    history.append(state["entries"].duplicate())
    if history.size()>60:history.pop_front()
    var cell:Control=cells[index] if index<cells.size() else null
    if not Progress.update(state,index,value):
        history.pop_back()
        if cell!=null:motion.shake(cell)
        return false
    if _in_daily():
        state["unlocked"]=journey_state["unlocked"]   # a daily board never unlocks journey boards
    _coach_event("enter")
    var just_solved:bool=not was_solved and Rules.complete(level,state["entries"])
    if just_solved:
        _on_solved()
    _save()
    _refresh()
    if just_solved:
        motion.pulse(plaque,0.05)   # silent: the cell pop already plays "place"
        # Focus moves to the way on; the ring shows only for keyboard players.
        onward_button.grab_focus.call_deferred(not ring)
    if cell!=null:motion.pop(cell)
    if Rules.complete(level,state["entries"]):
        _celebrate()
    return true

func _hint()->void:
    var ring:bool=hint_button.has_focus(true)   # a visible ring is for keyboard players only
    var index:int=int(state["level"])
    var hint:Dictionary=Hints.next_hint(level,state["entries"],Factory.reference_solution(index))
    var action:String=HintLog.step(_level_key(),str(state["entries"]),hint)
    if action=="reveal":
        var stone:int=int(hint["cells"][0])
        _set_entry(stone,int(hint["value"]))
        if not Rules.complete(level,state["entries"]):
            feedback.text=str(hint["reveal_text"])
            feedback.add_theme_color_override("font_color",ACCENT)
            feedback.add_theme_color_override("font_focus_color", ACCENT)
            feedback.add_theme_color_override("font_hover_pressed_color", ACCENT)
        cells[stone].grab_focus(not ring)
        return
    # The stone the hint points at becomes the chosen one, so the next digit goes there.
    if not hint["cells"].is_empty():
        selected=int(hint["cells"][0])
        _refresh()
    feedback.text=str(hint["text"])
    feedback.add_theme_color_override("font_color",ACCENT)
    feedback.add_theme_color_override("font_focus_color", ACCENT)
    feedback.add_theme_color_override("font_hover_pressed_color", ACCENT)
    Feedback.play("tap",self)
    for i in hint["area"]:
        motion.pulse(upper_cells[int(i)],0.08)
    if not hint["cells"].is_empty():
        cells[int(hint["cells"][0])].grab_focus(not ring)

func _celebrate()->void:
    # Foundation first, then the wave climbs the pyramid row by row.
    var wave:Array=cells.duplicate()
    for row in [[7,8],[4,5,6],[9]]:
        for pos in row:wave.append(upper_cells[pos])
    motion.sweep(wave,GLOW)
    _light_wave(wave)
    motion.celebrate(self,holder.get_global_rect().get_center(),[Color("#F2BE45"),ACCENT,SURFACE])

## The painted stones brighten one after another, foundation first.
func _light_wave(wave:Array)->void:
    if motion.reduced_motion or not is_inside_tree():return
    _wave=create_tween().set_parallel(true)
    for i in range(wave.size()):
        var face:TextureRect=(wave[i] as Control).get_node("face")
        _wave.tween_property(face,"self_modulate",Color(1.5,1.42,1.2),0.16).set_delay(i*0.06)
        _wave.tween_property(face,"self_modulate",Color.WHITE,0.4).set_delay(i*0.06+0.16)

func _undo()->void:
    if history.is_empty():return
    state["entries"]=history.pop_back()
    _save()
    _refresh()

func _restart()->void:
    history.clear()
    state["entries"]=Rules.blank(level)
    _save()
    _refresh()
    motion.stagger_in(board_items)

func _next()->void:
    if _in_daily() or not Progress.can_advance(state):return
    Progress.set_level(state,int(state["level"])+1)
    _save()
    _load_level()
    motion.slide_swap(holder,1)

func _onward()->void:
    var ring:bool=onward_button.has_focus(true)
    _go_onward()
    if selected>=0 and selected<cells.size() and not cells[selected].disabled:
        cells[selected].grab_focus(not ring)

func _go_onward()->void:
    if _in_daily():
        _leave_daily()
    elif Progress.can_advance(state):
        _next()
    else:
        _enter_daily()

func _previous()->void:
    if _in_daily() or int(state["level"])==0:return
    Progress.set_level(state,int(state["level"])-1)
    _save()
    _load_level()
    motion.slide_swap(holder,-1)

## "clue" for printed clues (any position), "input" for the editable bottom row,
## "sum" for calculated upper stones that are not printed.
func stone_kind(i:int)->String:
    if Rules.clues(level).has(i):return "clue"
    return "input" if i<4 else "sum"

func _refresh()->void:
    if _wave!=null and _wave.is_valid():_wave.kill()
    if _in_daily():
        heading.text=tr("Today's board · %s")%str(level["name"])
    else:
        heading.text=tr("Puzzle %d · %s")%[int(state["level"])+1,str(level["name"])]
    var filled:int=0
    for value in state["entries"]:
        if int(value)>0:filled+=1
    var all:Array=Rules.values(state["entries"])
    var known:Dictionary=Rules.clues(level)
    var checks:Dictionary={}
    var solved:bool=Rules.complete(level,state["entries"])
    for report in Rules.clue_report(level,state["entries"]):
        checks[int(report["pos"])]=report
    for i in range(10):
        var item:Button=upper_cells[i]
        var number:int=int(all[i])
        var verdict:String=str(checks[i]["state"]) if checks.has(i) else ""
        var visible:bool=true
        if i<4:
            visible=int(state["entries"][i])>0
        else:
            if i<=6:
                visible=int(state["entries"][i-4])>0 and int(state["entries"][i-3])>0
            elif i<=8:
                var a:int=i-7
                visible=int(state["entries"][a])>0 and int(state["entries"][a+1])>0 and int(state["entries"][a+2])>0
            else:
                visible=not state["entries"].has(0)
        # "=" and "≠" say match and mismatch without relying on colour.
        if verdict=="match":
            item.text="= %d"%int(known[i])
        elif verdict=="mismatch":
            item.text="≠ %d"%int(known[i])
        elif known.has(i):
            item.text=str(known[i])
        else:
            item.text=str(number) if visible else ("·" if i<4 else "?")
        item.disabled=i>=4 or known.has(i)
        if verdict=="match":
            item.accessibility_name=tr("Stone %d, %d clue, matches")%[i,int(known[i])]
        elif verdict=="mismatch":
            item.accessibility_name=tr("Stone %d, %d clue, does not match, your stones make %d")%[i,int(known[i]),int(checks[i]["computed"])]
        else:
            item.accessibility_name=(tr("Stone %d, %s clue") if known.has(i) else tr("Stone %d, %s"))%[i,item.text]
        _style_stone(item,i,i==selected and not solved,verdict=="mismatch",solved)
    progress_label.text=tr("%d of 4 bottom stones filled")%filled
    _refresh_coach()
    if selected>=0 and selected<4:
        preview.text=tr("Tap a number to fill in the selected bottom stone.")
    elif int(state["level"])==0 and not _in_daily():
        preview.text=tr("Tap a bottom stone, then a number.")
    else:
        preview.text=""
    feedback.text=Rules.status(level,state["entries"])
    if not solved:
        var mismatch:String=Rules.first_mismatch_text(level,state["entries"])
        if mismatch!="":feedback.text+=" "+mismatch
    if solved and HintLog.used(_level_key())>0:
        feedback.text+=" "+HintLog.solved_note(_level_key())
    if solved and solve_note!="":
        feedback.text+=" "+solve_note
    feedback.add_theme_color_override("font_color",SUCCESS if solved else INK)
    feedback.add_theme_color_override("font_focus_color", SUCCESS if solved else INK)
    feedback.add_theme_color_override("font_hover_pressed_color", SUCCESS if solved else INK)
    hint_button.disabled=solved
    undo_button.disabled=history.is_empty()
    next_button.disabled=_in_daily() or not Progress.can_advance(state)
    _refresh_next_label(solved)
    prev_button.disabled=_in_daily() or int(state["level"])==0
    _refresh_plaque(solved)
    _refresh_badges()
    _refresh_daily()

## Once solved, Next names the board it opens (when it is allowed); otherwise plain "Next".
func _refresh_next_label(solved:bool)->void:
    var text:String=tr("Next")
    if solved and not _in_daily() and Progress.can_advance(state):
        text=tr("Next: %s")%str(Factory.make(int(state["level"])+1)["name"])
    next_button.text=text
    next_button.accessibility_name=text
    # One way on after a win: the next puzzle, back from today's board, or today's board at the end.
    var onward:String=text
    if _in_daily():
        onward=tr("Back to my boards")
    elif next_button.disabled:
        onward=tr("Today's board")
    onward_button.text=onward
    onward_button.accessibility_name=onward
    onward_button.visible=solved
    keypad.visible=not solved

func _refresh_plaque(solved:bool)->void:
    plaque.visible=solved
    if not solved:return
    if _in_daily():
        plaque_label.text=tr("SET IN STONE  •  Today's board")
    else:
        plaque_label.text=tr("SET IN STONE  •  Board %d  •  %s")%[int(state["level"])+1,str(level["name"])]

## Records a solve once: a daily board counts toward the streak, a journey board
## toward the badges. Neither changes the other or the journey's unlocked boards.
func _on_solved()->void:
    solve_note=""
    _coach_event("solve")
    if _in_daily():
        Daily.record_solve(Daily.today())
    else:
        solve_note=Milestones.record(str(int(state["level"])),Factory.COUNT)
        if Chapters.is_last_in_chapter(int(state["level"]),Factory.COUNT):
            solve_note=(solve_note+" "+tr("Chapter complete: %s.") % Chapters.name_of(int(state["level"]))).strip_edges()

## Board content on screen that is not UI text (translators leave these as they are).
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

## Today's board: remember the journey, then play the shared daily board in a copy
## of the state. Pressing the same button again returns to the journey board.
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
    var saved:Dictionary=_saved_daily(index)
    if not saved.is_empty():state["entries"]=saved["entries"]
    _load_level()
    DailyBoard.save(Daily.today(),true,state)

## Today's saved entries for board `index`, when they pass the journey's own save
## validation (never trusted as read). Returns {} otherwise, so the board starts fresh.
func _saved_daily(index:int)->Dictionary:
    var raw:Dictionary=DailyBoard.state_for(Daily.today())
    if raw.is_empty():return {}
    raw["unlocked"]=Factory.COUNT   # validation only; the journey's unlocked is kept
    var checked:Dictionary=Progress.validated(raw)
    # validated() falls back to fresh() (unlocked 1) when the save is not valid.
    if int(checked["unlocked"])!=Factory.COUNT or int(checked["level"])!=index:return {}
    return checked

func _leave_daily()->void:
    DailyBoard.save(Daily.today(),false,state)
    state=journey_state
    journey_state={}
    _load_level()

## Advances the first-board coach on a real player action. Daily boards never move it,
## and the coach never changes the board itself.
func _coach_event(event:String)->void:
    if _in_daily() or coach.done:return
    if coach.advance(event) and coach.done:
        _finish_coach()

func _skip_coach()->void:
    coach.skip()
    _finish_coach()
    _refresh_coach()

func _finish_coach()->void:
    coach_done=true
    _save_settings()

func _refresh_coach()->void:
    coach_box.visible=not coach.done and not _in_daily()
    coach_label.text=coach.text()

## Badges earned and the next goal. On a journey board they join the chapter line above the board;
## on today's board the badge goal is the one meta line under the heading.
func _refresh_badges()->void:
    var parts:PackedStringArray=[]
    for line in [Milestones.badges_text(Factory.COUNT),Milestones.next_text(Factory.COUNT)]:
        if line!="":parts.append(line)
    var badges:String="  •  ".join(parts)
    var journey:bool=not _in_daily()
    chapter_label.visible=journey
    chapter_label.text=_join_meta([Chapters.line(int(state["level"]),Factory.COUNT),badges]) if journey else ""
    badge_label.visible=not journey
    badge_label.text=badges

## Joins the non-empty meta pieces (chapter, badges) with the header separator.
func _join_meta(parts:Array)->String:
    var kept:PackedStringArray=[]
    for part in parts:
        if str(part)!="":kept.append(str(part))
    return "  •  ".join(kept)

func _refresh_daily()->void:
    var caption:String="Back to my boards" if _in_daily() else "Today's board"
    daily_button.text=caption
    daily_button.accessibility_name=caption
    daily_label.text=Daily.status_text(Daily.today())

func _save()->void:
    var saved:Dictionary=journey_state if _in_daily() else state
    if not Progress.save(saved):push_warning(TITLE+" could not save its offline progress.")
    if _in_daily():DailyBoard.save(Daily.today(),true,state)

func _share()->void:
    var message:String=tr("%s: try puzzle %d")%[TITLE,int(state["level"])+1]
    if OS.has_feature("web"):
        var base:Variant=JavaScriptBridge.eval("window.location.origin + window.location.pathname",true)
        if typeof(base)==TYPE_STRING and str(base).begins_with("http"):
            message+="\n"+str(base)+"?level="+str(int(state["level"])+1)
    DisplayServer.clipboard_set(message)
    feedback.text="Challenge text prepared (clipboard permission may vary)."
