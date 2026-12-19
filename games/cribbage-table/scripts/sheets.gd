extends RefCounted
## Sheets for Cribbage Table: the menu (with the how-to text and toggles) and the
## match-won sheet. Drawn over the table in the host's sheet layer. The host
## (main.gd) owns all state; these functions only read it and call its methods.

const Look = preload("res://scripts/kit/skin.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const CardFace = preload("res://scripts/kit/card_face.gd")

# Palette and rules constants mirror main.gd (DESIGN.md tokens).
const CREAM := Color("#FFFBF2")
const INK := Color("#2A1E17")
const COBALT := Color("#2D5DA8")
const CRANBERRY := Color("#A12F3F")
const MAPLE := Color("#E5BE86")
const MAPLE_DEEP := Color("#B98B52")
const GOLD := Color("#E8B04A")
const GOLD_EDGE := Color("#9C6A1C")
const SHADOW := Color(0, 0, 0, 0.4)
const GOAL := 121
const SKUNK_LINE := 91

var host = null


func _init(h) -> void:
	host = h


func close_sheets() -> void:
	var layer: Control = host.sheet_layer
	for c in layer.get_children():
		layer.remove_child(c)
		c.queue_free()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _sheet(scrollable: bool = true) -> VBoxContainer:
	close_sheets()
	var layer: Control = host.sheet_layer
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.5)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			close_sheets())
	layer.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.box(CREAM, 18, MAPLE_DEEP, 1, SHADOW, 24, Vector2(0, 8), Vector4(20, 20, 20, 20)))
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_left = 10
	panel.offset_right = -10
	panel.offset_bottom = -10
	layer.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if scrollable:
		var sc := ScrollContainer.new()
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.custom_minimum_size = Vector2(0, minf(host.get_viewport_rect().size.y * 0.7, 640.0))
		panel.add_child(sc)
		sc.add_child(v)
	else:
		panel.add_child(v)
	if not host.motion.reduced_motion and host.is_inside_tree():
		panel.modulate.a = 0.0
		host.create_tween().tween_property(panel, "modulate:a", 1.0, 0.18)
	return v


func _sheet_button(parent: Node, text: String, cb: Callable, primary: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 52)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fill := GOLD if primary else MAPLE
	Look.dress(b, {"normal": Look.key(fill, 12, GOLD_EDGE if primary else MAPLE_DEEP, 3),
		"hover": Look.key(fill.lightened(0.1), 12, INK, 3), "pressed": Look.box(GOLD_EDGE, 12, GOLD_EDGE, 1),
		"focus": Look.focus_ring(INK, 12), "ink": INK}, host.f_ui_bold, 18)
	b.pressed.connect(func() -> void:
		host.motion.press(b)
		cb.call())
	parent.add_child(b)
	return b


func open_menu() -> void:
	var v := _sheet()
	Look.label(v, "Cribbage Table", host.f_title, 28, INK)
	Look.label(v, "Race to 121 against a patient computer. Choose two cards for the crib, then play cards without going past 31. Every point is counted on screen, one line at a time. Tap a card to choose it, then press Play card.", host.f_ui, 18, INK)
	if host.record_line() != "":
		Look.label(v, host.record_line(), host.f_ui_bold, 18, INK)
	var rm := CheckButton.new()
	rm.text = "Reduce motion"
	rm.name = "ReduceMotionToggle"
	rm.button_pressed = host.reduced_motion
	rm.add_theme_font_override("font", host.f_ui_bold)
	rm.add_theme_font_size_override("font_size", 18)
	rm.add_theme_color_override("font_color", INK)
	rm.custom_minimum_size.y = 48
	Look.dress_switch(rm, COBALT, MAPLE_DEEP, CREAM)
	rm.toggled.connect(func(on: bool) -> void:
		host.reduced_motion = on
		host.motion.reduced_motion = on
		host.persist())
	v.add_child(rm)
	v.add_child(_switch("FourColourToggle", "Four-colour suits", host.four_colour, func(on: bool) -> void:
		host.four_colour = on
		host.look["four_color"] = on
		for f in host.faces.values():
			(f as CardFace).queue_redraw()
		host.persist()))
	v.add_child(_switch("TeachToggle", "Practice hints", host.teach, func(on: bool) -> void:
		host.teach = on
		host.persist()
		host.render()))
	Feedback.attach_toggles(host)
	Look.label(v, "Practice hints: during the deal, see what the computer would throw to the crib; while pegging, get a suggested card and the reason. Off by default.", host.f_ui, 16, INK)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	_sheet_button(row, "New game", func() -> void:
		close_sheets()
		host.restart())
	_sheet_button(row, "Replay tips", func() -> void:
		host.coach_step = 0
		close_sheets()
		host.persist()
		host.render())
	Look.label(v, "No ads, no account. Plays offline. Sends anonymous usage statistics (you can switch this off).", host.f_ui, 16, Color("#5A4636"))
	_sheet_button(v, "Close", close_sheets)


func _switch(node_name: String, text: String, on: bool, cb: Callable) -> CheckButton:
	var cb_node := CheckButton.new()
	cb_node.name = node_name
	cb_node.text = text
	cb_node.button_pressed = on
	cb_node.add_theme_font_override("font", host.f_ui_bold)
	cb_node.add_theme_font_size_override("font_size", 18)
	cb_node.add_theme_color_override("font_color", INK)
	cb_node.custom_minimum_size.y = 48
	Look.dress_switch(cb_node, COBALT, MAPLE_DEEP, CREAM)
	cb_node.toggled.connect(cb)
	return cb_node


func show_win() -> void:
	var w: int = host.winner()
	if w < 0:
		return
	var loser := 1 - w
	var scores: Array = host.scores
	var v := _sheet(false)
	var title := Look.label(v, "%s won" % host.who(w), host.f_title, 32, INK, HORIZONTAL_ALIGNMENT_CENTER)
	title.accessibility_name = "%s won the match" % host.who(w)
	var summary := "%s won %d–%d · best hand %d" % [host.who(w), scores[w], scores[loser], host.best_hand]
	if scores[loser] < SKUNK_LINE:
		summary += ". Skunk: the loser finished under 91."
	Look.label(v, summary, host.f_ui_bold, 18, INK, HORIZONTAL_ALIGNMENT_CENTER)
	if host.matches_played > 0:
		Look.label(v, "Match %d at this table." % host.matches_played, host.f_ui, 16, INK, HORIZONTAL_ALIGNMENT_CENTER)
	var nx := _sheet_button(v, "New game", _new_game_from_sheet, true)
	nx.grab_focus.call_deferred()
	_sheet_button(v, "View the board", close_sheets)
	if not host.motion.reduced_motion:
		host.motion.sweep([host.score_you_box, host.score_cpu_box], GOLD)
		host.motion.celebrate(host.fx_layer, host.board.get_global_rect().get_center(), [COBALT, GOLD, CREAM, CRANBERRY])
		Feedback.play("solve", host)


func _new_game_from_sheet() -> void:
	close_sheets()
	host.restart()
