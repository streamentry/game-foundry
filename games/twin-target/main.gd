extends Control

const Rules = preload("res://rules.gd")
const Progress = preload("res://progress.gd")
const SafeArea = preload("res://safe_area.gd")
const TwinRings = preload("res://twin_rings.gd")
const Telemetry = preload("res://scripts/telemetry/telemetry.gd")
const PAPER = Color("#f4f0e6")
const INK = Color("#193b3e")
const ACCENT = Color("#a64b26")
const SAVE = "user://twin_target_v1.cfg"

var hands: Array = []
var index: int = 0
var practice: int = 0
var daily: bool = false
var day: int = 0
var target: int = 0
var completed: Dictionary = {}
var values: Array = []
var expressions: Array = []
var history: Array = []
var selected: int = -1
var operation: String = ""
var solved: bool = false
var large: bool = false
var reduced_motion: bool = false
var hint_level: int = 0
var safe_margin: MarginContainer
var status: Label
var title: Label
var mode_label: Label
var goal_label: Label
var expression_label: Label
var cards: GridContainer
var rings: Control
var target_buttons: Array[Button] = []
var operator_buttons: Array[Button] = []
var card_buttons: Array[Button] = []
var mode_button: Button
var size_button: Button
var motion_button: Button
var undo_button: Button
var reset_button: Button
var hint_button: Button
var next_button: Button
var share_button: Button

func label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_color", INK)
	l.add_theme_font_size_override("font_size", size)
	return l

func button(text: String, action: Callable, height: int = 54) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = height
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 20)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color("#fffaf0") if state == "normal" else Color("#e4e8d8")
		box.border_color = INK if state == "focus" else Color("#849794")
		box.set_border_width_all(2)
		box.set_corner_radius_all(10)
		b.add_theme_stylebox_override(state, box)
		b.add_theme_color_override("font_color" if state == "normal" else "font_" + state + "_color", INK)
	b.pressed.connect(action)
	return b

func _ready() -> void:
	hands = Rules.hands()
	load_progress()
	var bg := ColorRect.new()
	bg.color = PAPER
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 18)
	add_child(margin)
	safe_margin = margin
	SafeArea.apply(margin)
	# Connect to a method on this scene (not a bound freed-able node) so Godot
	# drops the connection automatically when the scene is freed.
	get_viewport().size_changed.connect(_on_viewport_resized)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	scroll.add_child(body)
	body.add_child(label("T W I N   T A R G E T", 18))
	title = label("One hand. Two answers.", 32)
	body.add_child(title)
	mode_label = label("", 18)
	body.add_child(mode_label)
	rings = TwinRings.new()
	rings.reduced_motion = reduced_motion
	body.add_child(rings)
	var goals := HBoxContainer.new()
	body.add_child(goals)
	for i in range(2):
		var b := button("", select_target.bind(i), 62)
		goals.add_child(b)
		target_buttons.append(b)
	goal_label = label("", 27)
	body.add_child(goal_label)
	cards = GridContainer.new()
	cards.columns = 2
	cards.add_theme_constant_override("h_separation", 10)
	cards.add_theme_constant_override("v_separation", 8)
	body.add_child(cards)
	for i in range(4):
		var b := button("", tap_card.bind(i), 64)
		cards.add_child(b)
		card_buttons.append(b)
	var ops := HBoxContainer.new()
	body.add_child(ops)
	for op in Rules.OPS:
		var b := button(op, tap_op.bind(op))
		ops.add_child(b)
		operator_buttons.append(b)
	expression_label = label("", 18)
	body.add_child(expression_label)
	status = label("", 20)
	status.custom_minimum_size.y = 72
	body.add_child(status)
	var tools := HBoxContainer.new()
	body.add_child(tools)
	undo_button = button("Undo", undo)
	tools.add_child(undo_button)
	reset_button = button("Reset", reset_hand)
	tools.add_child(reset_button)
	hint_button = button("Hint", hint)
	tools.add_child(hint_button)
	next_button = button("Next hand", next_hand)
	body.add_child(next_button)
	var modes := HBoxContainer.new()
	body.add_child(modes)
	mode_button = button("Daily", toggle_mode)
	modes.add_child(mode_button)
	size_button = button("Larger text", toggle_size)
	modes.add_child(size_button)
	motion_button = button("", toggle_motion)
	body.add_child(motion_button)
	apply_motion()
	# Usage statistics switch; builds without telemetry config add nothing.
	var stats_switch := Telemetry.switch_in(body)
	if stats_switch != null:
		stats_switch.add_theme_font_size_override("font_size", 20)
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			stats_switch.add_theme_color_override(state, INK)
	share_button = button("Copy both challenges", share)
	body.add_child(share_button)
	body.add_child(label("Use all four cards once for each goal. Only positive whole-number steps. No clock.", 17))
	if hands.is_empty():
		status.text = "Content unavailable."
		body.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for b in card_buttons + target_buttons + operator_buttons + [undo_button, reset_button, hint_button, next_button, mode_button, size_button, motion_button, share_button]:
			b.disabled = true
		return
	index = clampi(practice, 0, hands.size() - 1)
	apply_size()
	start_hand()

func _on_viewport_resized() -> void:
	if safe_margin != null:
		SafeArea.apply(safe_margin)

func key(t: int) -> String:
	return ("d:%d:" % day if daily else "p:") + str(hands[index]["id"]) + ":" + str(t)

func goal() -> int:
	return int(hands[index]["targets"][target])

func start_hand() -> void:
	target = 1 if completed.has(key(0)) and not completed.has(key(1)) else 0
	reset_hand()

func select_target(t: int) -> void:
	if t != target:
		target = t
		reset_hand()

func reset_hand() -> void:
	values = hands[index]["numbers"].duplicate()
	expressions = []
	for n in values:
		expressions.append(str(int(n)))
	history.clear()
	selected = -1
	operation = ""
	solved = false
	hint_level = 0
	status.text = "Tap a card, an operator, then another card."
	refresh()

func sync_rings(animate: bool) -> void:
	rings.set_state(hands[index]["targets"], [completed.has(key(0)), completed.has(key(1))], target, animate)

func apply_motion() -> void:
	motion_button.text = "Reduce motion: On" if reduced_motion else "Reduce motion: Off"

func refresh() -> void:
	mode_label.text = ("Daily • day %d" % day) if daily else ("Practice • hand %d of %d • %s" % [index + 1, hands.size(), Progress.journey_text(completed, hands.size())])
	mode_button.text = "Practice" if daily else "Daily"
	next_button.text = "Back to practice" if daily else "Next hand"
	for i in range(2):
		target_buttons[i].text = ("%s %s%d" % ["✓" if completed.has(key(i)) else "○", "▶ " if i == target else "", int(hands[index]["targets"][i])])
	goal_label.text = "Make %d" % goal()
	for i in range(4):
		var b := card_buttons[i]
		b.visible = i < values.size()
		if b.visible:
			b.text = ("▶ " if i == selected else "") + str(int(values[i]))
			b.disabled = solved
	for i in range(4):
		var b := operator_buttons[i]
		var op: String = Rules.OPS[i]
		b.text = ("•" if operation == op else "") + op
		b.disabled = selected < 0 or solved
	expression_label.text = "   |   ".join(PackedStringArray(expressions))
	undo_button.disabled = history.is_empty()
	hint_button.disabled = solved
	hint_button.text = "Show step" if hint_level == 1 else "Hint"
	share_button.text = "Copy both challenges"
	sync_rings(false)

func tap_op(op: String) -> void:
	if selected >= 0 and not solved:
		operation = op
		refresh()

func tap_card(i: int) -> void:
	if solved or i >= values.size():
		return
	if selected == i:
		selected = -1
		operation = ""
	elif selected < 0 or operation.is_empty():
		selected = i
		operation = ""
	else:
		var next := Rules.after_move(values, selected, i, operation)
		if next.is_empty():
			status.text = "That step needs a positive whole number. Try another."
			return
		history.append({"v": values.duplicate(), "e": expressions.duplicate()})
		var expression := "(" + str(expressions[selected]) + " " + operation + " " + str(expressions[i]) + ")"
		var updated: Array = []
		for k in range(expressions.size()):
			if k != i and k != selected:
				updated.append(expressions[k])
		updated.append(expression)
		values = next
		expressions = updated
		selected = -1
		operation = ""
		hint_level = 0
		status.text = "Keep combining."
		if values.size() == 1:
			if int(values[0]) == goal():
				solved = true
				var hands_before := Progress.complete_hands(completed)
				completed[key(target)] = true
				sync_rings(true)
				status.text = "Both targets solved!" if completed.has(key(0)) and completed.has(key(1)) else "Target solved! Try the other goal."
				if not daily:
					var line := Progress.milestone_line(hands_before, Progress.complete_hands(completed))
					if line != "":
						status.text += "\n" + line
				if not save_progress():
					status.text += "\nProgress could not be saved."
			else:
				status.text = "Not quite. Undo a step or reset."
	refresh()

func undo() -> void:
	if history.is_empty():
		return
	var state: Dictionary = history.pop_back()
	values = state["v"]
	expressions = state["e"]
	selected = -1
	operation = ""
	solved = false
	hint_level = 0
	status.text = "One step back."
	refresh()

func hint() -> void:
	if solved:
		return
	hint_level = mini(hint_level + 1, 2)
	var h := Rules.hint_for(values, goal(), hint_level)
	match str(h["kind"]):
		"stone":
			status.text = "A good first step makes %d." % int(h["value"])
		"step":
			selected = int(h["i"])
			operation = str(h["op"])
			status.text = "Try %d %s %d." % [int(h["a"]), operation, int(h["b"])]
		_:
			status.text = "No route from here. Undo or reset."
	refresh()

func next_hand() -> void:
	if daily:
		toggle_mode()
		return
	index = (index + 1) % hands.size()
	practice = index
	save_progress()
	start_hand()

func toggle_mode() -> void:
	daily = not daily
	day = floori(Time.get_unix_time_from_system() / 86400.0)
	index = Rules.daily_index(day, hands.size()) if daily else practice
	start_hand()

func share() -> void:
	DisplayServer.clipboard_set(Rules.challenge(hands[index]))
	share_button.text = "Copied — paste into a chat"

func toggle_size() -> void:
	large = not large
	apply_size()
	save_progress()

func toggle_motion() -> void:
	reduced_motion = not reduced_motion
	rings.reduced_motion = reduced_motion
	apply_motion()
	save_progress()

func apply_size() -> void:
	title.add_theme_font_size_override("font_size", 34 if large else 30)
	status.add_theme_font_size_override("font_size", 24 if large else 20)
	expression_label.add_theme_font_size_override("font_size", 22 if large else 18)
	for b in card_buttons + target_buttons:
		b.add_theme_font_size_override("font_size", 32 if large else 27)
	size_button.text = "Standard text" if large else "Larger text"

func load_progress() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE) != OK or cfg.get_value("state", "version", 0) != 1:
		return
	var saved = cfg.get_value("state", "completed", {})
	if saved is Dictionary:
		completed = saved
	practice = maxi(0, int(cfg.get_value("state", "practice", 0)))
	large = bool(cfg.get_value("state", "large", false))
	reduced_motion = bool(cfg.get_value("state", "reduced_motion", false))

func save_progress() -> bool:
	var cfg := ConfigFile.new()
	cfg.set_value("state", "version", 1)
	cfg.set_value("state", "completed", completed)
	cfg.set_value("state", "practice", practice)
	cfg.set_value("state", "large", large)
	cfg.set_value("state", "reduced_motion", reduced_motion)
	var tmp := SAVE + ".tmp"
	if cfg.save(tmp) != OK:
		return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(SAVE)) == OK
