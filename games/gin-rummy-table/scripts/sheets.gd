extends RefCounted
## Gin Rummy Table sheets: the "?" help sheet (rules in three illustrated steps, a key to
## every mark, and "Why?" for the last hint), the menu and the end-of-hand sheet.

const R = preload("res://scripts/rules.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const CardFace = preload("res://scripts/kit/card_face.gd")
const MeldMark = preload("res://scripts/meld_mark.gd")
const Board = preload("res://scripts/board.gd")

const CREAM := Color("#FAF3E4")
const INK := Color("#241018")
const SOFT_INK := Color("#5A3B45")
const BURGUNDY := Color("#6B1D3A")
const BRASS := Color("#D9A441")
const BRASS_EDGE := Color("#7C5A14")
const LINE := Color("#E2CFC4")
const FELT := Color("#4A1426")
const SLOT_EDGE := Color("#D69AA7")
const SHADOW := Color(0, 0, 0, 0.4)
const NO_HINT := "No hint used yet."
const MINI := Vector2(38, 54)
const TINY := Vector2(32, 45)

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


func _sheet(scrollable: bool = true, frac: float = 0.72, cap: float = 660.0) -> VBoxContainer:
	close_sheets()
	var layer: Control = host.sheet_layer
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.08, 0.0, 0.03, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			_close_and_return())
	layer.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.box(CREAM, 18, LINE, 1, SHADOW, 24, Vector2(0, 8), Vector4(20, 18, 20, 18)))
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
		sc.custom_minimum_size = Vector2(0, minf(host.get_viewport_rect().size.y * frac, cap))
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
	var fill := BRASS if primary else Color("#EDE0D3")
	Look.dress(b, {"normal": Look.key(fill, 12, BRASS_EDGE if primary else Color("#A98A80"), 3),
		"hover": Look.key(fill.lightened(0.08), 12, INK, 3), "pressed": Look.box(BRASS, 12, BRASS_EDGE, 1),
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


func _heading(v: Control, text: String, size: int = 22) -> Label:
	return Look.label(v, text, host.f_title, size, INK)


func _text(v: Control, text: String, size: int = 18, color: Color = INK) -> Label:
	var l := Look.label(v, text, host.f_ui, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


# ── help ("?") ──────────────────────────────────────────────────────────────
func help_sheet() -> Control:
	return help_root


func open_help() -> void:
	help_return = host.help_btn
	var v := _sheet()
	help_root = v
	v.name = "HelpSheet"
	_heading(v, "How to play", 28)
	_step(v, 1, "Each turn, draw one card, then discard one. Draw from the stock or take the top discard.", _illus_turn())
	_step(v, 2, "Make groups. A set is three or four of a kind. A run is three or more in a row, one suit.", _illus_groups())
	_step(v, 3, "Knock when the cards outside groups total 10 or less. Gin means none. The lower total wins.", _illus_dead())
	_heading(v, "Key")
	_key(v, _mini_back(), "Stock: tap to draw the top card")
	_key(v, _mini(R.deal(1)["discard"][0]), "Discard pile: tap to take the top card, or to discard")
	_key(v, _mini(R.deal(1)["hands"][0][0], true), "Lifted card: selected, then Discard or Knock")
	_key(v, _mark("run"), "Brass bar with steps: a run")
	_key(v, _mark("set"), "Sage bar with dots: a set")
	_key(v, _dw_icon(), "Deadwood: cards outside groups, fewer is better")
	_key(v, _dw_icon(true), "Brass frame: a discard lets you knock")
	_key(v, _mini(R.deal(2)["hands"][0][3], true), "Lit outline: where the hint points")
	_heading(v, "Why?")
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
	var num := Look.label(row, str(n), host.f_num, 30, BURGUNDY)
	num.custom_minimum_size.x = 22
	num.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	num.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 6)
	row.add_child(col)
	var l := _text(col, text)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if art != null:
		col.add_child(art)


func _mini(c: int, lifted: bool = false, dims: Vector2 = MINI) -> CardFace:
	var f := CardFace.new()
	f.setup(R.RANKS[R.rank(c)], R.SUITS[R.suit(c)], host.look)
	f.custom_minimum_size = dims
	f.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	f.lifted = lifted
	f.focus_mode = Control.FOCUS_NONE
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return f


func _mini_back() -> CardFace:
	var f := _mini(0)
	f.face_down = true
	return f


func _row(sep: int = 6) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", sep)
	return row


func _arrow() -> Label:
	var l := Look.label(null, "→", host.f_title, 28, SOFT_INK, HORIZONTAL_ALIGNMENT_CENTER)
	l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.custom_minimum_size = Vector2(30, 0)
	l.accessibility_name = "then"
	return l


func _illus_turn() -> Control:
	var row := _row(8)
	row.add_child(_mini_back())
	row.add_child(_arrow())
	row.add_child(_mini(c_of("7", 3)))
	row.add_child(_arrow())
	var out := _mini(c_of("K", 0))
	row.add_child(out)
	return row


func c_of(rank_code: String, suit_i: int) -> int:
	return suit_i * 13 + R.RANKS.find(rank_code)


func _group_art(codes: Array, kind: String) -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	var row := _row(4)
	for cd in codes:
		row.add_child(_mini(c_of(cd[0], cd[1])))
	col.add_child(row)
	var m := _mark(kind)
	m.custom_minimum_size = Vector2(row_width(codes.size()), 18)
	col.add_child(m)
	return col


func row_width(n: int) -> float:
	return n * MINI.x + (n - 1) * 4.0


func _illus_groups() -> Control:
	var row := _row(18)
	row.add_child(_group_art([["4", 2], ["5", 2], ["6", 2]], "run"))
	row.add_child(_group_art([["7", 0], ["7", 2], ["7", 3]], "set"))
	return row


func _illus_dead() -> Control:
	var row := _row(6)
	for cd in [["3", 0], ["4", 1], ["2", 3]]:
		row.add_child(_mini(c_of(cd[0], cd[1])))
	var eq := Look.label(null, "= 9", host.f_num, 28, BURGUNDY)
	eq.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	eq.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	eq.autowrap_mode = TextServer.AUTOWRAP_OFF
	eq.custom_minimum_size = Vector2(70, 0)
	eq.accessibility_name = "equals 9 deadwood"
	row.add_child(eq)
	return row


func _mark(kind: String) -> MeldMark:
	var m := MeldMark.new()
	m.setup(kind, host.BRASS if kind == "run" else host.SAGE, host.INK, "Run" if kind == "run" else "Set")
	m.custom_minimum_size = Vector2(56, 18)
	return m


func _dw_icon(cue: bool = false) -> Control:
	var i := Board._DeadwoodIcon.new(host)
	i.knock_cue = cue
	i.custom_minimum_size = Vector2(30, 28)
	var tint := ColorRect.new()
	tint.color = FELT
	tint.custom_minimum_size = Vector2(44, 40)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	i.position = Vector2(7, 6)
	i.size = Vector2(30, 28)
	tint.add_child(i)
	return tint


func _key(v: VBoxContainer, icon: Control, text: String) -> void:
	var row := _row(12)
	row.accessibility_name = text
	row.add_to_group("help_key")
	v.add_child(row)
	var holder := CenterContainer.new()
	holder.custom_minimum_size = Vector2(64, 60)
	holder.add_child(icon)
	holder.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	row.add_child(holder)
	var l := _text(row, text)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL


# ── menu ────────────────────────────────────────────────────────────────────
func open_menu() -> void:
	help_return = host.menu_btn
	var v := _sheet()
	_heading(v, "Gin Rummy Table", 28)
	if host.games_played > 0:
		Look.label(v, "Games won %d of %d" % [host.games_won, host.games_played], host.f_ui_bold, 18, INK)
	if host.hands_played > 0:
		Look.label(v, "Hands won %d of %d · Gins %d" % [host.hands_won, host.hands_played, host.gins], host.f_ui_bold, 18, INK)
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
	Feedback.attach_toggles(host)
	_button(v, "New game", func() -> void:
		close_sheets()
		host.new_game())
	_text(v, "Gin scores 25 and the other hand's deadwood. An undercut scores 25 and the difference. First to 100 wins.", 16, SOFT_INK)
	_text(v, "No ads, no account. Plays offline. Sends anonymous usage statistics (you can switch this off).", 16, SOFT_INK)
	_button(v, "Close", _close_and_return, true)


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
	Look.dress_switch(b, BURGUNDY, Color("#A89098"), CREAM)
	b.toggled.connect(cb)
	return b


# ── end of hand ─────────────────────────────────────────────────────────────
func _title_for(res: Dictionary, match_win: int) -> String:
	if match_win == 0:
		return "You win the game"
	if match_win == 1:
		return "Computer wins the game"
	var winner: int = res.get("winner", -1)
	match str(res.get("kind", "")):
		"gin":
			return "Gin" if winner == 0 else "Computer went gin"
		"knock":
			return "You knocked" if winner == 0 else "Computer knocked"
		"undercut":
			return "You undercut the computer" if winner == 0 else "Undercut"
	return "Stock ran out"


## One side of the table: its cards in groups, then loose cards, with its deadwood.
func _hand_row(v: VBoxContainer, who: String, melds: Array, laid: Array, dead: Array, dw: int) -> void:
	var cap := who + " · deadwood %d" % dw
	var l := Look.label(v, cap, host.f_ui_bold, 16, SOFT_INK)
	l.accessibility_name = cap
	var row := _row(-9)
	row.accessibility_name = "%s cards" % who
	var first := true
	for m in melds:
		if not first:
			var sp := Control.new()
			sp.custom_minimum_size = Vector2(22, 1)
			row.add_child(sp)
		first = false
		for c in m["cards"]:
			row.add_child(_mini(c, false, TINY))
	var loose: Array = laid + dead
	if not loose.is_empty():
		if not first:
			var sp2 := Control.new()
			sp2.custom_minimum_size = Vector2(22, 1)
			row.add_child(sp2)
		for c in loose:
			var f := _mini(c, false, TINY)
			f.dimmed = c in dead
			row.add_child(f)
	v.add_child(row)


func show_hand_end() -> void:
	if host.st["phase"] != "over":
		return
	var res: Dictionary = host.st["result"]
	var mw := R.match_winner(host.scores)
	var v := _sheet(true, 0.92, 590.0)
	var title := Look.label(v, _title_for(res, mw), host.f_title, 28, INK, HORIZONTAL_ALIGNMENT_CENTER, true)
	title.accessibility_name = title.text
	var winner: int = res.get("winner", -1)
	if winner >= 0:
		var who := "You" if winner == 0 else "Computer"
		var big := Look.label(v, "+%d" % res["points"], host.f_num, 40, BURGUNDY, HORIZONTAL_ALIGNMENT_CENTER)
		big.accessibility_name = "%s scores %d" % [who, res["points"]]
	var score := Look.label(v, "You %d · Computer %d" % [host.scores[0], host.scores[1]], host.f_ui_bold, 20, INK, HORIZONTAL_ALIGNMENT_CENTER)
	score.accessibility_name = score.text
	if res.has("k_melds"):
		var knocker: int = res["knocker"]
		var k_name := "You" if knocker == 0 else "Computer"
		var d_name := "Computer" if knocker == 0 else "You"
		var rows: Array = [[k_name, res["k_melds"], [], res["k_dead"], res["k_dw"]],
			[d_name, res["d_melds"], res["laid"], res["d_dead"], res["d_dw"]]]
		rows.sort_custom(func(a: Array, b: Array) -> bool:
			return a[0] == "You" and b[0] != "You")
		for r in rows:
			_hand_row(v, r[0], r[1], r[2], r[3], r[4])
		if not (res["laid"] as Array).is_empty():
			var who_laid := "Computer" if knocker == 0 else "You"
			_text(v, "%s laid off %d %s onto the knocker's groups." % [who_laid, res["laid"].size(), "card" if res["laid"].size() == 1 else "cards"], 16, SOFT_INK)
	var nx := _button(v, "New game" if mw >= 0 else "Next hand", func() -> void:
		close_sheets()
		host.next_hand(), true)
	_focus_later(nx)
	_button(v, "View the table", close_sheets)
	if winner == 0 and not host.motion.reduced_motion:
		host.motion.celebrate(host.fx_layer, host.board.root.get_global_rect().get_center(), [BURGUNDY, BRASS, CREAM])
	Feedback.play("solve" if winner == 0 else "chime", host)


## Focuses a sheet button on the next frame, if the sheet is still open.
func _focus_later(b: Control) -> void:
	(func() -> void:
		if is_instance_valid(b) and b.is_inside_tree():
			b.grab_focus()).call_deferred()
