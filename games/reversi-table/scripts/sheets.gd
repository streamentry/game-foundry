extends RefCounted
## Sheets for Reversi Table: the Menu (opponent, two players, table settings, how to play), the
## new-game confirmation, the "?" help sheet and the result card. Reads and writes game state
## through `g` (main.gd); owns only sheet nodes.

const P = preload("res://scripts/palette.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const HelpSheet = preload("res://scripts/help_sheet.gd")

var g: Control
var sheet_layer: Control
## The control that had focus when the help sheet opened; closing any sheet gives it back.
var _return_focus: Control = null


func _init(owner: Control) -> void:
	g = owner


## A plain or primary key-style button with a 48 px minimum and an 18 px label.
static func make_button(parent: Node, text: String, cb: Callable, primary: bool, min_size: Vector2, font: Font) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var states: Dictionary
	if primary:
		states = {"normal": Look.key(P.PERSIMMON, 14, P.BONE, 3),
			"hover": Look.key(Color("#F08F5C"), 14, P.BONE, 3),
			"pressed": Look.key(Color("#D06C36"), 14, P.BONE, 1),
			"disabled": Look.box(P.EDGE, 14, P.EDGE, 1),
			"focus": Look.focus_ring(P.LAMP, 14), "ink": P.INK, "ink_disabled": P.SMOKE}
	else:
		states = {"normal": Look.key(P.WALNUT_DEEP, 14, P.EDGE, 2),
			"hover": Look.key(Color("#34291F"), 14, P.EDGE, 2),
			"pressed": Look.key(Color("#1A1411"), 14, P.EDGE, 1),
			"disabled": Look.box(P.WALNUT, 14, P.EDGE, 1),
			"focus": Look.focus_ring(P.LAMP, 14), "ink": P.BONE, "ink_disabled": Color("#9C8F80")}
	Look.dress(b, states, font, 18)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


## Removes every sheet. Gives focus back to the control that opened the help sheet, if any,
## whichever way the sheet closed (Close, a tap outside, or a new sheet).
func close_all() -> void:
	for c in sheet_layer.get_children():
		sheet_layer.remove_child(c)
		c.queue_free()
	sheet_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var back := _return_focus
	_return_focus = null
	if back != null and is_instance_valid(back) and back.is_visible_in_tree():
		back.grab_focus()


func _on_dim_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		close_all()


func _sheet(bottom: bool, animate: bool = true) -> VBoxContainer:
	close_all()
	sheet_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.5)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(_on_dim_input)
	sheet_layer.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.box(P.WALNUT_DEEP, 18, P.EDGE, 1, P.SHADOW, 24, Vector2(0, 8), Vector4(18, 18, 18, 18)))
	if bottom:
		panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
		panel.offset_left = 8
		panel.offset_right = -8
		panel.offset_bottom = -8
	else:
		panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
		panel.grow_vertical = Control.GROW_DIRECTION_BOTH
		panel.custom_minimum_size = Vector2(minf(g.get_viewport_rect().size.x - 32, 420), 0)
	sheet_layer.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	if animate and not g.reduced_motion and g.is_inside_tree():
		panel.modulate.a = 0.0
		g.create_tween().tween_property(panel, "modulate:a", 1.0, 0.18)
	return v


func _caps(parent: Node, text: String) -> void:
	var l := Look.label(parent, text, g.f_ui_bold, 16, P.LAMP)
	l.uppercase = true


func _switch(parent: Node, node_name: String, text: String, on: bool, on_toggled: Callable) -> CheckButton:
	var sw := CheckButton.new()
	sw.text = text
	sw.name = node_name
	sw.button_pressed = on
	sw.add_theme_font_override("font", g.f_ui_bold)
	sw.add_theme_font_size_override("font_size", 18)
	sw.add_theme_color_override("font_color", P.BONE)
	sw.custom_minimum_size.y = 48
	Look.dress_switch(sw, P.PERSIMMON, P.SWITCH_OFF, P.BONE)
	sw.toggled.connect(on_toggled)
	parent.add_child(sw)
	return sw


func open_menu(animate: bool = true) -> void:
	var v := _sheet(true, animate)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(0, minf(g.get_viewport_rect().size.y * 0.72, 640.0))
	v.add_child(sc)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 12)
	sc.add_child(inner)
	Look.label(inner, "Table settings", g.f_display, 30, P.BONE)
	_caps(inner, "Opponent")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	inner.add_child(row)
	for i in 3:
		var b := make_button(row, P.NEIGHBOURS[i], g.pick_neighbour.bind(i), not g.next_two and g.next_opponent == i, Vector2(0, 52), g.f_ui_bold)
		b.accessibility_name = "%s, %s" % [P.NEIGHBOURS[i], P.TEMPERAMENTS[i]]
	var two := make_button(inner, "Two players · one phone", g.pick_two_player, g.next_two, Vector2(0, 52), g.f_ui_bold)
	two.accessibility_name = "Two players on one phone"
	var note := "Changes start with your next game. This game is two players." if g.two_player \
		else "Changes start with your next game. This game is against %s." % P.name_of(g.opponent)
	Look.label(inner, note, g.f_ui, 16, P.SMOKE)
	_caps(inner, "Table")
	_switch(inner, "ShowLegalToggle", "Show legal moves", g.legal_dots, g.set_legal_dots)
	_switch(inner, "ShowArrowsToggle", "Show flip arrows on hints", g.flip_arrows, g.set_flip_arrows)
	_switch(inner, "ReduceMotionToggle", "Reduce motion", g.reduced_motion, g.set_reduced_motion)
	# Sound, Vibration, Larger text, High contrast and the telemetry switch follow the motion switch.
	Feedback.attach_toggles(g)
	Look.label(inner, "English only in this build.", g.f_ui, 16, P.SMOKE)
	_caps(inner, "How to play")
	Look.label(inner, P.HOW_TO, g.f_ui, 17, P.SMOKE)
	make_button(inner, "Replay tips", g.replay_tips, false, Vector2(0, 48), g.f_ui_bold)
	make_button(inner, "New game", confirm_new_game, false, Vector2(0, 48), g.f_ui_bold)
	Look.label(inner, P.NO_ADS, g.f_ui, 16, P.SMOKE)
	make_button(v, "Close", close_all, false, Vector2(0, 48), g.f_ui_bold)


func confirm_new_game() -> void:
	var v := _sheet(false, true)
	Look.label(v, P.NEW_GAME_CONFIRM, g.f_ui, 18, P.BONE)
	make_button(v, "Start new game", g.new_game_confirmed, true, Vector2(0, 52), g.f_ui_bold)
	make_button(v, "Keep playing", close_all, false, Vector2(0, 52), g.f_ui_bold)


## The "?" help sheet: how to play, the key for the board's marks and the last hint's "Why?".
## return_focus is the control that had focus before the sheet opened.
func show_help(why_text: String, return_focus: Control) -> void:
	var v := _sheet(false, true)
	_return_focus = return_focus if is_instance_valid(return_focus) else null
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(0, minf(g.get_viewport_rect().size.y * 0.72, 560.0))
	v.add_child(sc)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 12)
	sc.add_child(inner)
	HelpSheet.fill(inner, g, why_text)
	var close := make_button(v, "Close", g.close_help, true, Vector2(0, 52), g.f_ui_bold)
	close.name = "HelpClose"
	close.accessibility_name = "Close"
	close.grab_focus()


## Result card. res is "ink", "bone" or "draw"; ink and bone are the final disc counts.
func show_result(res: String, ink: int, bone: int) -> void:
	var v := _sheet(false, true)
	var head := "A draw"
	var score := "%d–%d" % [ink, bone]
	if res == "ink":
		head = "You won" if not g.two_player else "Ink won"
	elif res == "bone":
		head = "%s won" % (P.colour(-1) if g.two_player else P.name_of(g.opponent))
		score = "%d–%d" % [bone, ink]
	Look.label(v, "%s %s" % [head, score], g.f_display, 30, P.BONE)
	Look.label(v, P.VARIANT, g.f_ui, 18, P.SMOKE)
	make_button(v, "Play again", g.new_game_confirmed, true, Vector2(0, 52), g.f_ui_bold)
	var secondary := "Menu" if g.two_player else "Choose a neighbour"
	make_button(v, secondary, open_menu.bind(false), false, Vector2(0, 52), g.f_ui_bold)
