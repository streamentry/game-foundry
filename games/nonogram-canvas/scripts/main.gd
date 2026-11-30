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
const SquareArt = preload("res://scripts/square_art.gd")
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
## Board tray (a card with depth) and the clue band behind row and column numbers.
const TRAY:Color=Color("#E6DCC6")
const CLUE_BAND:Color=Color("#D8CBAE")
## Disabled quiet navigation: dimmer than the enabled link, still 3:1 on paper.
const INK_DISABLED:Color=Color("#7A848D")
const GLOW:Color=Color("#F7C9A6")

var state:Dictionary={}
var level:Dictionary={}
var history:Array=[]
var cells:Array=[]
var arts:Array=[]
var grid:GridContainer
var heading:Label
var chapter_label:Label
var status_label:Label
var help_label:Label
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

func _ready()->void:
    motion.watch_buttons(self)
    state=Progress.load_saved()
    _build_ui()
    _apply_reduced_motion(_load_settings())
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
func _join_meta(parts:Array)->String:
    var kept:PackedStringArray=[]
    for part in parts:
        if str(part)!="":kept.append(str(part))
    return "  •  ".join(kept)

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
    column.add_child(_label("NONOGRAM CANVAS / PICTURE IN NUMBERS",16,INK_MUTED))
    column.add_child(_label("Let the picture appear.",28))
    column.add_child(_label("The numbers by each row and column give the lengths of its blocks of filled squares, in order. Blocks have at least one empty square between them. Mark every square filled or empty.",16))
    heading=_label("",16)
    column.add_child(heading)
    chapter_label=_label("",16,INK_MUTED)
    column.add_child(chapter_label)
    badge_label=_label("",16,INK_MUTED)
    column.add_child(badge_label)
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
    help_label=_label("Tap a square: filled → crossed empty → unknown.",16,INK_MUTED)
    column.add_child(help_label)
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

var _clue_face:Font

## Bold clue numbers: the project's system sans, emboldened (no bundled font).
func _bold_face()->Font:
    if _clue_face==null:
        var face:=FontVariation.new()
        face.base_font=load("res://theme/system_sans.tres")
        face.variation_embolden=0.6
        _clue_face=face
    return _clue_face

## A clue sits on the clue band: a subtle filled margin behind the row and column numbers, bold ink.
func _new_clue(text_value:String,px:int,font:int)->Button:
    var button:=Button.new()
    button.text=text_value
    button.disabled=true
    button.custom_minimum_size=Vector2(px,px)
    button.add_theme_font_size_override("font_size",font)
    button.add_theme_font_override("font",_bold_face())
    for mode in ["normal","hover","pressed","focus","disabled"]:
        button.add_theme_stylebox_override(mode,_frame(CLUE_BAND,CLUE_BAND,0))
    for mode in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color","font_disabled_color"]:
        button.add_theme_color_override(mode,INK)
    return button

func _load_level()->void:
    level=Factory.make(_board_index())
    history.clear()
    milestone_line=""
    for old in grid.get_children():
        grid.remove_child(old)
        old.queue_free()
    cells.clear()
    arts.clear()
    var n:int=int(level["size"])
    grid.columns=n+1
    var px:int=_cell_px(n)
    var font:int=_clue_font(n)
    grid.add_child(_new_clue("",px,font))
    for col in range(n):
        grid.add_child(_new_clue(_format_clue(level["cols"][col]),px,font))
    for row in range(n):
        grid.add_child(_new_clue(_format_clue(level["rows"][row]),px,font))
        for col in range(n):
            var id:int=row*n+col
            var item:=Button.new()
            item.custom_minimum_size=Vector2(px,px)
            item.add_theme_font_size_override("font_size",22)
            item.focus_mode=Control.FOCUS_ALL
            item.pressed.connect(_tap.bind(id))
            var art:=SquareArt.new()
            art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
            art.mouse_filter=Control.MOUSE_FILTER_IGNORE
            item.add_child(art)
            # Guides: every fifth line inside the grid only; the outer frame is not drawn.
            art.configure([row>0 and row%5==0, col<n-1 and (col+1)%5==0, row<n-1 and (row+1)%5==0, col>0 and col%5==0], Color(BORDER,0.16), INK, INK)
            arts.append(art)
            grid.add_child(item)
            cells.append(item)
    _refresh()

func _tap(index:int)->void:
    motion.press(cells[index])
    if not _set_entry(index,(int(_entries()[index])+1)%3):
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
    if not solved_before and Rules.complete(level,_entries()):
        _record_solve()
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
            status_label.add_theme_color_override("font_focus_color", ACCENT)
            status_label.add_theme_color_override("font_hover_pressed_color", ACCENT)
        (cells[cell_index] as Button).grab_focus()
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
    if daily:
        heading.text=tr("TODAY'S BOARD  •  %s")%str(level["name"])
    else:
        heading.text=tr("PUZZLE %d OF %d  •  %s")%[int(state["level"])+1,Factory.COUNT,str(level["name"])]
    var journey_board:bool=not daily
    # One muted meta line: the chapter and the badge goal on a journey board, the badge goal alone on today's board.
    chapter_label.visible=journey_board
    chapter_label.text=_join_meta([Chapters.line(int(state["level"]),Factory.COUNT),_badge_text()]) if journey_board else ""
    badge_label.visible=daily
    badge_label.text=_badge_text()
    help_label.visible=journey_board and int(state["level"])==0
    var filled:int=0
    for i in range(cells.size()):
        var item:Button=cells[i]
        var value:int=int(entries[i])
        var background:Color=SURFACE
        var foreground:Color=INK
        if value==1:
            background=INK   # a filled square is a solid ink fill; the fill is the mark
            foreground=WHITE
        if value>0:filled+=1
        item.text=""
        arts[i].show_mark(value)
        var spoken:String=[tr("unknown"),tr("filled"),tr("crossed empty")][value]
        item.accessibility_name=tr("Row %d, column %d, %s")%[
            int(i/int(level["size"]))+1,i%int(level["size"])+1,spoken]
        _style(item,background,foreground)
        # Squares carry no outline: the tray and the fills separate them.
        for mode in ["normal","hover","pressed","disabled"]:
            (item.get_theme_stylebox(mode) as StyleBoxFlat).set_border_width_all(0)
    var solved:bool=Rules.complete(level,entries)
    var squares_text:String=tr("%d of %d squares marked")%[filled,int(level["size"])*int(level["size"])]
    status_label.text=Rules.status(level,entries)
    if not solved:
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
    else:
        _quiet_style(next_button)
    daily_button.text="Back to my boards" if daily else "Today's board"
    daily_button.accessibility_name=daily_button.text
    daily_label.text=Daily.status_text(Daily.today())
    prev_button.disabled=daily or int(state["level"])==0
    next_button.disabled=daily or not Progress.can_advance(state)

func _line_done(entries:Array,index:int,vertical:bool)->bool:
    var n:int=int(level["size"])
    var seq:Array=[]
    for j in range(n):
        seq.append(int(entries[j*n+index]) if vertical else int(entries[index*n+j]))
    if seq.has(0):return false
    var clue:Array=level["cols"][index] if vertical else level["rows"][index]
    return Rules.runs(seq)==clue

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

func _load_settings()->bool:
    if not FileAccess.file_exists(SETTINGS_PATH):return false
    var file:=FileAccess.open(SETTINGS_PATH,FileAccess.READ)
    if file==null:return false
    var parser:=JSON.new()
    if parser.parse(file.get_as_text())!=OK:return false
    if typeof(parser.data)!=TYPE_DICTIONARY:return false
    var data:Dictionary=parser.data
    return bool(data.get("reduced_motion",false))

func _save_settings()->bool:
    var file:=FileAccess.open(SETTINGS_PATH,FileAccess.WRITE)
    if file==null:return false
    file.store_string(JSON.stringify({"reduced_motion":motion.reduced_motion}))
    file.close()
    return true

func _apply_reduced_motion(on:bool)->void:
    motion.reduced_motion=on
    reduce_check.set_pressed_no_signal(on)

func _set_reduced_motion(on:bool)->void:
    _apply_reduced_motion(on)
    if not _save_settings():push_warning(TITLE+" failed to save motion setting.")

func _save()->void:
    if _in_daily():DailyBoard.save(Daily.today(),true,_daily_state())
    if not Progress.save(state):push_warning(TITLE+" failed to save local progress.")

func _share()->void:
    var challenge:String=tr("%s: play puzzle %d")%[TITLE,int(state["level"])+1]
    if OS.has_feature("web"):
        var base:Variant=JavaScriptBridge.eval("window.location.origin + window.location.pathname",true)
        if typeof(base)==TYPE_STRING and str(base).begins_with("http"):
            challenge+="\n"+str(base)+"?level="+str(int(state["level"])+1)
    DisplayServer.clipboard_set(challenge)
    status_label.text="Challenge text prepared where clipboard access allows."
