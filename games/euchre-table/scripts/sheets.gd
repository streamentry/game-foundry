extends RefCounted
## Euchre Table sheets, drawn over the table: the "?" help sheet (rules in three
## illustrated steps, a key to every mark, and "Why?" for the last hint), the
## menu, the end-of-hand score and the game-won sheet. The host owns all state.

const R = preload("res://scripts/rules.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const CardFace = preload("res://scripts/kit/card_face.gd")
const Pips = preload("res://scripts/pips.gd")
const Hud = preload("res://scripts/hud.gd")

const IVORY := Color("#FBF7EE")
const INK := Color("#1C2230")
const SOFT_INK := Color("#455170")
const US := Color("#1B5E8C")
const THEM := Color("#9A4A22")
const COPPER := Color("#E8A93C")
const COPPER_EDGE := Color("#8F5E10")
const BRASS := Color("#E8A93C")
const LINE := Color("#C9D2E3")
const SHADOW := Color(0, 0, 0, 0.4)
const NO_HINT := "No hint used this hand yet."
const LEDGER_SHOWN := 12

var host = null
var help_root: Control = null
var help_return: Control = null


func _init(h) -> void:
	host = h


func close_sheets() -> void:
	var layer: Control = host.sheet_layer
	for c in layer.get_children():
		layer.remove_child(c)
		c.queue_free()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	help_root = null


func _sheet(scrollable: bool = true) -> VBoxContainer:
	close_sheets()
	var layer: Control = host.sheet_layer
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.5)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			_close_and_return())
	layer.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.box(IVORY, 18, LINE, 1, SHADOW, 24, Vector2(0, 8), Vector4(20, 18, 20, 18)))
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
		sc.custom_minimum_size = Vector2(0, minf(host.get_viewport_rect().size.y * 0.72, 660.0))
		panel.add_child(sc)
		sc.add_child(v)
	else:
		panel.add_child(v)
	if not host.motion.reduced_motion and host.is_inside_tree():
		panel.modulate.a = 0.0
		host.create_tween().tween_property(panel, "modulate:a", 1.0, 0.18)
	return v


func _button(parent: Node, text: String, cb: Callable, primary: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = text
	b.custom_minimum_size = Vector2(0, 52)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fill := COPPER if primary else Color("#E5EAF3")
	Look.dress(b, {"normal": Look.key(fill, 12, COPPER_EDGE if primary else Color("#8A9BBE"), 3),
		"hover": Look.key(fill.lightened(0.08), 12, INK, 3), "pressed": Look.box(BRASS, 12, COPPER_EDGE, 1),
		"focus": Look.focus_ring(INK, 12), "ink": INK}, host.f_ui_bold, 18)
	b.pressed.connect(func() -> void:
		host.motion.press(b)
		cb.call())
	parent.add_child(b)
	return b


func _close_and_return() -> void:
	var back := help_return
	help_return = null
	close_sheets()
	if back != null and is_instance_valid(back) and back.is_inside_tree():
		back.grab_focus()


# ── help ("?") ──────────────────────────────────────────────────────────────
func help_sheet() -> Control:
	return help_root


func open_help() -> void:
	help_return = host.hud.help_btn
	var v := _sheet()
	help_root = v
	v.name = "HelpSheet"
	Look.label(v, "How to play", host.f_title, 28, INK)
	_step(v, 1, "Order up to make the turned card's suit trump, or pass. Then name a suit, or pass. If all pass, the dealer must name one.", _illus_turn())
	_step(v, 2, "Follow the suit led. Trump beats every other suit. The jack of trump is highest; the other jack of its colour is second.", _illus_trick())
	_step(v, 3, "The side that named trump needs 3 of 5 tricks for 1 point; all 5 is 2. Fewer is a euchre: 2 for the others. First to %d wins." % host.target, null)
	Look.label(v, "Key", host.f_title, 22, INK)
	_key(v, _key_card(true, false), "Gold edge: the card winning the trick so far")
	_key(v, _key_card(false, true), "Faded and lowered: you can't play it now")
	_key(v, _key_pips(5, 2, "", false), "Rings: tricks won, five in a hand")
	_key(v, _key_pips(5, 1, "♥", false), "Suit mark: this player named trump")
	_key(v, _key_pips(5, 0, "", true), "Dash: sitting out, partner is alone")
	_key(v, _key_badge(-1, -1), "Hollow ring: trump not named yet")
	_key(v, _key_badge(2, -1), "Filled ring: the trump suit")
	_key(v, _key_badge(2, 0), "Small 1: that player is going alone")
	_key(v, _key_pips(10, 4, "", false, "points"), "Rings under the score: points to win")
	_key(v, _key_last_trick(), "Last trick: the cards just played and who won.")
	Look.label(v, "Why?", host.f_title, 22, INK)
	var why := Look.label(v, host.why_text if host.why_text != "" else NO_HINT, host.f_ui, 18, INK)
	why.name = "WhyLabel"
	why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var close := _button(v, "Close", _close_and_return, true)
	close.accessibility_name = "Close"
	_focus_later(close)


func _step(v: VBoxContainer, n: int, text: String, art: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	var num := Look.label(row, str(n), host.f_num, 30, COPPER_EDGE)
	num.custom_minimum_size.x = 22
	num.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	num.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	var l := Look.label(col, text, host.f_ui, 18, INK)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if art != null:
		col.add_child(art)


func _mini_card(c: int, lifted: bool = false, dimmed: bool = false) -> CardFace:
	var f := CardFace.new()
	f.setup(R.RANKS[R.rank(c)], R.SUITS[R.suit(c)], host.look)
	f.custom_minimum_size = Vector2(40, 56)
	f.lifted = lifted
	f.dimmed = dimmed
	f.focus_mode = Control.FOCUS_NONE
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return f


## The turned card (jack of hearts) beside the badge that its suit becomes.
func _illus_turn() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.add_child(_mini_card(R.card(2, R.JACK)))
	row.add_child(_key_badge(2, -1))
	return row


func _illus_trick() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	# Hearts are trump. Clubs ace led, king of clubs, the nine of hearts (trump) wins, the ten of clubs.
	for pair in [[R.card(0, R.ACE), false], [R.card(0, 4), false], [R.card(2, 0), true], [R.card(0, 1), false]]:
		row.add_child(_mini_card(pair[0], pair[1]))
	return row


func _key(v: VBoxContainer, icon: Control, text: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.accessibility_name = text
	row.add_to_group("help_key")
	v.add_child(row)
	var holder := CenterContainer.new()
	holder.custom_minimum_size = Vector2(64, 60)
	holder.add_child(icon)
	holder.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	row.add_child(holder)
	var l := Look.label(row, text, host.f_ui, 18, INK)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _key_card(lifted: bool, dimmed: bool) -> Control:
	return _mini_card(R.card(0, R.ACE), lifted, dimmed)


func _key_pips(total: int, took: int, mark: String, out: bool, noun: String = "tricks") -> Control:
	var p := Pips.new()
	p.ink = INK
	p.fill = US
	p.dot = 8.0
	p.label = noun
	p.mark_col = Color("#B3261E")
	p.font = host.f_num
	p.custom_minimum_size = Vector2(80 if total == 10 else 62, 24)
	p.set_state(total, took, mark, out)
	return p


func _key_last_trick() -> Control:
	var icon := Hud.LastTrickIcon.new()
	icon.ink = INK
	return icon


func _key_badge(trump: int, alone: int) -> Control:
	var b := Hud.TrumpBadge.new()
	b.ink = INK
	b.lit = BRASS
	b.font = host.f_num
	b.custom_minimum_size = Vector2(44, 44)
	b.set_trump(trump, 0 if trump >= 0 else -1, alone, -1)
	return b


# ── menu ────────────────────────────────────────────────────────────────────
func open_menu() -> void:
	help_return = host.hud.menu_btn
	var v := _sheet()
	Look.label(v, "Euchre Table", host.f_title, 28, INK)
	if host.games_played > 0:
		Look.label(v, "Games %d · won %d · euchres %d · marches %d" % [host.games_played, host.games_won, host.euchres, host.marches], host.f_ui_bold, 18, INK)
	_ledger_section(v)
	v.add_child(_switch("ReduceMotionToggle", "Reduce motion", host.reduced_motion, func(on: bool) -> void:
		host.reduced_motion = on
		host.motion.reduced_motion = on
		host.persist()))
	v.add_child(_switch("FourColourToggle", "Four-colour suits", host.four_colour, func(on: bool) -> void:
		host.four_colour = on
		host.look["four_color"] = on
		for f in host.faces.values():
			(f as CardFace).queue_redraw()
		host.persist()))
	v.add_child(_switch("ShortGameToggle", "Short game: first to 5", host.target == 5, func(on: bool) -> void:
		host.target = 5 if on else 10
		host.persist()
		host.render()))
	Feedback.attach_toggles(host)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	_button(row, "New game", func() -> void:
		close_sheets()
		host.new_game())
	_button(row, "Replay tips", func() -> void:
		host.coach_step = 0
		close_sheets()
		host.persist()
		host.render())
	Look.label(v, "No ads, no account. Plays offline. Sends anonymous usage statistics (you can switch this off).", host.f_ui, 16, SOFT_INK)
	_button(v, "Close", _close_and_return, true)


## This game: one line per finished hand, newest first, the last LEDGER_SHOWN only.
func _ledger_section(v: VBoxContainer) -> void:
	Look.label(v, "This game", host.f_ui_bold, 18, INK)
	if host.ledger.is_empty():
		Look.label(v, "No hands yet.", host.f_ui, 16, INK)
		return
	var shown := 0
	for i in range(host.ledger.size() - 1, -1, -1):
		if shown >= LEDGER_SHOWN:
			break
		var l := Look.label(v, ledger_line(host.ledger[i]), host.f_ui, 16, INK)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		shown += 1


## "Hand 2 · ♠ · their call · Us +2": the caller, the trump mark and only the side that scored.
func ledger_line(e: Dictionary) -> String:
	var d: Array = e["delta"]
	var scored := PackedStringArray()
	if int(d[0]) > 0:
		scored.append("Us %+d" % int(d[0]))
	if int(d[1]) > 0:
		scored.append("Them %+d" % int(d[1]))
	if int(d[1 - int(e["maker_team"])]) > 0:
		scored.append("euchre")
	var caller := "our call" if int(e["maker_team"]) == 0 else "their call"
	return "Hand %d · %s · %s%s · %s" % [int(e["hand"]), R.GLYPHS[int(e["trump"])], caller,
		" alone" if e["alone"] else "", ", ".join(scored) if not scored.is_empty() else "no points"]


func _switch(node_name: String, text: String, on: bool, cb: Callable) -> CheckButton:
	var b := CheckButton.new()
	b.name = node_name
	b.text = text
	b.accessibility_name = text
	b.button_pressed = on
	b.add_theme_font_override("font", host.f_ui_bold)
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_color_override("font_color", INK)
	b.custom_minimum_size.y = 48
	Look.dress_switch(b, US, Color("#9AA9C8"), IVORY)
	b.toggled.connect(cb)
	return b


# ── last trick ──────────────────────────────────────────────────────────────
## The four cards of the last trick collected, in play order, with the winner lifted.
func open_last_trick() -> void:
	if not host.can_peek():
		return
	help_return = host.hud.last_btn
	var v := _sheet(false)
	Look.label(v, "Last trick", host.f_title, 28, INK)
	var cards: Array = host.last_trick["cards"]
	var seats: Array = host.last_trick["seats"]
	var winner: int = host.last_trick["winner"]
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	for i in cards.size():
		var col := VBoxContainer.new()
		col.custom_minimum_size = Vector2(64, 0)
		col.add_theme_constant_override("separation", 4)
		row.add_child(col)
		col.add_child(_mini_card(cards[i], seats[i] == winner))
		Look.label(col, host.seat_name(seats[i]), host.f_ui_bold, 16, INK, HORIZONTAL_ALIGNMENT_CENTER)
	var who: String = "you" if winner == 0 else str(host.seat_name(winner))
	Look.label(v, "Won by %s" % who, host.f_ui_bold, 18, INK, HORIZONTAL_ALIGNMENT_CENTER)
	var close := _button(v, "Close", _close_and_return, true)
	_focus_later(close)


# ── hand end and game end ───────────────────────────────────────────────────
func show_hand(result: Dictionary) -> void:
	var v := _sheet(false)
	var mt: int = result["maker_team"]
	var good: bool = (mt == 0 and not result["euchred"]) or (mt == 1 and result["euchred"])
	var head := "Euchred!" if result["euchred"] and mt == 1 else ("You were euchred" if result["euchred"] else ("March!" if result["march"] and mt == 0 else "Hand over"))
	var title := Look.label(v, head, host.f_title, 30, INK, HORIZONTAL_ALIGNMENT_CENTER)
	title.accessibility_name = head
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 12)
	v.add_child(cols)
	for t in 2:
		var box := VBoxContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cols.add_child(box)
		var col: Color = US if t == 0 else THEM
		Look.label(box, "Us" if t == 0 else "Them", host.f_ui_bold, 18, col)
		for line in result["lines"][t]:
			var l := Look.label(box, "%s  %+d" % [line["text"], line["pts"]] if int(line["pts"]) != 0 else str(line["text"]), host.f_ui, 16, INK)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var before: int = result["before"][t]
		var after: int = host.scores[t]
		Look.label(box, "%d → %d" % [before, after], host.f_num, 26, col)
	var nx := _button(v, "Next hand" if R.winner(host.scores, host.target) < 0 else "See result", host.next_hand, true)
	_focus_later(nx)
	_button(v, "View the table", close_sheets)
	Feedback.play("chime" if good else "error", host)


func show_win() -> void:
	var w := R.winner(host.scores, host.target)
	if w < 0:
		return
	var v := _sheet(false)
	var title := Look.label(v, "You and Partner won" if w == 0 else "West and East won", host.f_title, 30, INK, HORIZONTAL_ALIGNMENT_CENTER)
	title.accessibility_name = title.text
	Look.label(v, "%d–%d" % [host.scores[w], host.scores[1 - w]], host.f_num, 40, US if w == 0 else THEM, HORIZONTAL_ALIGNMENT_CENTER)
	if host.games_played > 0:
		Look.label(v, "Games %d · won %d" % [host.games_played, host.games_won], host.f_ui, 18, INK, HORIZONTAL_ALIGNMENT_CENTER)
	var nx := _button(v, "New game", func() -> void:
		close_sheets()
		host.new_game(), true)
	_focus_later(nx)
	_button(v, "View the table", close_sheets)
	if w == 0 and not host.motion.reduced_motion:
		host.motion.celebrate(host.fx_layer, host.table.get_global_rect().get_center(), [US, BRASS, IVORY, COPPER])
		Feedback.play("solve", host)


## Focuses a sheet button on the next frame, if the sheet is still open.
func _focus_later(b: Control) -> void:
	(func() -> void:
		if is_instance_valid(b) and b.is_inside_tree():
			b.grab_focus()).call_deferred()
