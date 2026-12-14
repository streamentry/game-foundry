extends RefCounted
## Sheets for Yatzy Veranda: the Settings menu (game choice, names, records, how to
## play), the zero-score confirmation and the game-over card. Reads and writes game
## state through `g` (main.gd); owns only sheet nodes.

const P = preload("res://scripts/palette.gd")
const R = preload("res://scripts/rules.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")

const HelpSheet = preload("res://scripts/help_sheet.gd")

var g: Control
var sheet_layer: Control
var _return_focus: Control = null


func _init(owner: Control) -> void:
	g = owner


## A tappable key. kind: "primary" (filled terracotta), "plain" or "choice"
## (the selected option of a pair).
static func make_button(text: String, cb: Callable, kind: String = "plain", selected: bool = false, size: int = 18) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 48)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_ALL
	var ring := Look.focus_ring(P.INK, 14)
	var states: Dictionary
	if kind == "primary":
		states = {
			"normal": Look.key(P.TERRA_DEEP, 14, P.TERRA_DEEP.darkened(0.3), 3),
			"hover": Look.key(P.TERRA_DEEP.lightened(0.08), 14, P.TERRA_DEEP.darkened(0.3), 3),
			"pressed": Look.box(P.TERRA_DEEP.darkened(0.15), 14, P.TERRA_DEEP.darkened(0.3), 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(14, 10, 14, 10)),
			"disabled": Look.box(P.CARD_ALT, 14, Color(0.31, 0.2, 0.1, 0.2), 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(14, 10, 14, 10)),
			"focus": ring,
			"ink": P.WHITE,
			"ink_disabled": P.PENCIL,
		}
	elif selected:
		states = {
			"normal": Look.box(P.CARD_ALT, 14, P.TERRACOTTA, 3, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(12, 8, 12, 8)),
			"hover": Look.box(P.CARD_ALT.darkened(0.04), 14, P.TERRACOTTA, 3, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(12, 8, 12, 8)),
			"pressed": Look.box(P.CARD_ALT.darkened(0.08), 14, P.TERRACOTTA, 3, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(12, 8, 12, 8)),
			"focus": ring,
			"ink": P.INK,
		}
	else:
		states = {
			"normal": Look.box(P.CARD, 14, Color(0.31, 0.2, 0.1, 0.3), 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(12, 8, 12, 8)),
			"hover": Look.box(P.CARD_ALT, 14, Color(0.31, 0.2, 0.1, 0.4), 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(12, 8, 12, 8)),
			"pressed": Look.box(P.CARD_ALT, 14, P.TERRACOTTA, 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(12, 8, 12, 8)),
			"disabled": Look.box(P.LINEN, 14, Color(0.31, 0.2, 0.1, 0.15), 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(12, 8, 12, 8)),
			"focus": ring,
			"ink": P.INK,
			"ink_disabled": P.PENCIL,
		}
	Look.dress(b, states, null, size)
	b.pressed.connect(cb)
	return b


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
	dim.color = Color(0.1, 0.07, 0.05, 0.5)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(_on_dim_input)
	sheet_layer.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.box(P.LINEN, 20, P.TRAY_EDGE, 2, P.SHADOW, 24,
		Vector2(0, 8), Vector4(18, 18, 18, 18)))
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
		panel.custom_minimum_size = Vector2(minf(g.get_viewport_rect().size.x - 32, 380), 0)
	sheet_layer.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	if animate and not g.reduced_motion and g.is_inside_tree():
		panel.modulate.a = 0.0
		g.create_tween().tween_property(panel, "modulate:a", 1.0, 0.18)
	return v


func _caps(parent: Node, text: String) -> Label:
	var l := Look.label(parent, text, g.f_ui_bold, 16, P.PENCIL)
	l.uppercase = true
	return l


func _pick_row(parent: VBoxContainer, items: Array) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	for item in items:
		row.add_child(make_button(String(item[0]), item[1], "plain", bool(item[2]), 17))


func open_menu(animate: bool = true) -> void:
	var v := _sheet(true, animate)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(0, minf(g.get_viewport_rect().size.y * 0.72, 640.0))
	v.add_child(sc)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 10)
	sc.add_child(inner)
	Look.label(inner, "Settings", g.f_display, 28, P.TERRACOTTA)
	_reduce_motion_switch(inner)
	Feedback.attach_toggles(g)
	_caps(inner, "Opponent")
	for m in range(3):
		var on: bool = g.pending_mode == m
		inner.add_child(make_button(P.MODE_NAMES[m], g.set_pending_mode.bind(m), "choice" if on else "plain", on, 18))
	_caps(inner, "Scoring")
	_pick_row(inner, [["Classic · 13 boxes", g.set_pending_style.bind(R.CLASSIC), g.pending_style == R.CLASSIC],
		["Nordic · 15 boxes", g.set_pending_style.bind(R.NORDIC), g.pending_style == R.NORDIC]])
	if g.pending_mode == P.MODE_PASS:
		_caps(inner, "Player names")
		_name_field(inner, 0, "First player")
		_name_field(inner, 1, "Second player")
	if g.confirm_new:
		Look.label(inner, "Starting a new game replaces this one. Confirm only if that is what you want.", g.f_ui, 17, P.INK)
	inner.add_child(make_button("Confirm new game" if g.confirm_new else "Start new game", g.start_pending, "primary", false, 20))
	_caps(inner, "Records")
	Look.label(inner, "Best Classic: %s · Best Nordic: %s" % [_best_text(0), _best_text(1)], g.f_ui_bold, 16, P.INK)
	Look.label(inner, "Games finished: %d" % g.games, g.f_ui, 16, P.INK)
	Look.label(inner, "Against Maren: %d won, %d lost" % [g.wins, g.losses], g.f_ui, 16, P.INK)
	_caps(inner, "How to play")
	Look.label(inner, P.HOW_TO, g.f_ui, 16, P.INK)
	inner.add_child(make_button("Replay tips", g.replay_tips, "plain", false, 18))
	Look.label(inner, P.FOOTER, g.f_ui, 16, P.PENCIL)
	v.add_child(make_button("Close", close_all, "plain", false, 18))


## The "?" help sheet: rules in three drawn steps, a key to every mark, and "Why?" for the
## underlined box. `return_focus` is given focus again when the sheet closes.
func open_help(return_focus: Control = null) -> void:
	var v := _sheet(true, true)
	_return_focus = return_focus if is_instance_valid(return_focus) else null
	var sc := ScrollContainer.new()
	sc.name = "HelpScroll"
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(0, minf(g.get_viewport_rect().size.y * 0.7, 620.0))
	v.add_child(sc)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 10)
	sc.add_child(inner)
	HelpSheet.fill(inner, g, g.why_text())
	var close := make_button("Close", close_all, "plain", false, 18)
	close.name = "HelpClose"
	v.add_child(close)


func _reduce_motion_switch(inner: VBoxContainer) -> void:
	var rm := CheckButton.new()
	rm.text = "Reduce motion"
	rm.name = "ReduceMotionToggle"
	rm.button_pressed = g.reduced_motion
	rm.add_theme_font_override("font", g.f_ui_bold)
	rm.add_theme_font_size_override("font_size", 18)
	rm.add_theme_color_override("font_color", P.INK)
	rm.custom_minimum_size.y = 48
	Look.dress_switch(rm, P.SAGE, Color("#8C8077"), P.WHITE)
	rm.toggled.connect(g.set_reduced_motion)
	inner.add_child(rm)


func _name_field(parent: Node, i: int, label: String) -> void:
	var le := LineEdit.new()
	le.text = String(g.names[i])
	le.placeholder_text = label
	le.max_length = P.MAX_NAME
	le.custom_minimum_size = Vector2(0, 48)
	le.accessibility_name = "%s name" % label
	le.add_theme_font_size_override("font_size", 18)
	le.add_theme_color_override("font_color", P.INK)
	le.add_theme_stylebox_override("normal", Look.box(P.CARD, 12, Color(0.31, 0.2, 0.1, 0.35), 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(12, 8, 12, 8)))
	le.add_theme_stylebox_override("focus", Look.focus_ring(P.INK, 12))
	le.text_submitted.connect(func(t: String) -> void: g.rename_player(i, t))
	le.focus_exited.connect(func() -> void: g.rename_player(i, le.text))
	parent.add_child(le)


func _best_text(style: int) -> String:
	var b: int = int(g.best[style])
	return str(b) if b > 0 else "none yet"


func confirm_zero(box: String) -> void:
	var v := _sheet(false)
	Look.label(v, "Score zero in %s?" % R.box_name(box), g.f_display, 26, P.TERRACOTTA, HORIZONTAL_ALIGNMENT_CENTER)
	Look.label(v, "The box will be filled with 0. You can undo it until the next roll.", g.f_ui, 17, P.INK)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	row.add_child(make_button("Score 0", func() -> void:
		close_all()
		g.score_box(box, true), "primary", false, 18))
	row.add_child(make_button("Cancel", close_all, "plain", false, 18))


## Game-over card: the result, the best-score line and the primary next action.
func show_summary() -> void:
	if not g.is_over() or g.win_shown:
		return
	g.win_shown = true
	var v := _sheet(false)
	var t0 := R.total(g.style, g.cards[0])
	var t1 := R.total(g.style, g.cards[1])
	var shown := t0
	var title := "Game over"
	var detail := ""
	if g.mode == P.MODE_SOLO:
		detail = "%d · your best %s score" % [t0, P.STYLE_NAMES[g.style]] if t0 >= int(g.best[g.style]) \
			else "%d · %s. Your best is %d." % [t0, P.STYLE_NAMES[g.style], int(g.best[g.style])]
	else:
		var a: String = g.names[0]
		var b: String = g.names[1]
		shown = maxi(t0, t1)
		title = "%s wins" % (a if t0 > t1 else b) if t0 != t1 else "A tie"
		detail = "%s %d · %s %d" % [a, t0, b, t1]
	Look.label(v, title, g.f_display, 30, P.TERRACOTTA, HORIZONTAL_ALIGNMENT_CENTER)
	Look.label(v, str(shown), g.f_num, 56, P.INK, HORIZONTAL_ALIGNMENT_CENTER)
	Look.label(v, detail, g.f_ui_bold, 18, P.INK, HORIZONTAL_ALIGNMENT_CENTER)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	var again: Button = make_button("New game", g.start_pending, "primary", false, 20)
	row.add_child(again)
	again.grab_focus.call_deferred()
	row.add_child(make_button("Close", close_all, "plain", false, 18))


## Game-end moment: the winner's plaque pops, brass and ivory burst, totals count up,
## then the game-over card. Motion only; the result is already recorded.
func ceremony() -> void:
	if not g.is_inside_tree():
		show_summary()
		return
	var w := 1 if g.mode != P.MODE_SOLO and g.total_of(1) > g.total_of(0) else 0
	var plaques: Array = g.plate_box
	g.motion.pop(plaques[w], 1.0)
	g.motion.celebrate(g.fx_layer, plaques[w].get_global_rect().get_center(), [P.SUN, P.TERRACOTTA, P.SAGE, P.IVORY])
	g.motion.sweep(g.tray.visible_slots(), Color(1.0, 0.93, 0.7))
	for i in range(g.nplayers()):
		g.count_up(i, g.total_of(i))
	var instant: bool = g.reduced_motion or DisplayServer.get_name() == "headless"
	var t := g.get_tree().create_timer(0.0 if instant else 0.75)
	t.timeout.connect(show_summary)
