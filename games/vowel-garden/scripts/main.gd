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
const Entry=preload("res://scripts/entry.gd")
const GardenBed=preload("res://scripts/garden_bed.gd")
const TITLE:String="Vowel Garden"
const SETTINGS_PATH:String="user://settings.json"
const BG:Color=Color("#2A6446")
const SURFACE:Color=Color("#FBF3DF")
const SURFACE_ALT:Color=Color("#1E4D35")
const INK:Color=Color("#1A4329")
const INK_MUTED:Color=Color("#CBE2CC")
const ACCENT:Color=Color("#E9B449")
const SUCCESS:Color=Color("#2F7A4E")
const ERROR:Color=Color("#9B2F22")
const FOCUS:Color=Color("#FFE08A")
const TONAL:Color=Color("#D9EBD6")
const GLOW:Color=Color(1.3,1.18,0.7)
const COLUMN_W:int=382
const PAGE_MARGIN:int=16
const TILE_MAX:int=50
const TILE_MIN:int=44
const TILE_GAP:int=3
## Only for a word that cannot fit one line at TILE_MIN: smaller tiles, tighter gaps, never wrapped.
const TILE_MIN_TIGHT:int=41
const TILE_GAP_TIGHT:int=1

var state:Dictionary={}
var level:Dictionary={}
var history:Array=[]
var selected:int=-1
var cells:Array=[]
var word_marks:Array=[]
var board_px:float=-1.0
var scroll:ScrollContainer
var tile_gap:int=TILE_GAP
var cell_word_index:Array=[]
var grid:HFlowContainer
var tiles_by_char:Array=[]
var holder:VBoxContainer
var heading:Label
var chapter_label:Label
var garden:Control
var milestone_label:Label
var daily_button:Button
var daily_label:Label
var daily_mode:bool=false
var journey:Dictionary={}
var daily_state:Dictionary={}
var feedback:Label
var progress_label:Label
var preview:Label
var next_button:Button
var prev_button:Button
var undo_button:Button
var hint_button:Button
var reduce_toggle:CheckButton
var motion:=Motion.new()

func _ready()->void:
    motion.watch_buttons(self)
    state=Progress.load_saved()
    motion.owner=self
    motion.reduced_motion=_load_reduced_motion()
    _build_ui()
    _load_level()
    get_viewport().size_changed.connect(_on_viewport_resized)
    if DailyBoard.was_open(Daily.today()):
        _enter_daily()

func _label(value:String,px:int,color:Color=SURFACE)->Label:
    var item:=Label.new()
    item.text=value
    item.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
    item.add_theme_font_size_override("font_size",px)
    item.add_theme_color_override("font_color",color)
    return item

func _style(item:Button,background:Color,color:Color,focused:bool=false,edge:Color=Color("#4F8A66"),edge_px:int=1)->void:
    var shape:=StyleBoxFlat.new()
    shape.bg_color=background
    shape.border_color=INK if focused else edge
    shape.set_border_width_all(6 if focused else edge_px)
    shape.set_corner_radius_all(11)
    var raised:bool=background.a>0.0
    if raised:
        shape.shadow_size=3
        shape.shadow_color=Color(0.0,0.0,0.0,0.25)
        shape.shadow_offset=Vector2(0.0,2.0)
    var hover:=shape.duplicate() as StyleBoxFlat
    var pressed:=shape.duplicate() as StyleBoxFlat
    var disabled:=shape.duplicate() as StyleBoxFlat
    if raised:
        hover.bg_color=background.lightened(0.06)
        pressed.bg_color=background.darkened(0.08)
        pressed.shadow_size=0
        pressed.shadow_offset=Vector2.ZERO
        disabled.bg_color=background
    item.add_theme_stylebox_override("normal",shape)
    item.add_theme_stylebox_override("hover",hover)
    item.add_theme_stylebox_override("pressed",pressed)
    item.add_theme_stylebox_override("disabled",disabled)
    var focus:=StyleBoxFlat.new()
    focus.bg_color=Color.TRANSPARENT
    focus.border_color=FOCUS
    focus.set_border_width_all(3)
    focus.set_corner_radius_all(11)
    item.add_theme_stylebox_override("focus",focus)
    for mode in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color","font_disabled_color"]:
        item.add_theme_color_override(mode,color)

func _button(value:String,action:Callable,primary:bool=false)->Button:
    var item:=Button.new()
    item.text=value
    item.accessibility_name=tr(value)
    item.custom_minimum_size=Vector2(0,56)
    item.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    item.add_theme_font_size_override("font_size",18)
    _style(item,ACCENT if primary else SURFACE_ALT,INK if primary else SURFACE)
    item.pressed.connect(action)
    return item

## Undo: the one tonal utility. A soft light fill, ink text, a 1 px cream edge, no shadow.
func _tonal(value:String,action:Callable)->Button:
    var item:=_button(value,action)
    _style(item,TONAL,INK,false,SURFACE,1)
    for mode in ["normal","hover","pressed","disabled"]:
        var shape:=item.get_theme_stylebox(mode).duplicate() as StyleBoxFlat
        shape.shadow_size=0
        shape.shadow_offset=Vector2.ZERO
        item.add_theme_stylebox_override(mode,shape)
    return item

## Previous, Today's board, Copy challenge: quiet text buttons with no fill or edge,
## so the gold Next and the keypad stay the clear actions.
func _quiet(value:String,action:Callable)->Button:
    var item:=_button(value,action)
    item.custom_minimum_size=Vector2(0,48)
    var fills:={"normal":Color(0,0,0,0),"hover":Color(SURFACE,0.12),"pressed":Color(SURFACE,0.22),"disabled":Color(0,0,0,0)}
    for mode in fills:
        var shape:=StyleBoxFlat.new()
        shape.bg_color=fills[mode]
        shape.set_corner_radius_all(11)
        shape.content_margin_left=12
        shape.content_margin_right=12
        item.add_theme_stylebox_override(mode,shape)
    item.add_theme_color_override("font_disabled_color",INK_MUTED)
    return item

func _row()->HBoxContainer:
    var row:=HBoxContainer.new()
    row.add_theme_constant_override("separation",8)
    return row

## Wraps a button row onto a second line when the text is too wide (Larger text, long translations).
func _flow()->HFlowContainer:
    var row:=HFlowContainer.new()
    row.add_theme_constant_override("h_separation",8)
    row.add_theme_constant_override("v_separation",8)
    return row

func _build_ui()->void:
    var bg:=ColorRect.new()
    bg.color=BG
    bg.mouse_filter=Control.MOUSE_FILTER_IGNORE
    add_child(bg)
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    scroll=ScrollContainer.new()
    add_child(scroll)
    scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    SafeArea.attach(scroll)
    (func() -> void: Feedback.attach_toggles(self)).call_deferred()
    scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
    var margin:=MarginContainer.new()
    scroll.add_child(margin)
    margin.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    for kv in [["margin_left",PAGE_MARGIN],["margin_right",PAGE_MARGIN],["margin_top",22],["margin_bottom",24]]:
        margin.add_theme_constant_override(kv[0],kv[1])
    var column:=VBoxContainer.new()
    margin.add_child(column)
    column.add_theme_constant_override("separation",12)
    column.add_child(_label("VOWEL GARDEN / WORDS BETWEEN THE LINES",16,INK_MUTED))
    column.add_child(_label("Find the missing sound.",27))
    column.add_child(_label(tr("%d original phrases have lost their vowels. Tap an underscore, then supply A, E, I, O or U; use the topic as a clue.") % Factory.COUNT,16))
    heading=_label("",16)
    column.add_child(heading)
    chapter_label=_label("",16,Color("#FFE08A"))
    column.add_child(chapter_label)
    milestone_label=_label("",16)
    column.add_child(milestone_label)
    holder=VBoxContainer.new()
    holder.add_theme_constant_override("separation",7)
    holder.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    column.add_child(holder)
    grid=_new_grid()
    holder.add_child(grid)
    preview=_label("",16,INK_MUTED)
    column.add_child(preview)
    progress_label=_label("",16)
    column.add_child(progress_label)
    var banner:=PanelContainer.new()
    var banner_shape:=StyleBoxFlat.new()
    banner_shape.bg_color=SURFACE
    banner_shape.set_corner_radius_all(12)
    banner_shape.content_margin_left=14
    banner_shape.content_margin_right=14
    banner_shape.content_margin_top=10
    banner_shape.content_margin_bottom=10
    banner.add_theme_stylebox_override("panel",banner_shape)
    feedback=_label("",16,INK)
    banner.add_child(feedback)
    column.add_child(banner)
    var keypad:=GridContainer.new()
    keypad.columns=5
    keypad.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    keypad.add_theme_constant_override("h_separation",7)
    keypad.add_theme_constant_override("v_separation",7)
    var labels:Array=["A","E","I","O","U"]
    for i in range(labels.size()):
        var key:=_button(str(labels[i]),_enter.bind(i+1),true)
        key.add_theme_font_size_override("font_size",24)
        keypad.add_child(key)
    column.add_child(keypad)
    column.add_child(_label("Every completed word must be a common English word. Any fill that passes this check is accepted.",16,INK_MUTED))
    var actions:=_flow()
    undo_button=_tonal("Undo",_undo)
    actions.add_child(undo_button)
    actions.add_child(_button("Erase",_enter.bind(0)))
    actions.add_child(_button("Restart",_restart))
    hint_button=_button("Hint",_hint)
    hint_button.accessibility_description=tr("First press shows where to look. Press again to fill in one vowel.")
    actions.add_child(hint_button)
    column.add_child(actions)
    reduce_toggle=CheckButton.new()
    reduce_toggle.text="Reduce motion"
    reduce_toggle.accessibility_name=tr("Reduce motion")
    reduce_toggle.button_pressed=motion.reduced_motion
    reduce_toggle.custom_minimum_size=Vector2(0,48)
    reduce_toggle.add_theme_font_size_override("font_size",17)
    for mode in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
        reduce_toggle.add_theme_color_override(mode,SURFACE)
    reduce_toggle.toggled.connect(_on_reduce_toggled)
    column.add_child(reduce_toggle)
    garden=GardenBed.new()
    column.add_child(garden)
    var navigation:=_row()
    prev_button=_quiet("Previous",_previous)
    next_button=_button("Next",_next,true)
    navigation.add_child(prev_button)
    navigation.add_child(next_button)
    column.add_child(navigation)
    daily_button=_quiet("Today's board",_toggle_daily)
    daily_button.accessibility_description=tr("Plays the same board as everyone today. Does not change your progress.")
    column.add_child(daily_button)
    daily_label=_label("",16)
    column.add_child(daily_label)
    column.add_child(_quiet("Copy challenge",_share))

## One word: its tile row, with a thin mark underneath that shows a dotted line when the word is not accepted.
## A word is never split across lines.
func _word_row()->HBoxContainer:
    var box:=VBoxContainer.new()
    box.add_theme_constant_override("separation",2)
    var row:=HBoxContainer.new()
    row.add_theme_constant_override("separation",tile_gap)
    var mark:=Control.new()
    mark.custom_minimum_size=Vector2(0,6)
    mark.mouse_filter=Control.MOUSE_FILTER_IGNORE
    mark.set_meta("_unaccepted",false)
    mark.draw.connect(_draw_row_mark.bind(mark))
    mark.resized.connect(mark.queue_redraw)
    box.add_child(row)
    box.add_child(mark)
    word_marks.append(mark)
    return row

## Dotted FOCUS line under a filled word that is not on the word list (shape, not colour alone).
func _draw_row_mark(mark:Control)->void:
    if not bool(mark.get_meta("_unaccepted",false)):return
    mark.draw_dashed_line(Vector2(0.0,3.0),Vector2(mark.size.x,3.0),FOCUS,3.0,8.0)

func _cell(label:String,size_px:int)->Button:
    var item:=Button.new()
    item.text=label
    item.custom_minimum_size=Vector2(50,60)
    item.add_theme_font_size_override("font_size",size_px)
    item.accessibility_name=label
    return item

func _load_level()->void:
    level=Factory.make(int(state["level"]))
    history.clear()
    selected=-1
    _build_board()
    selected=0
    _refresh()
    motion.stagger_in(_all_tiles())

## Rebuilds the tiles for the current level at the current width. Entries live in state, so the
## player's vowels and selection survive a rebuild.
func _build_board()->void:
    for child in holder.get_children():
        holder.remove_child(child)
        child.queue_free()
    grid=_new_grid()
    holder.add_child(grid)
    cells.clear()
    tiles_by_char.clear()
    word_marks.clear()
    cell_word_index.clear()
    board_px=_column_px()
    var fit:Vector2i=_fit_tiles()
    var tile:=Vector2(fit.x,roundi(fit.x*1.2))
    var vowel_index:int=0
    var row:HBoxContainer=null
    for ch in str(level["pattern"]):
        if ch==" ":
            row=null
            tiles_by_char.append(null)
            continue
        if row==null:
            row=_word_row()
            grid.add_child(row.get_parent())
        var item:Button=_cell("",30)
        item.custom_minimum_size=tile
        if ch=="_":
            item.pressed.connect(_select.bind(vowel_index))
            cells.append(item)
            cell_word_index.append(word_marks.size()-1)
            vowel_index+=1
        else:
            item.disabled=true
            item.text=ch
            _style(item,SURFACE,INK)
        row.add_child(item)
        tiles_by_char.append(item)

## Re-fits the board when the window width changes (rotation, split view). Skips work when it is unchanged.
func _on_viewport_resized()->void:
    if level.is_empty() or is_equal_approx(_column_px(),board_px):return
    var kept:int=selected
    _build_board()
    selected=kept
    _refresh()

## Usable board width: the screen less the page margins and the scrollbar's reserved width,
## never wider than the 414 px layout. The scrollbar takes 8 px of the ScrollContainer's minimum width.
func _column_px()->float:
    var bar:float=scroll.get_v_scroll_bar().get_combined_minimum_size().x
    return maxf(0.0,minf(float(COLUMN_W),get_viewport().get_visible_rect().size.x-2.0*PAGE_MARGIN-bar))

func _select(index:int)->void:
    selected=index
    if index<cells.size():motion.press(cells[index])
    _refresh()

func _enter(value:int)->void:
    _set_entry(selected,value,value>0)

## Keyboard input: vowels fill the selected slot, Backspace or Delete erases, Left and Right
## move the selection, and Ctrl+Z or Cmd+Z undoes. Taps and buttons keep their own paths.
func _unhandled_key_input(event:InputEvent)->void:
    var key:=event as InputEventKey
    if key==null or not key.pressed or key.echo or cells.is_empty():return
    var consumed:bool=true
    match key.keycode:
        KEY_A:_enter(1)
        KEY_E:_enter(2)
        KEY_I:_enter(3)
        KEY_O:_enter(4)
        KEY_U:_enter(5)
        KEY_BACKSPACE,KEY_DELETE:_enter(0)
        KEY_LEFT:_select(Entry.step(cells.size(),selected,-1))
        KEY_RIGHT:_select(Entry.step(cells.size(),selected,1))
        KEY_Z:
            if key.ctrl_pressed or key.meta_pressed:_undo()
            else:consumed=false
        _:consumed=false
    if consumed:get_viewport().set_input_as_handled()

## The one move path for taps, hints and keys, so Undo and saving cover all of them.
## `advance` moves the selection to the next empty slot after a successful player entry.
func _set_entry(index:int,value:int,advance:bool=false)->void:
    if index<0 or index>=state["entries"].size():return
    if int(state["entries"][index])==value:return
    var before:Array=state["entries"].duplicate()
    history.append({"entries":before.duplicate(),"unlocked":int(state["unlocked"])})
    if history.size()>60:history.pop_front()
    if not Progress.update(state,index,value):
        history.pop_back()
        _reject(index)
        return
    _save()
    var note:String=""
    var solved:bool=Rules.complete(level,state["entries"])
    if solved:
        note=_record_solve()
        var other:String=_other_phrase_note()
        if other!="":note=(note+" " if note!="" else "")+other
    elif advance and value>0:_advance_from(index)
    _refresh()
    if note!="":feedback.text+=" "+note
    _play_entry(index,before,value)

## Moves the selection to the next empty slot and keeps keyboard focus on it when focus was in the grid.
func _advance_from(index:int)->void:
    var next:int=Entry.next_empty(state["entries"],index)
    if next==selected:return
    selected=next
    if next<cells.size():
        motion.press(cells[next])
        var focused:=get_viewport().gui_get_focus_owner()
        if focused!=null and cells.has(focused):cells[next].grab_focus()

## Names the garden's own phrase when a solved board used a different accepted fill.
func _other_phrase_note()->String:
    var authored:Array=Factory.reference_solution(int(state["level"]))
    if state["entries"]==authored:return ""
    return tr("You found another accepted phrase. The garden's own reads: %s.")%Rules.reveal(level,authored)

## Records a solve for the open session. A journey solve may return a badge line.
func _record_solve()->String:
    if daily_mode:
        Daily.record_solve(Daily.today())
        return ""
    var board:int=int(state["level"])+1
    var parts:PackedStringArray=[]
    if Chapters.is_last_in_chapter(board,Factory.COUNT):
        parts.append(tr("Chapter complete: %s.")%Chapters.name_of(board))
    var badge:String=Milestones.record(str(int(state["level"])),Factory.COUNT)
    if badge!="":parts.append(badge)
    return " ".join(parts)

## Today's board (QA checklist P3): the journey state is set aside, not saved.
func _toggle_daily()->void:
    if daily_mode:_leave_daily()
    else:_enter_daily()

func _enter_daily()->void:
    var index:int=Daily.index_for(Daily.today(),Factory.COUNT)
    journey=state
    if daily_state.is_empty() or int(daily_state["level"])!=index:
        daily_state=_restored_daily(index)
    state=daily_state
    daily_mode=true
    HintLog.reset_pending()
    _load_level()
    _save()   # today's board is open: a closed app comes back to it
    motion.slide_swap(holder,1)

## Today's saved board when it is for this date and index and passes the save check;
## otherwise a fresh daily board.
func _restored_daily(index:int)->Dictionary:
    var saved:Dictionary=DailyBoard.state_for(Daily.today())
    if not saved.is_empty():
        # The daily copy's own unlocked count is internal (never the journey's); it is
        # raised to the minimum this board needs so the save check accepts it.
        saved["unlocked"]=index+1
        var checked:Dictionary=Progress.validated(saved)
        if int(checked["level"])==index:
            return checked
    return {"version":Progress.VERSION,"level":index,"unlocked":1,
        "entries":Rules.blank(Factory.make(index))}

func _leave_daily()->void:
    daily_state=state
    DailyBoard.save(Daily.today(),false,state)
    state=journey
    daily_mode=false
    HintLog.reset_pending()
    _load_level()
    motion.slide_swap(holder,-1)

func _hint_key()->String:
    return Daily.level_key(Daily.today()) if daily_mode else str(int(state["level"]))

## Hint: first press points at a wrong vowel or at the next word to look at;
## second press fills in one vowel through _set_entry.
func _hint()->void:
    var key:String=_hint_key()
    var hint:Dictionary=Hints.next_hint(level,state["entries"],Factory.reference_solution(int(state["level"])))
    var action:String=HintLog.step(key,str(state["entries"]),hint)
    if action=="reveal":
        var index:int=int(hint["cells"][0])
        _set_entry(index,int(hint["value"]))
        if not Rules.complete(level,state["entries"]):
            feedback.text=str(hint["reveal_text"])
            feedback.add_theme_color_override("font_color",INK)
        cells[index].grab_focus()
        return
    feedback.text=str(hint["text"])
    feedback.add_theme_color_override("font_color",INK)
    Feedback.play("tap",self)
    for i in hint["area"]:
        motion.pulse(cells[int(i)],0.08)
    if not hint["cells"].is_empty():
        cells[int(hint["cells"][0])].grab_focus()

func _reject(index:int)->void:
    if index<cells.size():motion.shake(cells[index])
    feedback.text=tr("That slot already has a vowel. Tap Erase, then choose another letter.")
    feedback.add_theme_color_override("font_color",ERROR)

func _play_entry(index:int,before:Array,value:int)->void:
    var slot:Button=cells[index]
    if value==0:
        motion.press(slot)
        return
    if Rules.complete(level,state["entries"]):
        motion.celebrate(self,grid.get_global_rect().get_center(),[ACCENT,SUCCESS,SURFACE])
        motion.sweep(_all_tiles(),GLOW)
        return
    var swept:bool=false
    for span in _word_spans():
        if not _word_filled(span,before) and _word_filled(span,state["entries"]):
            motion.sweep(_tiles(span),GLOW)
            swept=true
    if swept:return
    motion.pop(slot,1.3)
    _glow(slot)

func _glow(slot:Control)->void:
    if motion.reduced_motion or not slot.is_inside_tree():
        slot.self_modulate=Color.WHITE
        return
    var old:Variant=slot.get_meta("_glow") if slot.has_meta("_glow") else null
    if old is Tween and (old as Tween).is_valid():(old as Tween).kill()
    slot.self_modulate=GLOW
    var tw:=create_tween()
    slot.set_meta("_glow",tw)
    tw.tween_property(slot,"self_modulate",Color.WHITE,0.26).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

## Reading-order grid indices of each word (spaces separate words).
func _word_spans()->Array:
    var spans:Array=[]
    var current:Array=[]
    var pattern:String=str(level["pattern"])
    for i in pattern.length():
        if pattern.substr(i,1)==" ":
            if not current.is_empty():spans.append(current)
            current=[]
        else:current.append(i)
    if not current.is_empty():spans.append(current)
    return spans

## True when a word has at least one blank and every blank holds a vowel.
## This marks filled words, not correct ones: the rules only grade the whole phrase.
func _word_filled(span:Array,entries:Array)->bool:
    var pattern:String=str(level["pattern"])
    var slots:int=0
    for i in span:
        if pattern.substr(int(i),1)=="_":
            slots+=1
            if int(entries[pattern.substr(0,int(i)).count("_")])==0:return false
    return slots>0

func _tiles(span:Array)->Array:
    var out:Array=[]
    for i in span:out.append(tiles_by_char[int(i)])
    return out

func _all_tiles()->Array:
    var out:Array=[]
    for t in tiles_by_char:
        if t!=null:out.append(t)
    return out

func _new_grid()->HFlowContainer:
    var flow:=HFlowContainer.new()
    flow.add_theme_constant_override("h_separation",16)
    flow.add_theme_constant_override("v_separation",10)
    flow.alignment=FlowContainer.ALIGNMENT_CENTER
    flow.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    return flow

## Tile width and gap so the longest word fits one row: 44 to 50 px with a 3 px gap when that fits,
## otherwise 41 px with a 1 px gap (the smallest that fits the 375 px board). Words never wrap.
## Sets tile_gap and returns Vector2i(tile width, gap).
func _fit_tiles()->Vector2i:
    var longest:int=1
    for word in str(level["pattern"]).split(" ",false):
        longest=maxi(longest,word.length())
    var avail:float=_column_px()
    var roomy:int=floori((avail-(longest-1)*TILE_GAP)/float(longest))
    if roomy>=TILE_MIN:
        tile_gap=TILE_GAP
        return Vector2i(mini(roomy,TILE_MAX),TILE_GAP)
    tile_gap=TILE_GAP_TIGHT
    var tight:int=floori((avail-(longest-1)*TILE_GAP_TIGHT)/float(longest))
    return Vector2i(maxi(tight,TILE_MIN_TIGHT),TILE_GAP_TIGHT)

func _on_reduce_toggled(on:bool)->void:
    motion.reduced_motion=on
    _save_reduced_motion(on)

func _load_reduced_motion()->bool:
    if not FileAccess.file_exists(SETTINGS_PATH):return false
    var file:=FileAccess.open(SETTINGS_PATH,FileAccess.READ)
    if file==null:return false
    var parser:=JSON.new()
    if parser.parse(file.get_as_text())!=OK or typeof(parser.data)!=TYPE_DICTIONARY:return false
    return parser.data.get("reduced_motion",false)==true

func _save_reduced_motion(on:bool)->void:
    var file:=FileAccess.open(SETTINGS_PATH,FileAccess.WRITE)
    if file==null:
        push_warning(TITLE+" could not save its motion setting.")
        return
    file.store_string(JSON.stringify({"reduced_motion":on}))
    file.close()

## Restores the board and the unlocked count the move changed (QA checklist G4).
func _undo()->void:
    if history.is_empty():return
    var snapshot:Dictionary=history.pop_back()
    state["entries"]=snapshot["entries"]
    state["unlocked"]=snapshot["unlocked"]
    _save()
    _refresh()

func _restart()->void:
    history.clear()
    state["entries"]=Rules.blank(level)
    _save()
    _refresh()
    motion.stagger_in(_all_tiles())

func _next()->void:
    if daily_mode or not Progress.can_advance(state):return
    Progress.set_level(state,int(state["level"])+1)
    _save()
    _load_level()
    motion.slide_swap(holder,1)

func _previous()->void:
    if daily_mode or int(state["level"])==0:return
    Progress.set_level(state,int(state["level"])-1)
    _save()
    _load_level()
    motion.slide_swap(holder,-1)

func _refresh()->void:
    if daily_mode:
        heading.text=tr("TODAY'S BOARD  •  %s")%str(level["name"])
        chapter_label.text=""
        chapter_label.visible=false
    else:
        heading.text=tr("PUZZLE %d OF %d  •  %s")%[int(state["level"])+1,Factory.COUNT,str(level["name"])]
        chapter_label.text=Chapters.line(int(state["level"])+1,Factory.COUNT)
        chapter_label.visible=true
    _refresh_garden()
    _refresh_daily_controls()
    var filled:int=0
    for value in state["entries"]:
        if int(value)>0:filled+=1
    var unaccepted:Array=Rules.unaccepted_words(level,state["entries"])
    for i in range(cells.size()):
        var item:Button=cells[i]
        var id:int=int(state["entries"][i])
        item.text=Rules.VOWELS[id-1] if id>0 else "_"
        item.accessibility_name=(tr("Missing vowel %d, %s, selected") if i==selected else tr("Missing vowel %d, %s"))%[i+1,item.text]
        if unaccepted.has(cell_word_index[i]):item.accessibility_name+=tr(", not a word yet")
        item.add_theme_font_size_override("font_size",30 if id>0 else 24)
        if id>0:_style(item,ACCENT,INK,i==selected)
        else:_style(item,SURFACE,INK,i==selected,ACCENT,3)
    progress_label.text=tr("%d/%d vowel slots filled")%[filled,level["size"]]
    preview.text=Rules.reveal(level,state["entries"])
    feedback.text=Rules.status(level,state["entries"])
    var solved:bool=Rules.complete(level,state["entries"])
    var key:String=_hint_key()
    if solved and HintLog.used(key)>0:
        feedback.text+=" "+HintLog.solved_note(key)
    if not solved and not unaccepted.is_empty():
        var word:String=Rules.reveal(level,state["entries"]).split(" ",false)[int(unaccepted[0])]
        feedback.text=tr("Every vowel is in, but %s is not on the word list. Change one of its vowels.")%word
    for i in range(word_marks.size()):
        word_marks[i].set_meta("_unaccepted",unaccepted.has(i))
        word_marks[i].queue_redraw()
    feedback.add_theme_color_override("font_color",INK)
    undo_button.disabled=history.is_empty()
    hint_button.disabled=solved
    next_button.disabled=daily_mode or not Progress.can_advance(state)
    prev_button.disabled=daily_mode or int(state["level"])==0

## The chapter's garden bed (QA A6, P2): solved boards bloom; a new solve grows its flower.
## It grows only on a change within the same chapter, never on first build.
func _refresh_garden()->void:
    garden.visible=not daily_mode
    if daily_mode:return
    garden.reduced_motion=motion.reduced_motion
    garden.set_board(int(state["level"]),int(state["unlocked"]),Rules.complete(level,state["entries"]),
        Factory.COUNT,not garden.states.is_empty())

## Today's board button, its status line and the badge line (QA checklist P2, P3, P4).
func _refresh_daily_controls()->void:
    daily_button.text=tr("Back to my boards") if daily_mode else tr("Today's board")
    daily_button.accessibility_name=daily_button.text
    daily_button.accessibility_description=(tr("Returns to your place in the journey. Your daily progress is kept.")
        if daily_mode else tr("Plays the same board as everyone today. Does not change your progress."))
    daily_label.text=Daily.status_text(Daily.today())
    var parts:Array[String]=[]
    for line in [Milestones.badges_text(Factory.COUNT),Milestones.next_text(Factory.COUNT)]:
        if line!="":parts.append(line)
    milestone_label.text="  •  ".join(parts)

## The journey file is never written while today's board is open.
func _save()->void:
    if daily_mode:
        if not DailyBoard.save(Daily.today(),true,state):push_warning(TITLE+" could not save today's board.")
        return
    if not Progress.save(state):push_warning(TITLE+" could not save its offline progress.")

func _share()->void:
    var message:String=tr("%s: try puzzle %d")%[tr(TITLE),int(state["level"])+1]
    if OS.has_feature("web"):
        var base:Variant=JavaScriptBridge.eval("window.location.origin + window.location.pathname",true)
        if typeof(base)==TYPE_STRING and str(base).begins_with("http"):
            message+="\n"+str(base)+"?level="+str(int(state["level"])+1)
    DisplayServer.clipboard_set(message)
    feedback.text=tr("Challenge text prepared (clipboard permission may vary).")

## Board content on screen that is not UI text: the board's name, its topic and its phrase.
func localization_exempt()->Array:
    return [str(level["name"]),str(level["theme"]),str(level["pattern"])]
