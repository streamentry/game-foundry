extends RefCounted
## Sheets for Checkers Porch: the Menu (settings, neighbours, records, how to play), the
## result card and the new-game confirmation. Reads and writes game state through `g`
## (main.gd); owns only sheet nodes.

const P = preload("res://scripts/palette.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Ledger = preload("res://scripts/ledger.gd")
const HelpSheet = preload("res://scripts/help_sheet.gd")

var g: Control
var sheet_layer: Control
## The control that had focus when the help sheet opened; closing any sheet gives it back.
var _return_focus: Control = null


func _init(owner: Control) -> void:
	g = owner


## A plain or primary key-style button with a 48 px minimum and 18 px label.
static func make_button(parent: Node, text: String, cb: Callable, primary: bool, min_size: Vector2, font: Font) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var states: Dictionary
	if primary:
		states = {"normal": Look.key(P.BRASS, 14, P.BRASS_EDGE, 3),
			"hover": Look.key(P.LANTERN, 14, P.BRASS_EDGE, 3),
			"pressed": Look.key(Color("#D39E33"), 14, P.BRASS_EDGE, 1),
			"disabled": Look.box(P.HAINT, 14, P.EDGE, 1),
			"focus": Look.focus_ring(P.IVORY, 14), "ink": P.INK, "ink_disabled": P.MIST}
	else:
		states = {"normal": Look.key(P.HAINT_DEEP, 14, P.EDGE, 2),
			"hover": Look.key(Color("#2F4C5F"), 14, P.EDGE, 2),
			"pressed": Look.key(Color("#1B2C39"), 14, P.EDGE, 1),
			"disabled": Look.box(P.HAINT, 14, P.EDGE, 1),
			"focus": Look.focus_ring(P.LANTERN, 14), "ink": P.IVORY, "ink_disabled": Color("#9FB0BA")}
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
	panel.add_theme_stylebox_override("panel", Look.box(P.HAINT_DEEP, 18, P.EDGE, 1, P.SHADOW, 24, Vector2(0, 8), Vector4(18, 18, 18, 18)))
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


func _caps(parent: Node, text: String) -> Label:
	var l := Look.label(parent, text, g.f_ui_bold, 16, P.LANTERN)
	l.uppercase = true
	return l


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
	Look.label(inner, "Porch settings", g.f_display, 30, P.IVORY)
	var rm := CheckButton.new()
	rm.text = "Reduce motion"
	rm.name = "ReduceMotionToggle"
	rm.button_pressed = g.reduced_motion
	rm.add_theme_font_override("font", g.f_ui_bold)
	rm.add_theme_font_size_override("font_size", 18)
	rm.add_theme_color_override("font_color", P.IVORY)
	rm.custom_minimum_size.y = 48
	Look.dress_switch(rm, P.BRASS, Color("#4D6B5E"), P.IVORY)
	rm.toggled.connect(g.set_reduced_motion)
	inner.add_child(rm)
	Feedback.attach_toggles(g)
	var jumps := CheckButton.new()
	jumps.text = "Jumps are required"
	jumps.name = "JumpsRequiredToggle"
	jumps.button_pressed = g.jumps_required
	jumps.add_theme_font_override("font", g.f_ui_bold)
	jumps.add_theme_font_size_override("font_size", 18)
	jumps.add_theme_color_override("font_color", P.IVORY)
	jumps.custom_minimum_size.y = 48
	Look.dress_switch(jumps, P.BRASS, Color("#4D6B5E"), P.IVORY)
	jumps.toggled.connect(g.set_jumps_required)
	inner.add_child(jumps)
	Look.label(inner, "Off plays casual checkers: a jump is optional.", g.f_ui, 16, P.MIST)
	var risk := CheckButton.new()
	risk.text = "Show pieces at risk"
	risk.name = "ShowRiskToggle"
	risk.button_pressed = g.show_risk
	risk.add_theme_font_override("font", g.f_ui_bold)
	risk.add_theme_font_size_override("font_size", 18)
	risk.add_theme_color_override("font_color", P.IVORY)
	risk.custom_minimum_size.y = 48
	Look.dress_switch(risk, P.BRASS, Color("#4D6B5E"), P.IVORY)
	risk.toggled.connect(g.set_show_risk)
	inner.add_child(risk)
	Look.label(inner, "Marks your pieces that could be jumped next turn.", g.f_ui, 16, P.MIST)
	_caps(inner, "Next game against")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	inner.add_child(row)
	for i in 3:
		var b := make_button(row, P.NEIGHBOURS[i], g.pick_neighbour.bind(i), g.next_opponent == i and not g.next_two_player, Vector2(0, 52), g.f_ui_bold)
		b.accessibility_name = "%s, %s" % [P.NEIGHBOURS[i], P.TEMPERAMENTS[i]]
	var two := make_button(inner, "Two players · one phone", g.pick_two_player, g.next_two_player, Vector2(0, 52), g.f_ui_bold)
	two.accessibility_name = "Two players on one phone"
	if g.two_player:
		Look.label(inner, "Changes start with your next game. This game is two players.", g.f_ui, 16, P.MIST)
	else:
		Look.label(inner, "Changes start with your next game. This game is against %s." % P.name_of(g.opponent), g.f_ui, 16, P.MIST)
	_caps(inner, "Records")
	for i in 3:
		Look.label(inner, "%s: %d wins, %d losses, %d draws. %s" % [P.NEIGHBOURS[i], g.wins[i], g.losses[i], g.draws[i],
			("Quickest win %d moves." % g.fewest[i]) if g.fewest[i] > 0 else "No quick win yet."], g.f_ui, 16, P.IVORY)
	_caps(inner, "Porch ledger")
	var got: Array = Ledger.earned(g.wins, g.best_kings)
	for id in Ledger.IDS:
		var done: bool = got.has(id)
		var text := ("Done: " if done else "Not yet: ") + String(Ledger.TITLES[id])
		Look.label(inner, text, g.f_ui, 16, P.IVORY if done else P.MIST)
	_caps(inner, "How to play")
	Look.label(inner, P.HOW_TO, g.f_ui, 17, P.MIST)
	make_button(inner, "Replay tips", g.replay_tips, false, Vector2(0, 48), g.f_ui_bold)
	make_button(inner, "New game", confirm_new_game, false, Vector2(0, 48), g.f_ui_bold)
	Look.label(inner, P.NO_ADS, g.f_ui, 16, P.MIST)
	make_button(v, "Close", close_all, false, Vector2(0, 48), g.f_ui_bold)


func confirm_new_game() -> void:
	var v := _sheet(false, true)
	Look.label(v, P.NEW_GAME_CONFIRM, g.f_ui, 18, P.IVORY)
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


func show_result(res: String, moves: int, kings: int, opp: String, fresh: Array = [], next_i: int = -1) -> void:
	var v := _sheet(false, true)
	var head := "You won."
	var line := "You won in %s · %s crowned." % [_plural(moves, "move"), _plural(kings, "king")]
	if res == "loss":
		head = "%s won this one." % opp
		line = "%s took this game. Try a different plan next time." % opp
	elif res == "draw":
		head = "A draw."
		line = "Neither side could break through. You can play on or start again."
	Look.label(v, head, g.f_display, 30, P.IVORY)
	Look.label(v, line, g.f_ui, 18, P.MIST)
	if not fresh.is_empty():
		var names: Array = []
		for id in fresh:
			names.append(String(Ledger.TITLES[id]))
		Look.label(v, "New on the ledger: %s." % ", ".join(PackedStringArray(names)), g.f_ui, 18, P.LANTERN)
	if next_i >= 0:
		make_button(v, "Play %s next" % P.NEIGHBOURS[next_i], g.play_next.bind(next_i), true, Vector2(0, 52), g.f_ui_bold)
		make_button(v, "Play again", g.new_game_confirmed, false, Vector2(0, 52), g.f_ui_bold)
	else:
		make_button(v, "Play again", g.new_game_confirmed, true, Vector2(0, 52), g.f_ui_bold)
	make_button(v, "Choose a neighbour", open_menu.bind(false), false, Vector2(0, 52), g.f_ui_bold)


## Result card for a two-player game: res is "dark", "light" or "draw"; plies counts moves made.
func show_two_result(res: String, plies: int) -> void:
	var v := _sheet(false, true)
	var head := "A draw."
	var line := "Neither side could break through. You can play on or start again."
	if res == "dark" or res == "light":
		head = "%s wins." % ("Dark" if res == "dark" else "Light")
		line = "%s in %s." % [head.trim_suffix("."), _plural(plies, "move")]
	Look.label(v, head, g.f_display, 30, P.IVORY)
	Look.label(v, line, g.f_ui, 18, P.MIST)
	make_button(v, "Play again", g.new_game_confirmed, true, Vector2(0, 52), g.f_ui_bold)
	make_button(v, "Choose an opponent", open_menu.bind(false), false, Vector2(0, 52), g.f_ui_bold)


static func _plural(n: int, word: String) -> String:
	return "%d %s%s" % [n, word, "" if n == 1 else "s"]
