extends Control
## Word ladder: choose one-letter-step words from the shown cards to reach the goal.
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
const Recap=preload("res://scripts/recap.gd")
const Display=preload("res://scripts/display.gd")
const CAPTION_W:float=78.0
const CAPTION_PX:int=16
const SETTINGS_PATH:String="user://settings.json"
const TITLE:String="Word Ladder Lane" # z4: not ui
# DESIGN.md section 2: a folk-art print of a lane that climbs a green hill.
const GROUND:Color=Color("#173526")        # page below the picture
const SKY:Color=Color("#F6E8CB")           # cream sky, behind the title
const SKY_INK:Color=Color("#183626")       # title on the sky
const RAIL:Color=Color("#9A5F2C")          # ladder rails
const RUNG:Color=Color("#14301F")          # shade behind the ladder
const SIGN:Color=Color("#5B3413")          # wooden caption signs
const SURFACE:Color=Color("#FFF8E8")       # enamel tiles, cards, text on the page
const SURFACE_ALT:Color=Color("#DDE6CF")   # supporting text on the page
const INK:Color=Color("#183626")
const ACCENT:Color=Color("#EDB93F")        # mustard: a reached goal and the way on
const ACCENT_INK:Color=Color("#2A1D05")
const CHANGED:Color=Color("#B5341F")       # poppy red: the letter that changed
const SUCCESS:Color=Color("#2F7A3C")
const TEXT_DISABLED:Color=Color("#9FB39F")
const TOOL:Color=Color("#24503A")
const TITLE_FONT=preload("res://fonts/IBMPlexSerif-Bold.ttf")
const BOLD=preload("res://theme/bold.tres")
const LaneView=preload("res://scripts/lane_view.gd")
## Height kept on the first screen for everything that is not the ladder.
const AROUND_LADDER:float=505.0
const TILE_HIGH:float=62.0
const TILE_LOW:float=38.0
const CAPTION_WIDTH:float=100.0 # room for "STEP 10" at Larger text

var state:Dictionary={}
## The saved journey while today's board is open (empty otherwise). The journey is
## never written while a daily board is open, so the daily board cannot move it.
var journey_state:Dictionary={}
## Milestone line for the latest journey solve, shown with the solve message.
var solve_note:String=""
var level:Dictionary={}
var history:Array=[]
var motion:=Motion.new()
var bold:Font=BOLD
var lane:Control
var hill:Control
var tight:bool=false
## The way on after a win; it takes the place of the word cards.
var onward_button:Button
var board_box:PanelContainer
var frame_style:StyleBoxFlat
var goal_caption:Label
var shown_words:VBoxContainer
var goal_tiles:Array=[]
var ladder_rows:Array=[]
var choices:HFlowContainer
var choice_buttons:Dictionary={}
var reduce_toggle:CheckButton
var heading:Label
var chapter_label:Label
var daily_button:Button
var daily_label:Label
var status_label:Label
var guidance:Label
var help_label:Label
var next_button:Button
var prev_button:Button
var undo_button:Button
var hint_button:Button
## First-board coach: 0 = no card placed, 1 = one card placed, 2 = stuck or further along.
var coach_step:int=0
var coach_done:bool=false

func _ready()->void:
    motion.watch_buttons(self)
    state=Progress.load_saved()
    _build_ui()
    _load_settings()
    if int(state["unlocked"])>1 or int(state["level"])>0:coach_done=true   # progressed players never see the coach
    coach_step=mini(_placed_count(),2)
    _load_level()
    get_viewport().size_changed.connect(_fit_rows)
    if DailyBoard.was_open(Daily.today()):
        _enter_daily()

func _label(message:String,px:int,color:Color=SURFACE,weight_bold:bool=false)->Label:
    var item:=Label.new()
    item.text=message
    item.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
    item.add_theme_font_size_override("font_size",px)
    item.add_theme_color_override("font_color",color)
    item.add_theme_color_override("font_focus_color", color)
    item.add_theme_color_override("font_hover_pressed_color", color)
    if weight_bold:item.add_theme_font_override("font",bold)
    return item

func _style(item:Button,variant:String)->void:
    var states:Array=["normal","hover","pressed","disabled"]
    var focus:=StyleBoxFlat.new()
    focus.bg_color=Color(0,0,0,0)
    focus.set_border_width_all(3)
    focus.set_corner_radius_all(6)
    var colors:Dictionary={}
    if variant=="tile":
        var fills:Array=[SURFACE,Color("#FFFFFF"),Color("#E9DDBF"),Color("#A9BBA6")]
        for i in range(states.size()):
            var shape:=StyleBoxFlat.new()
            shape.bg_color=fills[i]
            shape.set_corner_radius_all(6)
            shape.border_color=CHANGED
            shape.border_width_bottom=0 if i==3 else 4
            shape.shadow_size=3 if i==0 else 0
            shape.shadow_color=Color(0,0,0,0.28)
            shape.shadow_offset=Vector2(0,2)
            item.add_theme_stylebox_override(states[i],shape)
        focus.border_color=ACCENT
        colors={"font_color":INK,"font_hover_color":INK,"font_pressed_color":INK,"font_disabled_color":INK,"font_focus_color":INK}
    elif variant=="primary":
        # The way on after a solve: the one mustard fill, ink label.
        for mode in states:
            var shape:=StyleBoxFlat.new()
            shape.bg_color=ACCENT.darkened(0.08) if mode=="pressed" else ACCENT
            shape.set_corner_radius_all(6)
            item.add_theme_stylebox_override(mode,shape)
        focus.border_color=SURFACE
        colors={"font_color":ACCENT_INK,"font_hover_color":ACCENT_INK,"font_pressed_color":ACCENT_INK,"font_disabled_color":ACCENT_INK,"font_focus_color":ACCENT_INK}
    elif variant=="outline":
        # Tools: green plates with an icon and a word.
        for mode in states:
            var shape:=StyleBoxFlat.new()
            shape.bg_color=Color(TOOL,0.45) if mode=="disabled" else (TOOL.lightened(0.08) if mode=="hover" else (TOOL.darkened(0.15) if mode=="pressed" else TOOL))
            shape.set_corner_radius_all(6)
            shape.content_margin_left=8
            shape.content_margin_right=8
            shape.content_margin_top=9
            shape.content_margin_bottom=6
            item.add_theme_stylebox_override(mode,shape)
        focus.border_color=ACCENT
        colors={"font_color":SURFACE,"font_hover_color":SURFACE,"font_pressed_color":SURFACE,"font_disabled_color":TEXT_DISABLED,"font_focus_color":SURFACE}
    else:
        # Quiet navigation: no fill, no border, cream text; disabled reads clearly off.
        var empty:=StyleBoxEmpty.new()
        for mode in states:
            item.add_theme_stylebox_override(mode,empty)
        focus.border_color=SURFACE
        colors={"font_color":SURFACE,"font_hover_color":SURFACE_ALT,"font_pressed_color":SURFACE,"font_disabled_color":TEXT_DISABLED,"font_focus_color":SURFACE}
    item.add_theme_stylebox_override("focus",focus)
    for mode in colors:
        item.add_theme_color_override(mode,colors[mode])

func _button(message:String,callback:Callable,variant:String="outline")->Button:
    var item:=Button.new()
    item.text=message
    item.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
    item.custom_minimum_size=Vector2(0,58)
    item.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    item.add_theme_font_size_override("font_size",19)
    item.accessibility_name=tr(message)
    _style(item,variant)
    item.pressed.connect(callback)
    return item

func _choice_button(word:String,index:int)->Button:
    var item:=_button(word,_choose.bind(index),"tile")
    item.custom_minimum_size=Vector2(89,54)   # equal cards, four to a row on a phone
    item.size_flags_horizontal=Control.SIZE_FILL
    item.add_theme_font_size_override("font_size",22)
    item.add_theme_font_override("font",TITLE_FONT)
    return item

func _row()->HBoxContainer:
    var row:=HBoxContainer.new()
    row.add_theme_constant_override("separation",8)
    return row

func _tile(letter:String,changed:bool,empty:bool)->PanelContainer:
    var tile:=PanelContainer.new()
    tile.custom_minimum_size=Vector2(40,_tile_height())
    tile.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    tile.mouse_filter=Control.MOUSE_FILTER_IGNORE
    var shape:=StyleBoxFlat.new()
    # Enamel letter plates: red with a cream line for the changed letter, a dark open slot when empty,
    # so it stays visible over the pale lane.
    shape.bg_color=CHANGED if changed else (Color(0.05,0.13,0.08,0.62) if empty else SURFACE)
    shape.set_corner_radius_all(6)
    shape.set_border_width_all(2 if (changed or empty) else 0)
    shape.border_color=SURFACE if changed else Color(SURFACE,0.85)
    if not empty:
        shape.shadow_size=3
        shape.shadow_color=Color(0,0,0,0.35)
        shape.shadow_offset=Vector2(0,2)
    tile.add_theme_stylebox_override("panel",shape)
    if not empty:
        var glyph:=_label(letter,28,SURFACE if changed else INK)
        glyph.add_theme_font_override("font",TITLE_FONT)
        glyph.add_theme_constant_override("line_spacing",0)
        glyph.autowrap_mode=TextServer.AUTOWRAP_OFF
        glyph.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
        glyph.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
        tile.add_child(glyph)
    return tile

## Width every caption column shares, so tiles line up in true columns on every
## rung. It is measured at the Larger text size too, because rows are not rebuilt
## when that setting changes; the widest caption must never clip.
func _caption_width()->float:
    var px:int=int(round(CAPTION_PX*Display.LARGE_SCALE))
    var widest:float=CAPTION_W
    for caption in [tr("START"),tr("GOAL"),tr("REACHED"),tr("STEP %d")%6]:
        widest=maxf(widest,bold.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x)
    return ceilf(widest)+14.0   # the sign's side margins and edges

## Copy of a tile's panel style with the SUCCESS border that marks the solved rung.
## The copy is private to this tile, so rebuilt rows never share the change.
func _solved_tile_style(tile:PanelContainer)->StyleBoxFlat:
    var shape:=tile.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
    shape.set_border_width_all(3)
    shape.border_color=SUCCESS
    return shape

## Adds one captioned word row to the ladder and returns its four tiles.
## The letter that differs from `previous` is drawn red; empty rows show open slots.
## Rungs share the height that is left after everything else on the first screen.
func _tile_height()->float:
    var area:float=get_viewport().get_visible_rect().size.y
    var inset:Dictionary=SafeArea.insets(get_viewport())
    area-=float(inset["top"])+float(inset["bottom"])
    var rows:int=int(level.get("moves",4))+2
    if _shows_legend():area-=60.0   # new players also get tips under the picture
    # AROUND_LADDER allows for two rows of cards; every row more or less changes the room left.
    var across:float=get_viewport().get_visible_rect().size.x
    var per_row:int=maxi(int(floorf((across-24.0)/97.0)),1)
    var card_rows:int=ceili(float((level.get("words",[]) as Array).size())/float(per_row))
    area-=62.0*float(card_rows-2)
    var room:float=floorf((area-AROUND_LADDER)/float(rows))-6.0
    # A long ladder on a short screen: less hill and closer rungs, never smaller letters.
    tight=room<TILE_LOW
    if hill!=null:hill.custom_minimum_size.y=(28.0 if card_rows>2 else 46.0) if tight else 74.0
    if shown_words!=null:shown_words.add_theme_constant_override("separation",4 if tight else 6)
    return clampf(room,TILE_LOW,TILE_HIGH)

## The line about the red letter is for new players, on their own ladders and on today's board.
func _shows_legend()->bool:
    return int(state["unlocked"])<=3

func _fit_rows()->void:
    var high:float=_tile_height()
    for row in [goal_tiles]+ladder_rows:
        for tile in row:(tile as Control).custom_minimum_size.y=high

func _word_row(caption:String,word:String,previous:String,empty:bool)->Array:
    var row:=HBoxContainer.new()
    row.add_theme_constant_override("separation",5)
    var tag:=_label(caption,CAPTION_PX,SURFACE,true)
    var plate:=StyleBoxFlat.new()
    plate.bg_color=SIGN
    plate.border_color=RAIL
    plate.set_border_width_all(1)
    plate.content_margin_top=3
    plate.content_margin_bottom=3
    plate.set_corner_radius_all(4)
    plate.content_margin_left=6
    plate.content_margin_right=6
    var sign_board:=PanelContainer.new()
    sign_board.add_theme_stylebox_override("panel",plate)
    sign_board.size_flags_vertical=Control.SIZE_SHRINK_CENTER
    sign_board.mouse_filter=Control.MOUSE_FILTER_IGNORE
    sign_board.add_child(tag)
    tag.autowrap_mode=TextServer.AUTOWRAP_OFF
    tag.clip_text=false
    sign_board.custom_minimum_size.x=_caption_width()
    tag.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
    tag.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
    row.add_child(sign_board)
    var tiles:Array=[]
    for i in range(4):
        var letter:String=word.substr(i,1) if not empty else ""
        var changed:bool=not empty and not previous.is_empty() and previous[i]!=word[i]
        var tile:=_tile(letter,changed,empty)
        row.add_child(tile)
        tiles.append(tile)
    row.accessibility_name="%s %s"%[caption,word if not empty else tr("not filled yet")]
    shown_words.add_child(row)
    # GOAL is added first and stays on top; every later rung goes right below it, so START is at the foot.
    if shown_words.get_child_count()>2:shown_words.move_child(row,1)
    return tiles

func _build_ui()->void:
    var bg:=ColorRect.new()
    bg.color=GROUND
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
    var page:=VBoxContainer.new()
    page.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    page.add_theme_constant_override("separation",0)
    scroll.add_child(page)
    # The picture: title in the cream sky, then the ladder climbing the hill to the cottage.
    var stage:=PanelContainer.new()
    var sky:=StyleBoxFlat.new()
    sky.bg_color=SKY
    stage.add_theme_stylebox_override("panel",sky)
    page.add_child(stage)
    lane=LaneView.new()
    lane.mouse_filter=Control.MOUSE_FILTER_IGNORE
    stage.add_child(lane)
    var frame_margin:=MarginContainer.new()
    for token in [["margin_left",16],["margin_right",16],["margin_top",12],["margin_bottom",22]]:
        frame_margin.add_theme_constant_override(token[0],token[1])
    stage.add_child(frame_margin)
    var scene:=VBoxContainer.new()
    scene.add_theme_constant_override("separation",2)
    frame_margin.add_child(scene)
    heading=_label("",24,SKY_INK)
    heading.add_theme_font_override("font",TITLE_FONT)
    scene.add_child(heading)
    chapter_label=_label("",16,SKY_INK)   # one meta line: chapter and badge goal
    scene.add_child(chapter_label)
    lane.above=chapter_label
    hill=Control.new()                    # room for the cottage on the crest
    hill.custom_minimum_size=Vector2(0,74)
    hill.mouse_filter=Control.MOUSE_FILTER_IGNORE
    scene.add_child(hill)
    board_box=PanelContainer.new()
    # Two wooden rails; the words are the rungs between them.
    var frame:=StyleBoxFlat.new()
    frame.bg_color=Color(RUNG,0.30)
    frame.border_color=RAIL
    frame.border_width_left=9
    frame.border_width_right=9
    frame.set_corner_radius_all(5)
    frame.content_margin_left=15
    frame.content_margin_right=15
    frame.content_margin_top=6
    frame.content_margin_bottom=6
    frame_style=frame
    board_box.add_theme_stylebox_override("panel",frame)
    scene.add_child(board_box)
    shown_words=VBoxContainer.new()
    shown_words.add_theme_constant_override("separation",6)
    shown_words.accessibility_name=tr("Ladder, from GOAL at the top down to START")
    board_box.add_child(shown_words)
    var margin:=MarginContainer.new()
    page.add_child(margin)
    margin.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    for token in [["margin_left",16],["margin_right",16],["margin_top",10],["margin_bottom",24]]:
        margin.add_theme_constant_override(token[0],token[1])
    var column:=VBoxContainer.new()
    margin.add_child(column)
    column.add_theme_constant_override("separation",10)
    guidance=_label("",16)
    column.add_child(guidance)
    # Every word card of the level, in one wrapping row; only a legal card makes a move.
    choices=HFlowContainer.new()
    choices.add_theme_constant_override("h_separation",8)
    choices.add_theme_constant_override("v_separation",8)
    choices.alignment=FlowContainer.ALIGNMENT_CENTER
    column.add_child(choices)
    onward_button=_button("Next",_onward,"primary")
    onward_button.custom_minimum_size.y=62
    onward_button.add_theme_font_override("font",bold)
    onward_button.add_theme_font_size_override("font_size",20)
    onward_button.visible=false
    column.add_child(onward_button)
    status_label=_label("",16,SURFACE,true)
    column.add_child(status_label)
    help_label=_label("Tap a word card to take the next step.",16,SURFACE_ALT)
    column.add_child(help_label)
    var commands:=HFlowContainer.new()   # one row at normal text; wraps at Larger text
    commands.add_theme_constant_override("h_separation",8)
    commands.add_theme_constant_override("v_separation",8)
    undo_button=_button("Undo",_undo)
    undo_button.icon=preload("res://assets/art/tool-undo.svg")
    commands.add_child(undo_button)
    hint_button=_button("Hint",_hint)
    hint_button.accessibility_description=tr("First press shows where to look. Press again to fill in one step.")
    hint_button.icon=preload("res://assets/art/tool-hint.svg")
    commands.add_child(hint_button)
    var restart:=_button("Restart",_restart)
    restart.icon=preload("res://assets/art/tool-restart.svg")
    commands.add_child(restart)
    for tool in commands.get_children():
        (tool as Button).autowrap_mode=TextServer.AUTOWRAP_OFF
        (tool as Button).add_theme_font_size_override("font_size",16)
        (tool as Button).icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
        (tool as Button).vertical_icon_alignment=VERTICAL_ALIGNMENT_TOP
        (tool as Button).custom_minimum_size=Vector2(104,64)
    column.add_child(commands)
    column.add_child(_label("Reach the goal word in the exact number of moves. Each new four-letter word must differ from the last by exactly one letter.",16,SURFACE_ALT))
    # One quiet text row: Previous, Next, Today's board. It wraps at Larger text or long translations.
    var nav:=HFlowContainer.new()
    nav.add_theme_constant_override("h_separation",16)
    nav.add_theme_constant_override("v_separation",8)
    nav.alignment=FlowContainer.ALIGNMENT_CENTER
    prev_button=_button("Previous",_previous,"quiet")
    next_button=_button("Next",_next,"quiet")
    daily_button=_button("Today's board",_toggle_daily,"quiet")
    daily_button.accessibility_description=tr("Plays the same board as everyone today. Does not change your progress.")
    for item in [prev_button,next_button,daily_button]:
        item.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
        item.autowrap_mode=TextServer.AUTOWRAP_OFF
        nav.add_child(item)
    column.add_child(nav)
    daily_label=_label("",16,SURFACE_ALT)
    column.add_child(daily_label)
    column.add_child(_button("Copy challenge",_share,"quiet"))
    reduce_toggle=CheckButton.new()
    reduce_toggle.text="Reduce motion"
    reduce_toggle.custom_minimum_size=Vector2(0,48)
    reduce_toggle.accessibility_name=tr("Reduce motion")
    reduce_toggle.add_theme_font_size_override("font_size",17)
    for mode in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
        reduce_toggle.add_theme_color_override(mode,SURFACE)
    reduce_toggle.add_theme_icon_override("checked",preload("res://assets/art/switch-on.svg"))
    reduce_toggle.add_theme_icon_override("unchecked",preload("res://assets/art/switch-off.svg"))
    reduce_toggle.toggled.connect(_on_reduce_toggled)
    column.add_child(reduce_toggle)

func _load_settings()->void:
    if not FileAccess.file_exists(SETTINGS_PATH):return
    var file:=FileAccess.open(SETTINGS_PATH,FileAccess.READ)
    if file==null:return
    var parser:=JSON.new()
    if parser.parse(file.get_as_text())!=OK:return
    if typeof(parser.data)!=TYPE_DICTIONARY:return
    _set_reduced_motion(bool(parser.data.get("reduced_motion",false)),false)
    coach_done=bool(parser.data.get("coach_done",false))

func _save_settings()->void:
    var file:=FileAccess.open(SETTINGS_PATH,FileAccess.WRITE)
    if file==null:
        push_warning(TITLE+" could not save display settings.")
        return
    file.store_string(JSON.stringify({"reduced_motion":motion.reduced_motion,"coach_done":coach_done}))
    file.close()

func _set_reduced_motion(on:bool,remember:bool=true)->void:
    motion.reduced_motion=on
    if reduce_toggle.button_pressed!=on:reduce_toggle.set_pressed_no_signal(on)
    if remember:_save_settings()

func _on_reduce_toggled(on:bool)->void:
    _set_reduced_motion(on,true)

func _load_level(direction:int=0)->void:
    level=Factory.make(int(state["level"]))
    history.clear()
    solve_note=""
    HintLog.reset_pending()
    _refresh()
    _stagger_board()
    if direction!=0:motion.slide_swap(board_box,direction)

func _stagger_board()->void:
    var cells:Array=goal_tiles.duplicate()
    for row in ladder_rows:cells.append_array(row)
    cells.append_array(choices.get_children())
    motion.stagger_in(cells)

func _choose(index:int)->void:
    var position:int=state["entries"].find(0)
    if position<0:return
    if not Rules.options(level,state["entries"]).has(index):
        _decline(index)
        return
    if choice_buttons.has(index):motion.press(choice_buttons[index])
    var owner_now:Control=get_viewport().gui_get_focus_owner()
    var ring:bool=owner_now!=null and owner_now.has_focus(true)
    var on_card:bool=owner_now!=null and owner_now.get_parent()==choices
    var was_solved:bool=Rules.complete(level,state["entries"])
    history.append(state["entries"].duplicate())
    if history.size()>32:history.pop_front()
    if not Progress.update(state,position,index):
        history.pop_back()
        motion.shake(board_box)
        return
    if _in_daily():state["unlocked"]=journey_state["unlocked"]   # a daily board never unlocks journey boards
    if _coach_on():
        if Rules.complete(level,state["entries"]):_finish_coach()
        else:coach_step=mini(coach_step+1,2)
    if not was_solved and Rules.complete(level,state["entries"]):_on_solved()
    _save()
    _refresh()
    if on_card or (owner_now!=null and onward_button.visible):_focus_play(ring)   # Hint keeps its own focus
    _pop_row(position)
    if Rules.complete(level,state["entries"]):_celebrate()

## A card that cannot follow the current word: no move, a calm note, and the board shakes.
func _decline(index:int)->void:
    motion.shake(board_box)
    var word:String=str(level["words"][index-1])
    if _used(index):
        status_label.text=tr("%s is already on the ladder.")%word
        status_label.visible=true
    else:
        status_label.text=tr("%s is not one letter from %s.")%[word,_current_word()]
        status_label.visible=true

func _used(index:int)->bool:
    for v in state["entries"]:
        if int(v)==index:return true
    return false

## The word the ladder has reached: the last filled step, or START.
func _current_word()->String:
    var word:String=str(level["start"])
    for v in state["entries"]:
        if int(v)==0:break
        word=str(level["words"][int(v)-1])
    return word

## Records a solve once: a daily board counts toward the streak, a journey board
## toward the badges. Neither changes the other or the journey's unlocked boards.
func _on_solved()->void:
    solve_note=""
    if _in_daily():
        Daily.record_solve(Daily.today())
    else:
        var board:int=int(state["level"])+1
        var parts:PackedStringArray=[]
        if Chapters.is_last_in_chapter(board,Factory.COUNT):
            parts.append(tr("Chapter complete: %s.")%Chapters.name_of(board))
        var badge:String=Milestones.record(str(int(state["level"])),Factory.COUNT)
        if badge!="":parts.append(badge)
        solve_note=" ".join(parts)

func _in_daily()->bool:
    return not journey_state.is_empty()

## The coach only runs on journey board 1 until it is finished.
func _coach_on()->bool:
    return not coach_done and not _in_daily() and int(state["level"])==0

func _placed_count()->int:
    var count:int=0
    for value in state["entries"]:
        if int(value)>0:count+=1
    return count

## Board 1 is solved: the coach never shows again, and the choice is saved.
func _finish_coach()->void:
    coach_done=true
    _save_settings()

## The coach line for the current step, or "" when the coach is not showing.
func _coach_line()->String:
    if not _coach_on():return ""
    if coach_step==0:return tr("First step: tap a word card. It changes one letter of START.")
    if coach_step==1:return tr("Good. Keep climbing, one letter per step, until you reach GOAL.")
    return tr("Stuck? Undo steps back one rung, and Hint shows where to look.")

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
    state=state.duplicate(true)
    var index:int=Daily.index_for(Daily.today(),Factory.COUNT)
    Progress.set_level(state,index)
    state["entries"]=_restored_entries(index)
    _load_level()
    _save()   # today's board is open: a closed app comes back to it

## Today's saved entries when they belong to this board and pass the save check.
## The probe copy only raises the daily copy's unlocked count for that check; the
## journey's unlocked count is never taken from the daily copy.
func _restored_entries(index:int)->Array:
    var saved:Dictionary=DailyBoard.state_for(Daily.today())
    if not saved.is_empty():
        var probe:Dictionary=saved.duplicate()
        probe["unlocked"]=index+1
        var checked:Dictionary=Progress.validated(probe)
        if int(checked["level"])==index:
            return (checked["entries"] as Array).duplicate()
    return Rules.blank(Factory.make(index))

func _leave_daily()->void:
    DailyBoard.save(Daily.today(),false,state)
    state=journey_state
    journey_state={}
    _load_level()

func _pop_row(position:int)->void:
    # ladder_rows[0] is START, so entry `position` lives in row position+1.
    if position+1<ladder_rows.size():
        for tile in ladder_rows[position+1]:motion.pop(tile)

func _celebrate()->void:
    var cells:Array=[]
    # The glow climbs with the player: START at the foot first, GOAL last.
    for row in ladder_rows:cells.append_array(row)
    cells.append_array(goal_tiles)
    motion.sweep(cells,ACCENT)
    motion.celebrate(self,board_box.get_global_rect().get_center(),[ACCENT,CHANGED,SURFACE])

## Hint: the first press points at a mistake or at the letter to change next;
## the second press on the same board plays one step through the normal card choice.
func _hint()->void:
    var key:=_level_key()
    var hint:Dictionary=Hints.next_hint(level,state["entries"])
    var action:String=HintLog.step(key,str(state["entries"]),hint)
    if action=="reveal":
        _choose(int(hint["value"]))
        if not Rules.complete(level,state["entries"]):
            status_label.text=str(hint["reveal_text"])
            status_label.visible=true
        return
    status_label.text=str(hint["text"])
    status_label.visible=true
    Feedback.play("tap",self)
    if not hint["cells"].is_empty():
        var row:Array=ladder_rows[int(hint["cells"][0])+1]
        for i in hint["area"]:
            motion.pulse(row[int(i)],0.08)

func _undo()->void:
    if history.is_empty():return
    state["entries"]=history.pop_back()
    if _coach_on() and coach_step==1:coach_step=2
    var focused:bool=undo_button.has_focus()
    var ring:bool=undo_button.has_focus(true)
    _save()
    _refresh()
    if focused and undo_button.disabled:_focus_play(ring)

func _restart()->void:
    history.clear()
    HintLog.reset_pending()
    state["entries"]=Rules.blank(level)
    _save()
    _refresh()
    _stagger_board()

func _next()->void:
    if _in_daily() or not Progress.can_advance(state):return
    Progress.set_level(state,int(state["level"])+1)
    _save()
    _load_level(1)

func _onward()->void:
    var ring:bool=onward_button.has_focus(true)
    if _in_daily():_leave_daily()
    elif Progress.can_advance(state):_next()
    else:_enter_daily()
    _focus_play(ring)

## Focus goes to the way on after a win, otherwise to the first card that can still be played.
## The cards are rebuilt on every move, so focus would be lost without this.
func _focus_play(ring:bool)->void:
    if onward_button.visible:
        onward_button.grab_focus(not ring)
        return
    for card in choices.get_children():
        if not (card as Button).disabled:
            (card as Button).grab_focus(not ring)
            return
    if not undo_button.disabled:undo_button.grab_focus(not ring)

func _previous()->void:
    if _in_daily() or int(state["level"])==0:return
    Progress.set_level(state,int(state["level"])-1)
    _save()
    _load_level(-1)

func _clear(node:Node)->void:
    for child in node.get_children():
        node.remove_child(child)
        child.queue_free()

func _refresh()->void:
    if _in_daily():
        heading.text=tr("Today's board · %s")%str(level["name"])
    else:
        heading.text=tr("Ladder %d · %s")%[int(state["level"])+1,str(level["name"])]
    # The coach already says this on board 1; the help line returns once the coach is done.
    help_label.visible=not _in_daily() and int(state["level"])==0 and not _coach_on()
    _refresh_badges()
    _refresh_daily()
    _clear(shown_words)
    _clear(choices)
    choice_buttons.clear()
    ladder_rows.clear()
    var solved:bool=Rules.complete(level,state["entries"])
    goal_tiles=_word_row(tr("REACHED") if solved else "GOAL",str(level["goal"]),"",false)
    goal_caption=goal_tiles[0].get_parent().get_child(0).get_child(0) as Label   # the row's caption label
    frame_style.border_color=ACCENT if solved else RAIL
    var start:String=str(level["start"])
    ladder_rows.append(_word_row("START",start,"",false))
    var filled:int=0
    var previous:String=start
    for id in range(state["entries"].size()):
        var value:int=int(state["entries"][id])
        if value>0:
            filled+=1
            var word:String=str(level["words"][value-1])
            ladder_rows.append(_word_row(tr("STEP %d")%(id+1),word,previous,false))
            previous=word
        else:
            ladder_rows.append(_word_row(tr("STEP %d")%(id+1),"",previous,true))
    if solved:
        for tile in ladder_rows[-1]:tile.add_theme_stylebox_override("panel",_solved_tile_style(tile))
    guidance.text=tr("%d of %d moves used.")%[filled,int(level["moves"])]
    if _shows_legend():guidance.text+=" "+tr("The red letter is the one that changed.")
    var coach:String=_coach_line()
    if coach!="":guidance.text+="\n"+coach
    var allowed:Array=Rules.options(level,state["entries"])
    var moves_left:bool=state["entries"].has(0)
    for i in range(level["words"].size()):
        var id:int=i+1
        var button:Button=_choice_button(str(level["words"][i]),id)
        button.disabled=not moves_left or _used(id)
        choices.add_child(button)
        choice_buttons[id]=button
    if (allowed.is_empty() or not moves_left) and not solved:
        guidance.text+="\n"+tr("No legal continuation. Undo your last choice.")
    status_label.text=Rules.status(level,state["entries"])
    var key:=_level_key()
    if solved:
        status_label.text=tr("Solved! %s")%Recap.summary(level,state["entries"])
        if HintLog.used(key)>0:status_label.text+=" "+HintLog.solved_note(key)
        if solve_note!="":status_label.text+=" "+solve_note
    hint_button.disabled=solved
    next_button.disabled=_in_daily() or not Progress.can_advance(state)
    lane.show_evening(solved)
    # One way on after a win: the next ladder, back from today's board, or today's board at the end.
    var onward:String=tr("Next")
    if _in_daily():onward=tr("Back to my boards")
    elif next_button.disabled:onward=tr("Today's board")
    onward_button.text=onward
    onward_button.accessibility_name=onward
    onward_button.visible=solved
    choices.visible=not solved
    prev_button.disabled=_in_daily() or int(state["level"])==0
    undo_button.disabled=history.is_empty()

## One muted meta line under the heading: the chapter (journey boards only), then the
## badges earned and the next goal.
    status_label.visible=not tight or status_label.text!=""   # an empty line is not worth the room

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

## Board content on screen that is not UI text: the board name and its word cards.
func localization_exempt()->Array:
    var out:Array=[]
    if level.is_empty():return out
    for item in [level.get("name",""),level.get("start",""),level.get("goal","")]+level.get("words",[]):
        if str(item)!="":out.append(str(item))
    return out

func _save()->void:
    if _in_daily() and not DailyBoard.save(Daily.today(),true,state):
        push_warning(TITLE+" could not save today's board.")
    var saved:Dictionary=journey_state if _in_daily() else state
    if not Progress.save(saved):push_warning(TITLE+" failed to save progress locally.")

func _share()->void:
    var message:String=tr("%s: can you solve ladder %d?")%[TITLE,int(state["level"])+1]
    if OS.has_feature("web"):
        var base:Variant=JavaScriptBridge.eval("window.location.origin + window.location.pathname",true)
        if typeof(base)==TYPE_STRING and str(base).begins_with("http"):
            message+="\n"+str(base)+"?level="+str(int(state["level"])+1)
    DisplayServer.clipboard_set(message)
    status_label.text=tr("Challenge text prepared where clipboard access allows.")
    status_label.visible=true

## QA/store capture only (tools/qa_shot.gd); never called during play. Shows resting
## states with motion reduced. Saves written here live under the capture's temporary HOME.
func qa_mode(mode:String)->void:
    _set_reduced_motion(true,false)
    if mode=="mid":
        _choose(int(Factory.reference_solution(0)[0]))
    elif mode=="hint":
        state["unlocked"]=maxi(int(state["unlocked"]),8)
        Progress.set_level(state,7)
        _load_level()
        _choose(int(Factory.reference_solution(7)[0]))
        _hint()
    elif mode=="solved":
        for step in Factory.reference_solution(0):
            _choose(int(step))
    elif mode=="daily":
        _enter_daily()
        var index:int=Daily.index_for(Daily.today(),Factory.COUNT)
        _choose(int(Factory.reference_solution(index)[0]))
    elif mode=="settings":
        await _settle()
        var page:=_board_scroll()
        if page!=null:page.scroll_vertical=1000000000
        return
    else:
        return
    await _scroll_to_board()

func _settle()->void:
    await get_tree().process_frame
    await get_tree().process_frame

## The page ScrollContainer that holds the board frame.
func _board_scroll()->ScrollContainer:
    var node:Node=board_box.get_parent()
    while node!=null and not (node is ScrollContainer):node=node.get_parent()
    return node as ScrollContainer

func _scroll_to_board()->void:
    await _settle()
    var scroll:=_board_scroll()
    if scroll==null:return
    scroll.scroll_vertical=int(board_box.get_global_rect().position.y-scroll.get_global_rect().position.y+scroll.scroll_vertical-8)

