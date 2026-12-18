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
const HelpSheet = preload("res://scripts/help_sheet.gd")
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
## Board tray (a card with depth) under the grid.
const TRAY:Color=Color("#E6DCC6")
const PAGE_MARGIN:int=16
const TRAY_PADDING:int=10
const CELL_MIN:int=44
const CELL_GAP:int=4
const CELL_GAP_TIGHT:int=2
## Disabled quiet navigation: dimmer than the enabled link, still 3:1 on paper.
const INK_DISABLED:Color=Color("#7A848D")
const GLOW:Color=Color("#F7C9A6")

var state:Dictionary={}
var level:Dictionary={}
var history:Array=[]
var cells:Array=[]
var grid:GridContainer
var heading:Label
var chapter_label:Label
var status_label:Label
var help_button:Button
var help_panel        # the HelpSheet control (untyped: it has its own open() and reduced_motion)
var last_why:String="" # the last hint's sentence, shown under "Why?" on the help sheet
const CLEAR:Color=Color(0,0,0,0)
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
    motion.watch_buttons(self)
    state=Progress.load_saved()
    # A journey that already unlocked board 2 was solved before the coach existed.
    coach_step=Coach.DONE if (Coach.load_done() or int(state["unlocked"])>1) else Coach.FILL
    _build_ui()
    _apply_settings(_load_settings())
    _load_level()
    get_viewport().size_changed.connect(_fit_board)
    if DailyBoard.was_open(Daily.today()):
        _daily_pressed()   # the player closed the app mid-daily: come back to it
    motion.stagger_in(cells)

func _label(value:String,px:int,color:Color=INK)->Label:
    var item:=Label.new()
    item.text=value
    item.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
    item.add_theme_font_size_override("font_size",px)
    item.add_theme_color_override("font_color",color)
    item.add_theme_color_override("font_focus_color", color)
    item.add_theme_color_override("font_hover_pressed_color", color)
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
    for mode in ["font_color","font_hover_color","font_pressed_color", "font_focus_color", "font_hover_pressed_color","font_disabled_color"]:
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

## One focus ring for every control kind: 3 px focus blue, no fill.
func _focus_ring()->StyleBoxFlat:
    var focus:=StyleBoxFlat.new()
    focus.bg_color=Color.TRANSPARENT
    focus.border_color=FOCUS
    focus.set_border_width_all(3)
    focus.set_corner_radius_all(12)
    return focus

func _frame(fill:Color,edge:Color,width:int)->StyleBoxFlat:
    var box:=StyleBoxFlat.new()
    box.bg_color=fill
    box.border_color=edge
    box.set_border_width_all(width)
    box.set_corner_radius_all(12)
    return box

## Tonal action (Undo, the one tonal control): soft fill, 1 px ink border, ink text.
func _tonal_style(item:Button)->void:
    item.add_theme_stylebox_override("normal",_frame(SOFT,INK,1))
    item.add_theme_stylebox_override("hover",_frame(SURFACE,INK,1))
    item.add_theme_stylebox_override("pressed",_frame(SOFT,INK,2))
    item.add_theme_stylebox_override("disabled",_frame(SOFT,BORDER,1))
    item.add_theme_stylebox_override("focus",_focus_ring())
    for mode in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color"]:
        item.add_theme_color_override(mode,INK)
    item.add_theme_color_override("font_disabled_color",INK_MUTED)

## Secondary actions: paper fill, 2 px ink border, ink text.
func _outline_style(item:Button)->void:
    item.add_theme_stylebox_override("normal",_frame(PAPER,INK,2))
    item.add_theme_stylebox_override("hover",_frame(SURFACE,INK,2))
    item.add_theme_stylebox_override("pressed",_frame(SOFT,INK,2))
    item.add_theme_stylebox_override("disabled",_frame(PAPER,BORDER,1))
    item.add_theme_stylebox_override("focus",_focus_ring())
    for mode in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color"]:
        item.add_theme_color_override(mode,INK)
    item.add_theme_color_override("font_disabled_color",INK_MUTED)

## Navigation and other quiet actions: no fill, no border, muted ink text (still 54 px tall).
func _quiet_style(item:Button)->void:
    for mode in ["normal","hover","pressed","disabled"]:
        item.add_theme_stylebox_override(mode,_frame(Color(0,0,0,0),Color(0,0,0,0),0))
    item.add_theme_stylebox_override("focus",_focus_ring())
    for mode in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color"]:
        item.add_theme_color_override(mode,INK_MUTED)
    item.add_theme_color_override("font_disabled_color",INK_DISABLED)

## One quiet navigation row: links shrink to their labels and share the row evenly.
func _nav_item(item:Button)->void:
    _quiet_style(item)
    item.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
    for mode in ["normal","hover","pressed","disabled"]:
        var box:StyleBoxFlat=item.get_theme_stylebox(mode)
        box.content_margin_left=12
        box.content_margin_right=12

## Join the non-empty meta pieces (chapter, badges) with the header separator.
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
    # Header: the game's name and the round "?" button. The rules live behind "?".
    var header:=HBoxContainer.new()
    header.add_theme_constant_override("separation",12)
    var title:=_label(TITLE,28)
    title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    title.size_flags_vertical=Control.SIZE_SHRINK_CENTER
    header.add_child(title)
    help_button=_help_button()
    header.add_child(help_button)
    column.add_child(header)
    heading=_label("",16)
    column.add_child(heading)
    chapter_label=_label("",16,INK_MUTED)
    column.add_child(chapter_label)
    badge_label=_label("",16,INK_MUTED)
    column.add_child(badge_label)
    column.add_child(_build_coach_card())
    # The board sits on a raised tray, so it reads as a board rather than a form.
    var tray:=PanelContainer.new()
    var tray_box:=_frame(TRAY,TRAY,0)
    tray_box.shadow_color=Color(0.0,0.0,0.0,0.14)
    tray_box.shadow_size=6
    tray_box.shadow_offset=Vector2(0.0,3.0)
    for kv in [["content_margin_left",10],["content_margin_right",10],["content_margin_top",10],["content_margin_bottom",10]]:
        tray_box.set(kv[0],kv[1])
    tray.add_theme_stylebox_override("panel",tray_box)
    column.add_child(tray)
    var center:=CenterContainer.new()
    tray.add_child(center)
    grid=GridContainer.new()
    grid.add_theme_constant_override("h_separation",4)
    grid.add_theme_constant_override("v_separation",4)
    center.add_child(grid)
    # One status line under the board: the clue count and squares marked, or a message.
    status_label=_label("",16)
    column.add_child(status_label)
    tap_mode_button=_button(TapMode.label(tap_mode),_cycle_tap_mode)
    _outline_style(tap_mode_button)
    var mode_row:=_row()
    mode_row.add_child(tap_mode_button)
    column.add_child(mode_row)
    var actions:=_row()
    undo_button=_button("Undo",_undo)
    _tonal_style(undo_button)
    actions.add_child(undo_button)
    hint_button=_button("Hint",_hint)
    hint_button.accessibility_description=tr("First press shows where to look. Press again to fill in one square.")
    actions.add_child(hint_button)
    actions.add_child(_button("Restart",_restart))
    for item in actions.get_children():
        if item!=undo_button:
            _outline_style(item)
    column.add_child(actions)
    # One quiet navigation row: Previous, Next, Today's board.
    var nav:=HFlowContainer.new()
    nav.alignment=FlowContainer.ALIGNMENT_CENTER
    nav.add_theme_constant_override("h_separation",4)
    nav.add_theme_constant_override("v_separation",4)
    column.add_child(nav)
    prev_button=_button("Previous",_previous)
    _nav_item(prev_button)
    nav.add_child(prev_button)
    next_button=_button("Next",_next)
    _nav_item(next_button)
    nav.add_child(next_button)
    daily_button=_button("Today's board",_daily_pressed)
    daily_button.accessibility_description=tr("Plays the same board as everyone today. Does not change your progress.")
    _nav_item(daily_button)
    nav.add_child(daily_button)
    daily_label=_label("",16)
    column.add_child(daily_label)
    gallery_button=_button("My pictures",_open_gallery)
    _quiet_style(gallery_button)
    column.add_child(gallery_button)
    var share_button:=_button("Copy challenge",_share)
    _quiet_style(share_button)
    column.add_child(share_button)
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
    # Added last so it covers the play screen; hidden until the "?" button opens it.
    help_panel=HelpSheet.new()
    add_child(help_panel)
    help_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    SafeArea.attach(help_panel)

## The "?" button in the header: a round outline icon button that opens the help sheet.
func _help_button()->Button:
    var item:=Button.new()
    item.text="?"
    item.accessibility_name=tr("Help")
    item.custom_minimum_size=Vector2(48,48)
    item.size_flags_vertical=Control.SIZE_SHRINK_CENTER
    item.add_theme_font_size_override("font_size",22)
    for kv in [["normal",INK,2],["hover",INK,2],["pressed",INK,2],["focus",FOCUS,3]]:
        var box:=StyleBoxFlat.new()
        box.bg_color=SOFT if kv[0]=="hover" or kv[0]=="pressed" else CLEAR
        box.border_color=kv[1]
        box.set_border_width_all(kv[2])
        box.set_corner_radius_all(24)
        item.add_theme_stylebox_override(kv[0],box)
    for mode in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
        item.add_theme_color_override(mode,INK)
    item.pressed.connect(open_help)
    return item

## Opens the help sheet with the last hint's sentence. Focus returns to the control
## that had it (or to the "?" button when nothing had focus).
func open_help()->void:
    if help_panel.visible:return
    var focus:Control=get_viewport().gui_get_focus_owner()
    help_panel.reduced_motion=motion.reduced_motion
    help_panel.open(last_why,focus if focus!=null else help_button)

func help_sheet():
    return help_panel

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

## Boards are at most 6x6. The largest cell that fits the phone width is used, capped at the
## design size (55 px up to 5x5, 48 px for 6x6) and never below the 44 px touch floor.
## On a 414 px phone this gives the same sizes as before; a 375 px phone gets smaller cells.
func _cell_px(n:int)->int:
    return clampi(_fit_px(n,_board_gap(n)),CELL_MIN,_cell_max(n))

func _cell_max(n:int)->int:
    if n<=5:return 55
    return 48

## The widest cell that fits the viewport: page margins and tray padding come off the width,
## the gaps between the n+1 columns come off next, and the rest is shared between the columns.
func _fit_px(n:int,gap:int)->int:
    var width:float=get_viewport().get_visible_rect().size.x if is_inside_tree() else 414.0
    var inner:float=width-2.0*PAGE_MARGIN-2.0*TRAY_PADDING-float(n)*float(gap)
    return int(floor(inner/float(n+1)))

## Normal gaps while every cell keeps the touch floor; tighter gaps for a 6x6 board on 375 px.
func _board_gap(n:int)->int:
    return CELL_GAP if _fit_px(n,CELL_GAP)>=CELL_MIN else CELL_GAP_TIGHT

## Re-fits the board after a size change (rotation, split view).
func _fit_board()->void:
    if grid==null or grid.columns<2:return
    var n:int=grid.columns-1
    var px:int=_cell_px(n)
    var gap:int=_board_gap(n)
    grid.add_theme_constant_override("h_separation",gap)
    grid.add_theme_constant_override("v_separation",gap)
    for item in grid.get_children():
        (item as Control).custom_minimum_size=Vector2(px,px)

## Clue text is 16 px on every board size, as required for readable clues.
func _clue_font(_n:int)->int:
    return 16

var _clue_face:Font

## Bold clue numbers: the project's system sans, emboldened (no bundled font).
func _bold_face()->Font:
    if _clue_face==null:
        var face:=FontVariation.new()
        face.base_font=load("res://theme/system_sans.tres")
        face.variation_embolden=0.6
        _clue_face=face
    return _clue_face

## A clue is a bordered surface_alt cell with bold ink numbers (no pointer response).
func _new_clue(text_value:String,px:int,font:int)->Button:
    var button:=Button.new()
    button.text=text_value
    button.disabled=true
    button.custom_minimum_size=Vector2(px,px)
    button.add_theme_font_size_override("font_size",font)
    button.add_theme_font_override("font",_bold_face())
    _style(button,SOFT,INK)
    return button

func _load_level()->void:
    level=Factory.make(_board_index())
    history.clear()
    last_why=""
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
    var gap:int=_board_gap(n)
    grid.add_theme_constant_override("h_separation",gap)
    grid.add_theme_constant_override("v_separation",gap)
    var px:int=_cell_px(n)
    var font:int=_clue_font(n)
    grid.add_child(_new_clue("",px,font))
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
    last_why=Hints.why(hint)   # worked out before a reveal changes the board, for the "?" sheet
    var action:String=HintLog.step(key,str(_entries()),hint)
    if action=="reveal":
        var cell_index:int=int(hint["cells"][0])
        _set_entry(cell_index,int(hint["value"]))
        if not Rules.complete(level,_entries()):
            status_label.text=str(hint["reveal_text"])
            status_label.add_theme_color_override("font_color",INK)
            status_label.add_theme_color_override("font_focus_color", INK)
            status_label.add_theme_color_override("font_hover_pressed_color", INK)
        (cells[cell_index] as Button).grab_focus()
        return
    status_label.text=str(hint["text"])
    status_label.add_theme_color_override("font_color",INK)
    status_label.add_theme_color_override("font_focus_color", INK)
    status_label.add_theme_color_override("font_hover_pressed_color", INK)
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
        # Squares carry no outline: the tray and the fills separate them.
        for mode in ["normal","hover","pressed","disabled"]:
            (item.get_theme_stylebox(mode) as StyleBoxFlat).set_border_width_all(0)
    _style_clues(entries)
    var squares_text:String=tr("%d of %d squares marked")%[filled,int(level["size"])*int(level["size"])]
    status_label.text=Rules.status(level,entries)
    if solved:
        status_label.text=tr("Every row and column matches. Picture revealed! You drew: %s.")%str(level["name"])
    else:
        status_label.text+="  •  "+squares_text
    if not solved:
        milestone_line=""
    var key:String=_hint_key()
    if solved and HintLog.used(key)>0:
        status_label.text+=" "+HintLog.solved_note(key)
    if solved and milestone_line!="":
        status_label.text+=" "+milestone_line
    status_label.add_theme_color_override("font_color",SUCCESS if solved else INK)
    status_label.add_theme_color_override("font_focus_color", SUCCESS if solved else INK)
    status_label.add_theme_color_override("font_hover_pressed_color", SUCCESS if solved else INK)
    undo_button.disabled=history.is_empty()
    hint_button.disabled=solved
    # After a solve, Next is the next action and takes the one primary fill; until then the board is the primary group.
    if solved and not daily and Progress.can_advance(state):
        _style(next_button,ACCENT,WHITE,true,ACCENT_HOVER,ACCENT_PRESSED)
        # The primary style replaces the nav padding; give "Next" room inside its fill.
        for mode in ["normal","hover","pressed","disabled"]:
            var box:StyleBoxFlat=next_button.get_theme_stylebox(mode)
            box.content_margin_left=20
            box.content_margin_right=20
    else:
        _nav_item(next_button)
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

## QA/store capture only (tools/qa_shot.gd); never called during play. Shows resting
## states with motion reduced. Saves written here live under the capture's temporary HOME.
func qa_mode(mode:String)->void:
    _apply_reduced_motion(true)
    coach_step=Coach.DONE
    if mode=="hint" or mode=="help":
        _hint()
        _hint()
        _hint()
        _refresh()
        if mode=="help":
            open_help()
    elif mode=="mid":
        _qa_board(QA_BOARD)
        _qa_fill(14)
    elif mode=="solved":
        _qa_board(QA_BOARD)
        _qa_fill(level["size"]*level["size"])
    elif mode=="daily":
        _daily_pressed()
        _qa_fill(8)
    _refresh()

const QA_BOARD:int=61   # "Bee", a 6x6 board with a clear picture

func _qa_board(index:int)->void:
    state["unlocked"]=maxi(int(state["unlocked"]),index+1)
    Progress.set_level(state,index)
    _load_level()

## Marks the first `count` squares as the answer has them (filled or crossed).
func _qa_fill(count:int)->void:
    var answer:Array=Factory.reference_solution(_board_index())
    for i in range(mini(count,answer.size())):
        _set_entry(i,int(answer[i]))
