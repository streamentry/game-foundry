extends Control

const Rules = preload("res://scripts/rules.gd")
const Board = preload("res://scripts/board.gd")
const PuzzleNames = preload("res://scripts/puzzle_names.gd")
const Telemetry = preload("res://scripts/telemetry/telemetry.gd")
const SAVE = "user://matchstick_post_v1.cfg"
const INK = Color("#443529")
var puzzles: Array = []
var index := 0
var practice_index := 0
var daily := false
var day := 0
var found: Dictionary = {}
var source := -1
var digit := 0
var showing_result := false
var large := false
var reduce_motion := false
var save_failed := false
var board: Board
var body: VBoxContainer
var caption: Label
var ledger: Label
var route: Label
var instruction: Label
var feedback: Label
var digit_buttons: Array[Button] = []
var slots: Array[Button] = []
var again: Button
var mode: Button
var next_button: Button
var hint_button: Button
var hint_step := 0
var text_button: Button
var motion_button: Button
var share: Button

func _ready() -> void:
	puzzles = Rules.load_puzzles()
	restore()
	build()
	if puzzles.is_empty():
		feedback.text = "Puzzle content unavailable."
		return
	open_puzzle(clampi(practice_index,0,puzzles.size()-1))

func label(value: String, points: int) -> Label:
	var item := Label.new()
	item.text=value
	item.add_theme_font_size_override("font_size",points)
	item.add_theme_color_override("font_color",INK)
	item.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	return item

func button(value: String, action: Callable) -> Button:
	var b := Button.new()
	b.text=value
	b.custom_minimum_size.y=52
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size",18)
	for state in ["normal","hover","pressed","disabled","focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color=Color("#fff9ed") if state=="normal" else Color("#e8d9c5")
		box.border_color=Color("#a14f2b") if state=="focus" else Color("#b6a38c")
		box.set_border_width_all(2 if state=="focus" else 1)
		box.set_corner_radius_all(9)
		b.add_theme_stylebox_override(state,box)
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		b.add_theme_color_override(state,INK)
	b.add_theme_color_override("font_disabled_color",Color("#796c5b"))
	b.pressed.connect(action)
	return b

func build() -> void:
	var bg := ColorRect.new()
	bg.color=Color("#f8f0e1")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["top","bottom","left","right"]:
		margin.add_theme_constant_override("margin_"+edge,16)
	add_child(margin)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroll)
	body=VBoxContainer.new()
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",8)
	scroll.add_child(body)
	body.add_child(label("MATCHSTICK POST  /  DAILY EDITION",16))
	body.add_child(label("One stick. Every fix.",30))
	route=label("",16)
	body.add_child(route)
	caption=label("",20)
	body.add_child(caption)
	ledger=label("",18)
	body.add_child(ledger)
	board=Board.new()
	board.slot_tapped.connect(tap_board)
	body.add_child(board)
	instruction=label("",20)
	body.add_child(instruction)
	feedback=label("",20)
	feedback.custom_minimum_size.y=36
	body.add_child(feedback)
	var row := HBoxContainer.new()
	body.add_child(row)
	again=button("Reset / retry",reset_move)
	row.add_child(again)
	hint_button=button("Hint",hint)
	row.add_child(hint_button)
	var row2 := HBoxContainer.new()
	body.add_child(row2)
	mode=button("Daily",toggle_daily)
	row2.add_child(mode)
	next_button=button("Next",advance)
	row2.add_child(next_button)
	share=button("Copy unsolved challenge",copy_challenge)
	body.add_child(share)
	body.add_child(label("Or use the large numbered controls below.",16))
	var row3 := HBoxContainer.new()
	body.add_child(row3)
	for i in range(3):
		var b := button(["Left","Middle","Right"][i],select_digit.bind(i))
		row3.add_child(b)
		digit_buttons.append(b)
	var grid := GridContainer.new()
	grid.columns=2
	body.add_child(grid)
	for i in range(7):
		var b := button(Rules.NAMES[i],select_slot.bind(i))
		grid.add_child(b)
		slots.append(b)
	var row4 := HBoxContainer.new()
	body.add_child(row4)
	text_button=button("Larger text",toggle_text)
	row4.add_child(text_button)
	motion_button=button("",toggle_motion)
	row4.add_child(motion_button)
	apply_motion_label()
	# Usage statistics switch on its own row under the display buttons (only with telemetry config).
	var stats := Telemetry.switch_in(body)
	if stats != null:
		stats.add_theme_font_size_override("font_size",18)
		for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color"]:
			stats.add_theme_color_override(state,INK)
	body.add_child(label("Only digit sticks move. Operators stay fixed. No timer.",16))
	apply_text()

func puzzle() -> Dictionary:
	return puzzles[index]

static func ledger_lines(found_keys: Array, op: String, total: int) -> Array:
	var lines: Array = []
	var keys: Array = found_keys.duplicate()
	keys.sort()
	for k in keys:
		var key := str(k)
		if key.length() != 3:
			continue
		lines.append("Found: %s %s %s = %s" % [key.substr(0,1), op, key.substr(1,1), key.substr(2,1)])
	for i in range(maxi(0, total-keys.size())):
		lines.append("Missing: ? %s ? = ?" % op)
	return lines

func progress_key() -> String:
	return ("daily:%d:" % day if daily else "practice:")+str(puzzle()["id"])

func discovered() -> Array:
	var saved = found.get(progress_key(),[])
	return saved if saved is Array else []

func open_puzzle(value: int) -> void:
	index=posmod(value,puzzles.size())
	if not daily:
		practice_index=index
		persist()
	digit=0
	hint_step=0
	reset_move()

func reset_move() -> void:
	if puzzles.is_empty():
		return
	board.finish_motion()
	board.slide_from=-1
	source=-1
	showing_result=false
	board.digits=puzzle()["digits"].duplicate()
	board.op=puzzle()["op"]
	board.success=false
	feedback.text=""
	share.text="Copy unsolved challenge"
	refresh()

func refresh() -> void:
	var p := puzzle()
	var count := discovered().size()
	var total: int = p["answers"].size()
	var heading := "Daily %d" % day if daily else "Puzzle %02d" % (index+1)
	var puzzle_name := PuzzleNames.name_for(int(p["id"]))
	caption.text="%s · %s · %d of %d fixes" % [heading,puzzle_name,count,total]
	ledger.text="\n".join(PackedStringArray(ledger_lines(discovered(),p["op"],total)))
	route.text="Route: %d of %d postcards complete" % [Rules.completed_count(found,puzzles),puzzles.size()]
	board.selected=digit if not showing_result else -1
	board.source=source if not showing_result else -1
	board.queue_redraw()
	instruction.text="Tap a solid stick to lift it." if source<0 else "Lifted: %s / %s. Tap an empty slot." % [Rules.ROLES[Rules.digit_index(source)],Rules.NAMES[source%7]]
	if showing_result:
		instruction.text="Correct. Reset to find another fix, or continue."
	for i in range(3):
		digit_buttons[i].text=("> " if i==digit else "")+["Left","Middle","Right"][i]
		digit_buttons[i].disabled=showing_result
	for i in range(7):
		var target := digit*7+i
		var on := Rules.occupied(p["digits"],target)
		slots[i].text=Rules.NAMES[i]+(" •" if on else " ○")
		slots[i].disabled=showing_result or (not on if source<0 else (on and target!=source))
	hint_button.text="Hint %d/3" % mini(hint_step+1,3)
	hint_button.disabled=showing_result or count==total
	mode.text="Practice" if daily else "Daily"
	next_button.text="Practice" if daily else "Next"
	if save_failed:
		feedback.text += "\nProgress could not be saved."

func select_digit(value: int) -> void:
	if puzzles.is_empty() or showing_result or board.is_animating() or value<0 or value>2:
		return
	digit=value
	refresh()

func tap_board(slot: int) -> void:
	if puzzles.is_empty() or showing_result or board.is_animating() or slot<0 or slot>=21:
		return
	digit=Rules.digit_index(slot)
	select_slot(slot%7)

func select_slot(value: int) -> void:
	if puzzles.is_empty() or showing_result or board.is_animating() or value<0 or value>6:
		return
	var p := puzzle()
	var target := digit*7+value
	if source<0:
		if Rules.occupied(p["digits"],target):
			source=target
		refresh()
		return
	if target==source:
		source=-1
		refresh()
		return
	if Rules.occupied(p["digits"],target):
		refresh()
		return
	var lifted_from := source
	var moved := Rules.move(p["digits"],source,target)
	if not Rules.correct(moved,p["op"]):
		reset_move()
		feedback.text="Not quite. Original restored. Try another move."
		return
	var k := Rules.key(moved)
	var seen := discovered()
	var fresh := not seen.has(k)
	var milestone := 0
	if fresh:
		hint_step=0
		var before := Rules.completed_count(found,puzzles)
		seen.append(k)
		found[progress_key()]=seen
		persist()
		milestone=Rules.milestone_for(before,Rules.completed_count(found,puzzles))
	showing_result=true
	board.digits=moved
	board.success=true
	board.play_solve(lifted_from,target,reduce_motion)
	feedback.text="%s — %s" % [Rules.equation(moved,p["op"]),"New fix." if fresh else "Already found."]
	if seen.size()==p["answers"].size():
		feedback.text+=" All fixes found."
	if milestone>0:
		feedback.text+="\n"+Rules.milestone_text(milestone)
	refresh()

func hint() -> void:
	if puzzles.is_empty() or showing_result:
		return
	var p := puzzle()
	var text := Rules.hint_text(p["digits"],p["op"],discovered(),hint_step)
	if text.is_empty():
		return
	feedback.text=text
	hint_step=mini(hint_step+1,2)
	refresh()

func advance() -> void:
	if puzzles.is_empty():
		return
	if daily:
		toggle_daily()
	else:
		open_puzzle(index+1)

func toggle_daily() -> void:
	if puzzles.is_empty():
		return
	daily=not daily
	if daily:
		var seconds := int(Time.get_unix_time_from_system())
		day=floori(float(seconds)/86400.0)
		open_puzzle(Rules.daily_index(seconds,puzzles.size()))
	else:
		open_puzzle(practice_index)

func copy_challenge() -> void:
	if puzzles.is_empty():
		return
	DisplayServer.clipboard_set(Rules.challenge(puzzle()))
	share.text="Copied — paste into chat"

func apply_text() -> void:
	for item in [caption,instruction,feedback]:
		item.add_theme_font_size_override("font_size",24 if large else 20)
	ledger.add_theme_font_size_override("font_size",22 if large else 18)
	route.add_theme_font_size_override("font_size",20 if large else 16)
	for b in slots:
		b.add_theme_font_size_override("font_size",20 if large else 18)
	text_button.text="Standard text" if large else "Larger text"

func toggle_text() -> void:
	large=not large
	apply_text()
	persist()

func toggle_motion() -> void:
	reduce_motion=not reduce_motion
	apply_motion_label()
	persist()

func apply_motion_label() -> void:
	if motion_button == null:
		return
	motion_button.text="Reduce motion: On" if reduce_motion else "Reduce motion: Off"

func restore() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE)!=OK or cfg.get_value("state","version",0)!=1:
		return
	var saved = cfg.get_value("state","found",{})
	if saved is Dictionary:
		found=saved
	practice_index=int(cfg.get_value("state","index",0))
	large=bool(cfg.get_value("state","large",false))
	reduce_motion=bool(cfg.get_value("state","reduce_motion",false))

func persist() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("state","version",1)
	cfg.set_value("state","found",found)
	cfg.set_value("state","index",practice_index)
	cfg.set_value("state","large",large)
	cfg.set_value("state","reduce_motion",reduce_motion)
	save_failed=cfg.save(SAVE+".tmp")!=OK
	if not save_failed:
		save_failed=DirAccess.rename_absolute(ProjectSettings.globalize_path(SAVE+".tmp"),ProjectSettings.globalize_path(SAVE))!=OK
