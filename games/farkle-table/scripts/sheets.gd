extends RefCounted
## Sheets for Farkle Table: the Menu (settings, opponents, race length, history,
## how to play), the win card and the new-table confirmation. Reads and writes
## game state through `g` (main.gd); owns only sheet nodes.

const P = preload("res://scripts/palette.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")

var g: Control
var sheet_layer: Control


func _init(owner: Control) -> void:
	g = owner


func close_all() -> void:
	for c in sheet_layer.get_children():
		sheet_layer.remove_child(c)
		c.queue_free()
	sheet_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE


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
	panel.add_theme_stylebox_override("panel", Look.box(P.FELT_DEEP, 18, P.BRASS_EDGE, 2, P.SHADOW, 24, Vector2(0, 8), Vector4(18, 18, 18, 18)))
	if bottom:
		panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
		panel.offset_left = 10
		panel.offset_right = -10
		panel.offset_bottom = -10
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
	var l := Look.label(parent, text, g.f_ui_bold, 16, P.CHALK)
	l.uppercase = true
	return l


func open_menu(animate: bool = true) -> void:
	var v := _sheet(true, animate)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(0, minf(g.get_viewport_rect().size.y * 0.72, 620.0))
	v.add_child(sc)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 12)
	sc.add_child(inner)
	var f_ui: Font = g.f_ui
	var f_ui_bold: Font = g.f_ui_bold
	var table = g.table
	Look.label(inner, "Table settings", g.f_display, 30, P.IVORY)
	var rm := CheckButton.new()
	rm.text = "Reduce motion"
	rm.name = "ReduceMotionToggle"
	rm.button_pressed = g.reduced_motion
	rm.add_theme_font_override("font", f_ui_bold)
	rm.add_theme_font_size_override("font_size", 18)
	rm.add_theme_color_override("font_color", P.IVORY)
	rm.custom_minimum_size.y = 48
	Look.dress_switch(rm, P.BRASS, Color("#4D6B5E"), P.IVORY)
	rm.toggled.connect(set_reduced_motion)
	inner.add_child(rm)
	Feedback.attach_toggles(g)
	_caps(inner, "Opponents")
	var modes := HBoxContainer.new()
	modes.add_theme_constant_override("separation", 8)
	inner.add_child(modes)
	table.btn(modes, "Solo", pick_mode.bind(true), "plain", g.next_cpu, 18)
	table.btn(modes, "Two players", pick_mode.bind(false), "plain", not g.next_cpu, 18)
	_caps(inner, "Race to")
	var lengths := HBoxContainer.new()
	lengths.add_theme_constant_override("separation", 8)
	inner.add_child(lengths)
	table.btn(lengths, "Quick · 3,000", pick_target.bind(3000), "plain", g.next_target == 3000, 18)
	table.btn(lengths, "Classic · 10,000", pick_target.bind(10000), "plain", g.next_target == 10000, 18)
	_caps(inner, "Computer temperament")
	var bots := HBoxContainer.new()
	bots.add_theme_constant_override("separation", 8)
	inner.add_child(bots)
	for i in 3:
		table.btn(bots, ["Careful", "Steady", "Bold"][i], pick_personality.bind(i), "plain", g.personality == i, 17)
	table.btn(inner, "Show roll odds: " + ("On" if g.show_odds else "Off"), toggle_odds, "plain", g.show_odds, 18)
	if g.confirm_reset:
		Look.label(inner, "Starting a new table replaces this match. Confirm only if that is what you want.", f_ui, 17, P.IVORY)
	table.btn(inner, "Confirm new table" if g.confirm_reset else "Start new table", menu_new_table, "primary", true, 20)
	_caps(inner, "Last 5 matches")
	if g.matches.is_empty():
		Look.label(inner, "No finished matches yet.", f_ui, 16, P.CHALK)
	for line in g.matches:
		Look.label(inner, line, f_ui, 16, P.IVORY)
	Look.label(inner, "Best single turn: %s" % P.fmt(g.best_turn), f_ui_bold, 16, P.IVORY)
	Look.label(inner, "Wins: Cora %d · Sam %d · Ben %d" % [g.wins[0], g.wins[1], g.wins[2]], f_ui_bold, 16, P.IVORY)
	Look.label(inner, ("Quickest win: %d turns" % g.fewest_turns) if g.fewest_turns > 0 else "Quickest win: none yet", f_ui, 16, P.CHALK)
	_caps(inner, "Recent turns")
	var journal: Array = g.journal
	if journal.is_empty():
		Look.label(inner, "Turns you finish will appear here.", f_ui, 16, P.CHALK)
	for i in range(journal.size() - 1, maxi(-1, journal.size() - 6), -1):
		Look.label(inner, journal[i], f_ui, 16, P.CHALK)
	_caps(inner, "How to play")
	Look.label(inner, P.HOW_TO, f_ui, 17, P.CHALK)
	table.btn(inner, "Replay tips", replay_tips, "plain", false, 17)
	Look.label(inner, "No ads, no account. Plays offline. Sends anonymous usage statistics (you can switch this off).", f_ui, 16, P.CHALK)
	table.btn(v, "Close", close_all, "plain", false, 18)


func set_reduced_motion(on: bool) -> void:
	g.reduced_motion = on
	g.motion.reduced_motion = on
	g.persist()


func pick_mode(solo: bool) -> void:
	g.next_cpu = solo
	g.confirm_reset = false
	open_menu(false)


func pick_target(v: int) -> void:
	g.next_target = v
	g.confirm_reset = false
	open_menu(false)


func pick_personality(i: int) -> void:
	g.personality = i
	g.persist()
	g.render()
	open_menu(false)


func toggle_odds() -> void:
	g.show_odds = not g.show_odds
	g.persist()
	g.render()
	open_menu(false)


func replay_tips() -> void:
	g.coach_step = 0
	close_all()
	g.persist()
	g.render()


func menu_new_table() -> void:
	if not g.confirm_reset and not g.done() and (g.scores[0] + g.scores[1] + g.points > 0 or not g.dice.is_empty()):
		g.confirm_reset = true
		open_menu(false)
		return
	g.target = g.next_target
	close_all()
	g.restart(g.next_cpu)


# ── ceremony ────────────────────────────────────────────────────────────────
## Win moment: plaque pops, brass and ivory burst, then the win card after 0.75 s.
func ceremony() -> void:
	if not g.is_inside_tree():
		show_win()
		return
	var w: int = 0 if g.scores[0] >= g.target else 1
	var plaques: Array = g.table.plaques
	g.motion.pop(plaques[w], 1.0)
	g.motion.celebrate(g.fx_layer, plaques[w].get_global_rect().get_center(), [P.BRASS, P.IVORY, P.EMBER, P.FELT.lightened(0.25)])
	g.motion.sweep(g.table.visible_slots(), Color(1.0, 0.93, 0.7))
	var t := g.get_tree().create_timer(0.0 if g.reduced_motion else 0.75)
	t.timeout.connect(show_win)


func show_win() -> void:
	if not g.done() or g.win_shown:
		return
	g.win_shown = true
	var w: int = 0 if g.scores[0] >= g.target else 1
	var v := _sheet(false)
	Look.label(v, "%s won the table" % g.player_name(w), g.f_display, 30, P.IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	var turns: int = g.turns
	Look.label(v, "%s to %s · %d turn%s" % [P.fmt(g.scores[w]), P.fmt(g.scores[1 - w]), turns, "" if turns == 1 else "s"], g.f_ui_bold, 18, P.CHALK, HORIZONTAL_ALIGNMENT_CENTER)
	if g.last_milestone != "":
		# Same ivory as the win title on this card, so its contrast is already set there.
		Look.label(v, g.last_milestone, g.f_ui_bold, 18, P.IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	var again: Button = g.table.btn(row, "Play again", g.play_again, "primary", true, 20)
	again.grab_focus.call_deferred()
	g.table.btn(row, "Menu", open_menu, "plain", false, 18)
