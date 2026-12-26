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
const Look=preload("res://scripts/look.gd")
const I18n=preload("res://scripts/i18n.gd")
const Display=preload("res://scripts/display.gd")
const QuarryView=preload("res://scripts/quarry_view.gd")
const TouchScroll=preload("res://scripts/touch_scroll.gd")
const PlayPage=preload("res://scripts/play_page.gd")
const MenuSheet=preload("res://scripts/menu_sheet.gd")
const HelpSheet=preload("res://scripts/help_sheet.gd")
const LanguageList=preload("res://scripts/language_list.gd")
const QuarryMap=preload("res://scripts/quarry_map.gd")
const BigScreen=preload("res://scripts/big_screen.gd")
const BigProgress=preload("res://scripts/big_progress.gd")
const ReviewBridge=preload("res://scripts/foundry/review_bridge.gd")
const FONTS:Array=[preload("res://theme/body.tres"),Look.BOLD,Look.TITLE_FONT]
const INK:Color=Look.INK
const ACCENT:Color=Look.ACCENT
const SUCCESS:Color=Look.SUCCESS
## Which painting each kind of stone wears.
const STONES:Dictionary={"input":Look.STONES["plain"],"sum":Look.STONES["plain"],"clue":Look.STONES["clue"],"gold":Look.STONES["gold"]}
## The store build number. The store's review request is made at most once per release.
const RELEASE:int=10
## A finished pyramid has to rest this long, untouched, before the review request.
const REVIEW_REST_SECONDS:float=2.5
## Height kept on the first screen for everything that is not the pyramid.
const AROUND_PYRAMID:float=470.0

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
var holder:VBoxContainer
var heading:Label
var feedback:Label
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
## The date of the daily board in play: a board begun before midnight stays that day's board.
var daily_date:String=""
## The game's language: a code from i18n.gd, or "" to follow the device.
var language:String=""
## The reason behind the last hint, for the "?" sheet.
var why:String=""
var menu:Control
var board_page:Control
var help:Control
var languages:Control
var quarry_map:Control
var big:Control
var map_button:Button
var help_button:Button
var menu_button:Button
var see_map_button:Button
var language_button:Button
var review:=ReviewBridge.new()
var _review_rest:=Timer.new()
## Solve line for the latest journey solve (milestone badge), shown with the message.
var solve_note:String=""

func _ready()->void:
    motion.watch_buttons(self)
    state=Progress.load_saved()
    _load_settings()
    _apply_language()
    get_tree().quit_on_go_back=false
    review.load_state()
    _review_rest.one_shot=true
    _review_rest.wait_time=REVIEW_REST_SECONDS
    _review_rest.timeout.connect(_ask_for_review)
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
    var saved_language:Variant=parser.data.get("language","")
    language=saved_language if typeof(saved_language)==TYPE_STRING and I18n.is_known(saved_language) else ""
    # Older settings files have no coach_done key; they keep reduced_motion and show the coach.
    var saved_done:Variant=parser.data.get("coach_done",false)
    coach_done=typeof(saved_done)==TYPE_BOOL and bool(saved_done)

func _save_settings()->void:
    var file:=FileAccess.open(SETTINGS_PATH,FileAccess.WRITE)
    if file==null:
        push_warning(TITLE+" could not save its display settings.")
        return
    file.store_string(JSON.stringify({"reduced_motion":motion.reduced_motion,"coach_done":coach_done,"language":language}))
    file.close()

func set_reduced_motion(on:bool)->void:
    motion.reduced_motion=on
    if reduce_toggle!=null and reduce_toggle.button_pressed!=on:
        reduce_toggle.set_pressed_no_signal(on)
    _save_settings()

func _on_reduce_toggled(on:bool)->void:
    set_reduced_motion(on)

func _build_ui()->void:
    add_child(_review_rest)
    _backdrop(Look.SKY,0.0)
    _backdrop(Look.SHEET,0.75)   # the sheet's cream runs on behind the home indicator
    var scroll:=ScrollContainer.new()
    board_page=scroll
    scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_SHOW_NEVER  # scrolls by touch; no permanent bar
    scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
    add_child(scroll)
    scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    SafeArea.attach(scroll)
    TouchScroll.attach(scroll)
    var page:=VBoxContainer.new()
    page.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    page.size_flags_vertical=Control.SIZE_EXPAND_FILL
    page.add_theme_constant_override("separation",-26)   # the sheet overlaps the ledge, so its corners show stone
    scroll.add_child(page)
    PlayPage.stage(self,page)
    PlayPage.sheet(self,page)
    _build_menu()
    _build_overlays()

func _backdrop(color:Color,from:float)->void:
    var back:=ColorRect.new()
    back.color=color
    back.mouse_filter=Control.MOUSE_FILTER_IGNORE
    add_child(back)
    back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    back.anchor_top=from

func _build_menu()->void:
    menu=MenuSheet.attach(self)
    menu.closed.connect(func()->void:menu_button.grab_focus(true))
    menu.fill(self)

func _build_overlays()->void:
    quarry_map=QuarryMap.attach(self)
    quarry_map.closed.connect(func()->void:_back_to_board(map_button))
    quarry_map.journey_picked.connect(_pick_journey)
    quarry_map.big_picked.connect(_pick_big)
    quarry_map.daily_picked.connect(func()->void:
        quarry_map.close()
        if big.visible:big.close()
        if not _in_daily():_enter_daily())
    big=BigScreen.attach(self,motion)
    move_child(quarry_map,-1)   # the map opens over a big pyramid as well
    big.closed.connect(func()->void:_back_to_board(map_button))
    big.map_requested.connect(_open_map)
    big.help_requested.connect(_open_help.bind("big"))
    big.solved.connect(func(_board:int)->void:_round_finished())
    languages=LanguageList.attach(self)
    languages.closed.connect(func()->void:language_button.grab_focus(true))
    languages.picked.connect(set_language)
    help=HelpSheet.attach(self)
    help.closed.connect(func()->void:(big.hint_button if big.visible else help_button).grab_focus(true))
    for page in [big,quarry_map,menu,languages,help]:page.visibility_changed.connect(_layers)
    _layers()

## Only the page on top hears keys and takes focus; what lies under it cannot be changed unseen.
func _layers()->void:
    var pages:Array=[board_page,big,quarry_map,menu,languages,help]
    var top:int=0
    for i in range(1,pages.size()):
        if pages[i].visible:top=i
    for i in range(pages.size()):
        pages[i].focus_behavior_recursive=Control.FOCUS_BEHAVIOR_INHERITED if i==top else Control.FOCUS_BEHAVIOR_DISABLED

func _back_to_board(button:Button)->void:
    if not big.visible and not quarry_map.visible:button.grab_focus(true)

func _open_menu()->void:
    menu.open()

func _open_help(mode:String)->void:
    help.open(mode,big.why if mode=="big" else why)

func _open_languages()->void:
    I18n.attach_fallbacks(FONTS,true)   # every language's own name can be read
    languages.open(language)

func _open_map()->void:
    var journey:Dictionary=journey_state if _in_daily() else state
    var big_state:Dictionary=BigProgress.load_saved()
    quarry_map.open({
        "level":int(journey["level"]),"unlocked":int(journey["unlocked"]),
        "solved_top":Milestones.solved_count()>0 and Milestones._solved.has(str(Factory.COUNT-1)),"in_daily":_in_daily(),
        "daily_text":Daily.status_text(Daily.today()),
        "big_solved":big_state["solved"],"big_board":int(big_state["board"]),
        "section":"big" if big.visible else "journey"})

func _pick_journey(index:int)->void:
    quarry_map.close()
    if big.visible:big.close()
    if _in_daily():_leave_daily()
    if index!=int(state["level"]) and index<int(state["unlocked"]):
        Progress.set_level(state,index)
        _save()
        _load_level()

func _pick_big(board:int)->void:
    quarry_map.close()
    big.open(board)

## Closes whatever lies on top. False when the board itself is on top.
func go_back()->bool:
    for page in [help,languages,menu,quarry_map,big]:
        if page.visible:
            page.close()
            return true
    return false

func _notification(what:int)->void:
    if what==NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready() and not go_back():get_tree().quit()

func _apply_language()->void:
    I18n.apply(language)
    if not I18n.attach_fallbacks(FONTS):TranslationServer.set_locale("en")   # never blank text

func set_language(code:String)->void:
    language=code
    _save_settings()
    _apply_language()
    rebuild()
    menu.open()

## Builds every screen again in the current language; the board and its undo steps stay.
func rebuild()->void:
    var steps:Array=history.duplicate(true)
    var chosen:int=selected
    var big_open:bool=big.visible
    var note:String=solve_note if Rules.complete(level,state["entries"]) else ""
    remove_child(_review_rest)
    Look.clear_pages(self)
    _build_ui()
    _load_level()
    history=steps
    selected=chosen
    solve_note=note
    _refresh()
    if big_open:big.open()

## Puts the game in one state for store pictures and captures (tools/qa_shot.gd).
func qa_mode(mode:String)->void:
    load("res://scripts/qa_stage.gd").show(self,mode)

## Every finished pyramid counts, on any board. Only counts and days are kept, on the device.
func _round_finished()->void:
    review.record_completion(review.completions()+1)
    _review_rest.start()

## A tap or key means the player is busy; the request then waits for the next quiet moment.
func _input(event:InputEvent)->void:
    if event.is_pressed():_review_rest.stop()

## The store's own review prompt, only at a pause over a finished pyramid (foundry/review_gate.gd).
func _ask_for_review()->void:
    for page in [help,languages,menu,quarry_map]:
        if page.visible:return
    var finished:bool=big.is_solved() if big.visible else Rules.complete(level,state["entries"])
    if finished:review.maybe_request_review(RELEASE,true)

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
    big.restyle()
    quarry_map.restyle()
    Display.apply(self)

func _fit_stones()->void:
    var side:Vector2=_stone_size()
    for item in upper_cells.values():
        (item as Control).custom_minimum_size=side
    # Small phones: tighter keys, so that long languages still fit without scrolling.
    var small:bool=get_viewport_rect().size.y<760.0
    for key in keypad.get_children():(key as Control).custom_minimum_size.y=50.0 if small else 58.0
    onward_button.custom_minimum_size.y=56.0 if small else 64.0
    see_map_button.custom_minimum_size.y=48.0 if small else 54.0
    keypad.get_parent().add_theme_constant_override("separation",8 if small else 12)

func _load_level()->void:
    level=Factory.make(int(state["level"]))
    history.clear()
    solve_note=""
    why=""
    selected=-1
    for child in holder.get_children():
        holder.remove_child(child)
        child.queue_free()
    cells.clear()
    upper_cells.clear()
    board_items.clear()
    for r in [[9],[7,8],[4,5,6],[0,1,2,3]]:
        var row:=HBoxContainer.new()
        row.add_theme_constant_override("separation",0)
        row.alignment=BoxContainer.ALIGNMENT_CENTER
        holder.add_child(row)
        for pos in r:
            var item:Button=Look.stone(_stone_size(),26,_select.bind(pos))
            if int(pos)>=4:item.disabled=true
            row.add_child(item)
            upper_cells[int(pos)]=item
            if int(pos)<4:cells.append(item)
            board_items.append(item)
    selected=Rules.blank(level).find(0)
    if selected<0:selected=0
    _fit_stones()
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
        why=str(hint["text"])+" "+str(hint["reveal_text"])
        var stone:int=int(hint["cells"][0])
        _set_entry(stone,int(hint["value"]))
        if not Rules.complete(level,state["entries"]):
            feedback.text=str(hint["reveal_text"])
            feedback.add_theme_color_override("font_color",ACCENT)
        cells[stone].grab_focus(not ring)
        return
    # The stone the hint points at becomes the chosen one, so the next digit goes there.
    if not hint["cells"].is_empty():
        selected=int(hint["cells"][0])
        _refresh()
    # The board shows where to look; the reason in words waits behind "?".
    why=str(hint["text"])
    feedback.text=tr("Look at the lit stones. Tap Hint again to fill one in.") if str(hint["kind"])=="reveal" else str(hint["text"])
    feedback.add_theme_color_override("font_color",ACCENT)
    Feedback.play("tap",self)
    for i in hint["area"]:
        Look.light(upper_cells[int(i)],int(i)==selected)   # until the next move draws the board again
        motion.pulse(upper_cells[int(i)],0.08)
    if not hint["cells"].is_empty():
        cells[int(hint["cells"][0])].grab_focus(not ring)

func _celebrate()->void:
    # Foundation first, then the wave climbs the pyramid row by row.
    var wave:Array=cells.duplicate()
    for row in [[7,8],[4,5,6],[9]]:
        for pos in row:wave.append(upper_cells[pos])
    motion.sweep(wave,Look.GLOW)
    _light_wave(wave)
    motion.celebrate(self,holder.get_global_rect().get_center(),[Color("#F2BE45"),ACCENT,Look.SURFACE])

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
    if state["entries"]==Rules.blank(level):return
    history.append(state["entries"].duplicate())   # Undo brings the stones back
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
        heading.text=tr("Today's board")
    else:
        heading.text=tr("Puzzle %d")%(int(state["level"])+1)
    Look.fit_title(heading,get_viewport_rect().size.x-32.0-3.0*56.0)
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
            item.accessibility_name=tr("Stone %d, %d clue, matches")%[i+1,int(known[i])]
        elif verdict=="mismatch":
            item.accessibility_name=tr("Stone %d, %d clue, does not match, your stones make %d")%[i+1,int(known[i]),int(checks[i]["computed"])]
        else:
            item.accessibility_name=(tr("Stone %d, %s clue") if known.has(i) else tr("Stone %d, %s"))%[i+1,item.text]
        var kind:String=stone_kind(i)
        Look.dress(item,"gold" if solved else ("clue" if kind=="clue" else "plain"),kind=="sum" and item.text=="?",
            i==selected and not solved,verdict=="mismatch",kind=="clue")
    _refresh_coach()
    feedback.text=Rules.status(level,state["entries"])
    if not solved:
        var mismatch:String=Rules.first_mismatch_text(level,state["entries"])
        if mismatch!="":feedback.text=mismatch
    if solved and HintLog.used(_level_key())>0:
        feedback.text+=" "+HintLog.solved_note(_level_key())
    if solved and solve_note!="":
        feedback.text+=" "+solve_note
    feedback.add_theme_color_override("font_color",SUCCESS if solved else INK)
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
        text=tr("Next: %s")%_board_name(int(state["level"])+1)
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
    see_map_button.visible=solved and not _in_daily()
    keypad.visible=not solved

func _refresh_plaque(solved:bool)->void:
    plaque.visible=solved
    if not solved:return
    if _in_daily():
        plaque_label.text=tr("SET IN STONE  •  Today's board")
    else:
        var number:int=int(state["level"])+1
        plaque_label.text=tr("SET IN STONE  •  Board %d  •  %s")%[number,str(level["name"])] if _names_shown() else tr("SET IN STONE  •  Board %d")%number

## Board names are English word play, so other languages use the number instead.
func _names_shown()->bool:
    return TranslationServer.get_locale().begins_with("en")

func _board_name(index:int)->String:
    return str(Factory.make(index)["name"]) if _names_shown() else tr("Puzzle %d")%(index+1)

## Records a solve once: a daily board counts toward the streak, a journey board
## toward the badges. Neither changes the other or the journey's unlocked boards.
func _on_solved()->void:
    solve_note=""
    _round_finished()
    _coach_event("solve")
    if _in_daily():
        Daily.record_solve(daily_date)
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
        return Daily.level_key(daily_date)
    return str(int(state["level"]))

## Today's board: remember the journey, then play the shared daily board in a copy
## of the state. Pressing the same button again returns to the journey board.
func _toggle_daily()->void:
    if _in_daily():
        _leave_daily()
    else:
        _enter_daily()

func _enter_daily()->void:
    daily_date=Daily.today()
    journey_state=state.duplicate(true)
    state=state.duplicate(true)
    state.erase("parked")   # stones on other journey boards are not today's board
    var index:int=Daily.index_for(daily_date,Factory.COUNT)
    Progress.set_level(state,index)
    state.erase("parked")
    var saved:Dictionary=_saved_daily(index)
    if not saved.is_empty():state["entries"]=saved["entries"]
    _load_level()
    DailyBoard.save(daily_date,true,state)

## Today's saved entries for board `index`, when they pass the journey's own save
## validation (never trusted as read). Returns {} otherwise, so the board starts fresh.
func _saved_daily(index:int)->Dictionary:
    var raw:Dictionary=DailyBoard.state_for(daily_date)
    if raw.is_empty():return {}
    raw["unlocked"]=Factory.COUNT   # validation only; the journey's unlocked is kept
    var checked:Dictionary=Progress.validated(raw)
    # validated() falls back to fresh() (unlocked 1) when the save is not valid.
    if int(checked["unlocked"])!=Factory.COUNT or int(checked["level"])!=index:return {}
    return checked

func _leave_daily()->void:
    DailyBoard.save(daily_date,false,state)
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

## The chapter stands over a journey board; badges and the next goal are in the Menu.
func _refresh_badges()->void:
    var parts:PackedStringArray=[]
    for line in [Milestones.badges_text(Factory.COUNT),Milestones.next_text(Factory.COUNT)]:
        if line!="":parts.append(line)
    var badges:String="  •  ".join(parts)
    var journey:bool=not _in_daily()
    chapter_label.visible=journey and not plaque.visible   # the plaque says more after a win
    chapter_label.text=Chapters.line(int(state["level"]),Factory.COUNT) if journey else ""
    badge_label.visible=badges!=""
    badge_label.text=badges

func _refresh_daily()->void:
    var caption:String="Back to my boards" if _in_daily() else "Today's board"
    daily_button.text=caption
    daily_button.accessibility_name=tr(caption)
    daily_label.text=Daily.status_text(daily_date if _in_daily() else Daily.today())

func _save()->void:
    var saved:Dictionary=journey_state if _in_daily() else state
    if not Progress.save(saved):push_warning(TITLE+" could not save its offline progress.")
    if _in_daily():DailyBoard.save(daily_date,true,state)

func _share()->void:
    var message:String=tr("%s: try puzzle %d")%[TITLE,int(state["level"])+1]
    if OS.has_feature("web"):
        var base:Variant=JavaScriptBridge.eval("window.location.origin + window.location.pathname",true)
        if typeof(base)==TYPE_STRING and str(base).begins_with("http"):
            message+="\n"+str(base)+"?level="+str(int(state["level"])+1)
    DisplayServer.clipboard_set(message)
    menu.say_copied()
