extends Control
## Word Square Studio: arrange the shown words so each column reads as its
## row. Squares are 3x3 or 4x4; some levels show a card that is not needed.
## Rules, saves and solutions are unchanged in meaning; this file adds the
## letter-tile board for each size, theme and motion hooks.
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
const HelpSheet=preload("res://scripts/help_sheet.gd")
const MODE:String="square"
const TITLE:String="Word Square Studio" # z4: not ui
const SETTINGS_PATH:String="user://settings.json"
# Palette taken from the app icon: royal purple field, cream tiles, gold diagonal.
const BG:Color=Color("#3B1D6B")
const SURFACE:Color=Color("#2A1252")
const SURFACE_ALT:Color=Color("#4E2A86")
const INK:Color=Color("#FBF5E6")
const INK_MUTED:Color=Color("#DCCFF0")
const TILE:Color=Color("#FBF5E6")
const TILE_EDGE:Color=Color("#D9CFB8")
const TILE_INK:Color=Color("#2E1656")
const ACCENT:Color=Color("#ECB84C")
const ACCENT_HOVER:Color=Color("#F4C863")
const ACCENT_PRESSED:Color=Color("#D39B33")
const ACCENT_INK:Color=Color("#2E1656")
const SUCCESS:Color=Color("#A8E6B8")
const FOCUS:Color=Color("#FFE08A")
const WELL:Color=Color("#CDBFA0") # empty cell: cream, sunk into the board plate
const WELL_SHADE:Color=Color("#5E4A2A") # top inner lip of a sunk well
const ACTIVE:Color=Color("#FFE08A") # ring around the row being filled next
const TEXT_DISABLED:Color=Color("#917EA2") # ink at 45 % over bg; disabled text and outline only
const BOARD_PLATE:Color=Color("#2A1252") # the tray the wells are cut into
# Most cards any level shows (4x4 with two decoys).
const MAX_CARDS:int=6

var state:Dictionary={}
## The saved journey while today's board is open (empty otherwise). The journey is
## never written while a daily board is open, so the daily board cannot move it.
var journey_state:Dictionary={}
var daily_index:int=-1
## Milestone line for the latest journey solve, shown with the solve message.
var solve_note:String=""
var level:Dictionary={}
var history:Array=[]
var motion:=Motion.new()
var reduced_motion:bool=false
var board_grid:GridContainer
var tiles:Array=[]
var tile_labels:Array=[]
var choice_buttons:Array=[]
var choices:GridContainer
var intro:Label
var heading:Label
var chapter_label:Label
var help_label:Label
var daily_button:Button
var daily_label:Label
var status_label:Label
var guidance:Label
var next_button:Button
var prev_button:Button
var undo_button:Button
var hint_button:Button
var motion_toggle:CheckButton
## Help sheet ("?" in the header): rules, key of marks, and Why? for the last hint.
var help_button:Button
var help_sheet:Control
var help_close:Button
var why_button:Button
var why_label:Label
## The last hint's reason, the board it was given for, and the row tiles it points at.
var hint_text:String=""
var hint_key:String=""
var hint_area:Array=[]

## 3x3 keeps 104 px tiles; 4x4 uses 82 px (4 * 82 + 3 * 10 + 2 * 8 = 374 px, the content width at 414 px).
## These are the ceilings; narrower phones shrink the tiles (see _tile_px).
static func tile_px(size:int)->int:
    return 104 if size<=3 else 82

## Letter size: 60 px on 3x3, 44 px on 4x4. Never below 16 px.
static func tile_font(size:int)->int:
    return 60 if size<=3 else 44

## Page margins (20 + 20), tray padding (8 + 8) and the gap between tiles (10).
const PAGE_INSET:int=40
const TRAY_INSET:int=16
const TILE_GAP:int=10
## Smallest tile that keeps a touch target at 44 px.
const TILE_MIN:int=44
## Square size of the board on the current size, set by _build_board.
var board_size:int=0

## Tile side for this viewport: fills the width left after margins, tray and gaps,
## clamped between the touch floor and the ceiling (414 px phones are unchanged).
func _tile_px(size:int)->int:
    var width:float=get_viewport().get_visible_rect().size.x if is_inside_tree() else 414.0
    var fit:int=int(floor((width-PAGE_INSET-TRAY_INSET-(size-1)*TILE_GAP)/float(size)))
    return clampi(fit,TILE_MIN,tile_px(size))

## Letter size scaled with the tile, never below the 16 px floor.
func _tile_font(size:int,px:int)->int:
    return maxi(16,int(round(float(tile_font(size))*px/float(tile_px(size)))))

func _ready()->void:
    motion.watch_buttons(self)
    motion.owner=self
    reduced_motion=_load_reduced_motion()
    motion.reduced_motion=reduced_motion
    state=Progress.load_saved()
    _build_ui()
    get_viewport().size_changed.connect(_fit_board)
    _load_level(0)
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

func _button_box(fill:Color,edge:Color)->StyleBoxFlat:
    var shape:=StyleBoxFlat.new()
    shape.bg_color=fill
    shape.set_corner_radius_all(14)
    shape.set_border_width_all(1)
    shape.border_color=edge
    shape.shadow_size=4
    shape.shadow_color=Color(0,0,0,0.3)
    shape.shadow_offset=Vector2(0,2)
    return shape

func _style(item:Button,primary:bool=false)->void:
    var edge:=ACCENT_PRESSED if primary else INK_MUTED
    item.add_theme_stylebox_override("normal",_button_box(ACCENT if primary else SURFACE_ALT,edge))
    item.add_theme_stylebox_override("hover",_button_box(ACCENT_HOVER if primary else Color("#5E36A0"),edge))
    item.add_theme_stylebox_override("pressed",_button_box(ACCENT_PRESSED if primary else SURFACE,edge))
    item.add_theme_stylebox_override("disabled",_button_box(SURFACE,Color("#6F5A9A")))
    var focus:=StyleBoxFlat.new()
    focus.bg_color=Color.TRANSPARENT
    focus.border_color=FOCUS
    focus.set_border_width_all(3)
    focus.set_corner_radius_all(14)
    item.add_theme_stylebox_override("focus",focus)
    var ink:=ACCENT_INK if primary else INK
    for mode in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
        item.add_theme_color_override(mode,ink)
    item.add_theme_color_override("font_disabled_color",INK_MUTED)

func _button(message:String,callback:Callable,primary:bool=false)->Button:
    var item:=Button.new()
    item.text=message
    item.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
    item.custom_minimum_size=Vector2(0,58)
    item.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    item.add_theme_font_size_override("font_size",19)
    item.accessibility_name=tr(message)
    _style(item,primary)
    if callback.is_valid():
        item.pressed.connect(callback)
    return item

## Undo: the one tonal action, a soft surface_alt fill with a 1 px ink edge and ink text.
func _tonal(item:Button)->void:
    item.add_theme_stylebox_override("normal",_tonal_box(SURFACE_ALT,INK))
    item.add_theme_stylebox_override("hover",_tonal_box(Color("#5E36A0"),INK))
    item.add_theme_stylebox_override("pressed",_tonal_box(SURFACE,INK))
    item.add_theme_stylebox_override("disabled",_tonal_box(SURFACE,TEXT_DISABLED))
    _set_ink(item,INK)

func _tonal_box(fill:Color,edge:Color)->StyleBoxFlat:
    var box:=StyleBoxFlat.new()
    box.bg_color=fill
    box.border_color=edge
    box.set_border_width_all(1)
    box.set_corner_radius_all(14)
    return box

## Secondary row (Hint, Restart): transparent, 2 px ink outline.
func _outline(item:Button)->void:
    for mode in ["normal","pressed"]:
        item.add_theme_stylebox_override(mode,_ring_box(INK))
    item.add_theme_stylebox_override("hover",_ring_box(ACCENT))
    item.add_theme_stylebox_override("disabled",_ring_box(TEXT_DISABLED))
    _set_ink(item,INK)

## Text navigation (Previous, Next, Today's board, Copy challenge): no fill, no border.
func _quiet(item:Button)->void:
    for mode in ["normal","pressed","disabled","hover"]:
        item.add_theme_stylebox_override(mode,StyleBoxEmpty.new())
    _set_ink(item,INK)
    item.add_theme_color_override("font_hover_color",ACCENT)

func _set_ink(item:Button,ink:Color)->void:
    for mode in ["font_color","font_pressed_color","font_focus_color"]:
        item.add_theme_color_override(mode,ink)
    item.add_theme_color_override("font_disabled_color",TEXT_DISABLED)

func _ring_box(edge:Color)->StyleBoxFlat:
    var box:=StyleBoxFlat.new()
    box.bg_color=Color(0,0,0,0)
    box.border_color=edge
    box.set_border_width_all(2)
    box.set_corner_radius_all(14)
    return box

func _row()->HBoxContainer:
    var row:=HBoxContainer.new()
    row.add_theme_constant_override("separation",8)
    return row

func _build_ui()->void:
    var bg:=ColorRect.new()
    bg.color=BG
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
    for token in [["margin_left",20],["margin_right",20],["margin_top",24],["margin_bottom",24]]:
        margin.add_theme_constant_override(token[0],token[1])
    var column:=VBoxContainer.new()
    margin.add_child(column)
    column.add_theme_constant_override("separation",13)
    var header:=_row()
    var kicker:=_label("WORD SQUARE STUDIO / VERTICAL MEETS HORIZONTAL",16,ACCENT)
    kicker.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    header.add_child(kicker)
    help_button=_help_button()
    header.add_child(help_button)
    column.add_child(header)
    column.add_child(_label("Make every letter agree.",28))
    heading=_label("",16)
    column.add_child(heading)
    chapter_label=_label("",16,INK_MUTED)   # one muted meta line: chapter and badge goal
    column.add_child(chapter_label)
    board_grid=GridContainer.new()
    board_grid.add_theme_constant_override("h_separation",10)
    board_grid.add_theme_constant_override("v_separation",10)
    var board_center:=CenterContainer.new()
    column.add_child(board_center)
    # The grid sits in a dark tray; the empty wells are cut into it.
    var plate:=PanelContainer.new()
    var tray:=StyleBoxFlat.new()
    tray.bg_color=BOARD_PLATE
    tray.set_corner_radius_all(20)
    tray.shadow_size=8
    tray.shadow_color=Color(0,0,0,0.35)
    tray.shadow_offset=Vector2(0,4)
    tray.set_content_margin_all(8)
    plate.add_theme_stylebox_override("panel",tray)
    board_center.add_child(plate)
    plate.add_child(board_grid)
    guidance=_label("",16,INK_MUTED)
    column.add_child(guidance)
    choices=GridContainer.new()
    choices.columns=2
    choices.add_theme_constant_override("h_separation",10)
    choices.add_theme_constant_override("v_separation",10)
    column.add_child(choices)
    for i in MAX_CARDS:
        var card:=_button("",Callable(),true)
        card.pressed.connect(_choose.bind(i+1,card))
        choices.add_child(card)
        choice_buttons.append(card)
    status_label=_label("",16)
    column.add_child(status_label)
    help_label=_label("",16,INK_MUTED)   # one moment line on board 1; the full rules live in the "?" sheet
    column.add_child(help_label)
    var commands:=_row()
    undo_button=_button("Undo",_undo)
    _tonal(undo_button)
    commands.add_child(undo_button)
    hint_button=_button("Hint",_hint)
    _outline(hint_button)
    hint_button.accessibility_description=tr("First press shows where to look. Press again to fill in one row.")
    commands.add_child(hint_button)
    var restart_button:=_button("Restart",_restart)
    _outline(restart_button)
    commands.add_child(restart_button)
    column.add_child(commands)
    # Wraps onto a second line instead of overflowing when the three labels grow (QA Z4).
    var nav:=HFlowContainer.new()
    nav.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    nav.add_theme_constant_override("h_separation",8)
    nav.add_theme_constant_override("v_separation",8)
    prev_button=_button("Previous",_previous)
    _quiet(prev_button)
    next_button=_button("Next",_next)
    _quiet(next_button)
    daily_button=_button("Today's board",_toggle_daily)
    _quiet(daily_button)
    daily_button.accessibility_description=tr("Plays the same board as everyone today. Does not change your progress.")
    nav.add_child(prev_button)
    nav.add_child(next_button)
    nav.add_child(daily_button)
    column.add_child(nav)
    daily_label=_label("",16,INK_MUTED)
    column.add_child(daily_label)
    motion_toggle=CheckButton.new()
    motion_toggle.text="Reduce motion"
    motion_toggle.accessibility_name=tr("Reduce motion")
    motion_toggle.button_pressed=reduced_motion
    motion_toggle.add_theme_font_size_override("font_size",17)
    motion_toggle.add_theme_color_override("font_color",INK)
    motion_toggle.add_theme_color_override("font_focus_color", INK)
    motion_toggle.add_theme_color_override("font_hover_pressed_color", INK)
    motion_toggle.toggled.connect(_set_reduced_motion)
    column.add_child(motion_toggle)
    var share_button:=_button("Copy challenge",_share)
    _quiet(share_button)
    column.add_child(share_button)
    var sheet:=HelpSheet.build(_show_why,_close_help)
    help_sheet=sheet["root"]
    intro=sheet["intro"]
    why_label=sheet["why"]
    why_button=sheet["why_button"]
    help_close=sheet["close_button"]
    add_child(help_sheet)

## The "?" button: same place and size on every play screen, 58 px, named "Help".
func _help_button()->Button:
    var item:=Button.new()
    item.text="?"
    item.custom_minimum_size=Vector2(58,58)
    item.add_theme_font_size_override("font_size",24)
    item.accessibility_name=tr("Help")
    item.accessibility_description=tr("Opens the rules, a key to the marks, and Why? for the last hint.")
    item.pressed.connect(_open_help)
    _outline(item)
    return item

func _open_help()->void:
    why_label.text=""
    help_sheet.visible=true
    help_close.grab_focus()

## Closes the sheet and gives focus back to the "?" button it came from.
func _close_help()->void:
    if help_sheet==null or not help_sheet.visible:return
    help_sheet.visible=false
    help_button.grab_focus()

func _unhandled_input(event:InputEvent)->void:
    if help_sheet!=null and help_sheet.visible and event.is_action_pressed("ui_cancel"):
        _close_help()
        get_viewport().set_input_as_handled()

## Why? explains the last hint in one sentence, but only while the board is still the
## one that hint was given for; any move makes it stale and asks for a new hint.
func _show_why()->void:
    if hint_text=="":
        why_label.text=tr("Press Hint first. Why? then explains that hint.")
        return
    if hint_key!=_board_key():
        why_label.text=tr("Press Hint for a new explanation.")
        return
    why_label.text=hint_text
    for i in hint_area:
        if int(i)<tiles.size():motion.pulse(tiles[int(i)],0.08)

func _board_key()->String:
    return _level_key()+"|"+str(state["entries"])

func _remember_hint(hint:Dictionary)->void:
    hint_text=str(hint.get("why",hint["text"]))
    hint_area=hint["area"]
    hint_key=_board_key()

## Rebuilds the tile grid for the square size of the current level.
func _build_board(size:int)->void:
    for child in board_grid.get_children():
        board_grid.remove_child(child)
        child.queue_free()
    tiles.clear()
    tile_labels.clear()
    board_grid.columns=size
    board_size=size
    var px:int=_tile_px(size)
    for _k in size*size:
        var tile:=Panel.new()
        tile.custom_minimum_size=Vector2(px,px)
        tile.mouse_filter=Control.MOUSE_FILTER_IGNORE
        var letter:=Label.new()
        letter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        letter.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
        letter.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
        letter.add_theme_font_size_override("font_size",_tile_font(size,px))
        letter.add_theme_color_override("font_color",TILE_INK)
        letter.add_theme_color_override("font_focus_color", TILE_INK)
        letter.add_theme_color_override("font_hover_pressed_color", TILE_INK)
        letter.mouse_filter=Control.MOUSE_FILTER_IGNORE
        tile.add_child(letter)
        board_grid.add_child(tile)
        tiles.append(tile)
        tile_labels.append(letter)

## Re-fits the tiles and letters after the viewport changes size (rotation, split view).
func _fit_board()->void:
    if board_size==0:
        return
    var px:int=_tile_px(board_size)
    var font:int=_tile_font(board_size,px)
    for tile in tiles:
        (tile as Control).custom_minimum_size=Vector2(px,px)
    for letter in tile_labels:
        (letter as Label).add_theme_font_size_override("font_size",font)

func _load_level(direction:int=0)->void:
    level=Factory.make(int(state["level"]))
    history.clear()
    solve_note=""
    _build_board(int(level["size"]))
    _refresh()
    if direction==0:
        motion.stagger_in(tiles)
    else:
        motion.slide_swap(board_grid,direction)

func _choose(index:int,source:Control=null)->void:
    var size:int=int(level["size"])
    var position:int=state["entries"].find(0)
    if position<0 or not Rules.options(level,state["entries"]).has(index):return
    var was_solved:bool=Rules.complete(level,state["entries"])
    history.append(state["entries"].duplicate())
    if history.size()>32:history.pop_front()
    if not Progress.update(state,position,index):
        history.pop_back()
        motion.shake(board_grid)
        return
    if _in_daily():
        state["unlocked"]=journey_state["unlocked"]   # a daily board never unlocks journey boards
    if not was_solved and Rules.complete(level,state["entries"]):
        _on_solved()
    if source!=null:
        motion.press(source)
    for c in size:
        motion.pop(tiles[position*size+c])
    _save()
    if Rules.complete(level,state["entries"]):
        motion.sweep(tiles,ACCENT)
        motion.celebrate(self,board_grid.get_global_rect().get_center(),[ACCENT,SUCCESS,TILE])
    _refresh()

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

## First press nudges (highlights a row, or names a wrong one); second press fills in
## one row through _choose, so Undo, saving and the solve celebration still apply.
func _hint()->void:
    var index:int=int(state["level"])
    var hint:Dictionary=Hints.next_hint(level,state["entries"],Factory.reference_solution(index))
    var action:String=HintLog.step(_level_key(),str(state["entries"]),hint)
    _remember_hint(hint)
    if action=="reveal":
        _choose(int(hint["value"]))
        _remember_hint(hint) # the reason still explains the row just filled
        if not Rules.complete(level,state["entries"]):
            status_label.text=str(hint["reveal_text"])
            status_label.add_theme_color_override("font_color",ACCENT)
            status_label.add_theme_color_override("font_focus_color", ACCENT)
            status_label.add_theme_color_override("font_hover_pressed_color", ACCENT)
        if not undo_button.disabled:undo_button.grab_focus()
        return
    status_label.text=str(hint["text"])
    status_label.add_theme_color_override("font_color",ACCENT)
    status_label.add_theme_color_override("font_focus_color", ACCENT)
    status_label.add_theme_color_override("font_hover_pressed_color", ACCENT)
    Feedback.play("tap",self)
    for i in hint["area"]:
        motion.pulse(tiles[int(i)],0.08)
    if action=="mistake" and not undo_button.disabled:undo_button.grab_focus()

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
    motion.stagger_in(tiles)

func _next()->void:
    if _in_daily() or not Progress.can_advance(state):return
    Progress.set_level(state,int(state["level"])+1)
    _save()
    _load_level(1)

func _previous()->void:
    if _in_daily() or int(state["level"])==0:return
    Progress.set_level(state,int(state["level"])-1)
    _save()
    _load_level(-1)

func _refresh()->void:
    var size:int=int(level["size"])
    var cards:int=level["words"].size()
    var extra:String=" "+tr("Some cards are not needed.") if cards>size else ""
    intro.text=tr("Arrange %d different %d-letter words from top row to bottom. Every column, read downward, must spell the same word as its row.%s")%[size,size,extra]
    if _in_daily():
        heading.text=tr("TODAY'S BOARD  •  %s")%str(level["name"])
    else:
        heading.text=tr("CHALLENGE %d OF %d  •  %s")%[int(state["level"])+1,Factory.COUNT,str(level["name"])]
    help_label.text=tr("Tap a card to fill the next row.")
    help_label.visible=not _in_daily() and int(state["level"])==0
    _refresh_badges()
    _refresh_daily()
    var filled:int=0
    var next_row:int=state["entries"].find(0)
    for id in size:
        if int(state["entries"][id])>0:filled+=1
    guidance.text=tr("%d of %d rows placed.")%[filled,size]
    var solved:bool=Rules.complete(level,state["entries"])
    for r in size:
        var value:int=int(state["entries"][r])
        var word:String=""
        if value>0:word=str(level["words"][value-1])
        var active:bool=not solved and r==next_row
        for c in size:
            var k:int=r*size+c
            var letter:String=word.substr(c,1)
            tile_labels[k].text=letter
            tiles[k].accessibility_name=tr("Row %d, column %d: %s")%[r+1,c+1,letter if letter!="" else tr("empty")]
            _set_tile(tiles[k],value>0,solved and r==c,active)
    var allowed:Array=Rules.options(level,state["entries"])
    for i in choice_buttons.size():
        var card:Button=choice_buttons[i]
        var in_play:bool=i<cards
        card.visible=in_play and allowed.has(i+1)
        card.text=""
        if in_play:card.text=str(level["words"][i])
        card.accessibility_name=card.text
    if allowed.is_empty() and not solved:
        guidance.text+="\n"+tr("No legal continuation. Undo your last choice.")
    status_label.text=Rules.status(level,state["entries"])
    if solved and HintLog.used(_level_key())>0:
        status_label.text+=" "+HintLog.solved_note(_level_key())
    if solved and solve_note!="":
        status_label.text+=" "+solve_note
    hint_button.disabled=solved
    next_button.disabled=_in_daily() or not Progress.can_advance(state)
    prev_button.disabled=_in_daily() or int(state["level"])==0
    undo_button.disabled=history.is_empty()

## Badges earned and the next goal, joined on one line under the heading.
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

## Three cell states, each with a shape as well as a colour:
## - filled: a raised cream tile with a shadow and its letter;
## - empty: a cream well sunk into the tray (dark top lip, light bottom lip), no letter;
## - the row to fill next: a thick gold ring around its wells;
## - solved diagonal: gold fill with a thicker outline.
func _set_tile(tile:Control,filled:bool,gold:bool,active:bool=false)->void:
    var box:=StyleBoxFlat.new()
    box.set_corner_radius_all(14)
    if filled:
        box.set_border_width_all(4 if gold else 2)
        box.bg_color=ACCENT if gold else TILE
        box.border_color=ACCENT_PRESSED if gold else TILE_EDGE
        box.shadow_size=6
        box.shadow_color=Color(0,0,0,0.3)
        box.shadow_offset=Vector2(0,3)
    else:
        box.bg_color=WELL
        # A heavier top lip reads as sunk; the active row gets a thick gold ring instead.
        box.set_border_width_all(2)
        box.border_width_top=4
        box.border_color=ACTIVE if active else WELL_SHADE
        if active:
            box.set_border_width_all(4)
    tile.add_theme_stylebox_override("panel",box)

func _set_reduced_motion(on:bool)->void:
    reduced_motion=on
    motion.reduced_motion=on
    if motion_toggle!=null:
        motion_toggle.set_pressed_no_signal(on)
    _save_reduced_motion()

func _load_reduced_motion()->bool:
    if not FileAccess.file_exists(SETTINGS_PATH):return false
    var file:=FileAccess.open(SETTINGS_PATH,FileAccess.READ)
    if file==null:return false
    var parser:=JSON.new()
    if parser.parse(file.get_as_text())!=OK or typeof(parser.data)!=TYPE_DICTIONARY:return false
    var value:Variant=parser.data.get("reduced_motion",false)
    return typeof(value)==TYPE_BOOL and value==true

func _save_reduced_motion()->void:
    var file:=FileAccess.open(SETTINGS_PATH,FileAccess.WRITE)
    if file==null:
        push_warning(TITLE+" could not save the motion setting.")
        return
    file.store_string(JSON.stringify({"reduced_motion":reduced_motion}))
    file.close()

## Board content on screen that is not UI text: the board name and its word cards.
func localization_exempt()->Array:
    var out:Array=[]
    if level.is_empty():return out
    out.append(str(level.get("name","")))
    for word in level.get("words",[]):
        out.append(str(word))
    return out.filter(func(item:String)->bool: return item!="")

func _save()->void:
    var saved:Dictionary=journey_state if _in_daily() else state
    if not Progress.save(saved):push_warning(TITLE+" failed to save progress locally.")
    if _in_daily():
        DailyBoard.save(Daily.today(),true,state)

func _share()->void:
    var message:String=tr("%s: can you solve challenge %d?")%[TITLE,int(state["level"])+1]
    if OS.has_feature("web"):
        var base:Variant=JavaScriptBridge.eval("window.location.origin + window.location.pathname",true)
        if typeof(base)==TYPE_STRING and str(base).begins_with("http"):
            message+="\n"+str(base)+"?level="+str(int(state["level"])+1)
    DisplayServer.clipboard_set(message)
    status_label.text="Challenge text prepared where clipboard access allows."
