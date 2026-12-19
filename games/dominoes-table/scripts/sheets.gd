extends RefCounted
## Dominoes Table sheets: the "?" help sheet (rules in three illustrated steps, a key to
## every mark, and "Why?" for the last hint), the menu and the end-of-round sheet.

const R = preload("res://scripts/rules.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Tile = preload("res://scripts/domino_tile.gd")
const Slot = preload("res://scripts/end_slot.gd")
const Board = preload("res://scripts/board.gd")
const I18n = preload("res://scripts/i18n.gd")

const IVORY := Color("#F6EDD6")
const INK := Color("#1B1F1D")
const SOFT_INK := Color("#46524B")
const GREEN := Color("#1F3A33")
const GOLD := Color("#C9892B")
const GOLD_EDGE := Color("#6B4410")
const LINE := Color("#D9CDB0")
const SHADOW := Color(0, 0, 0, 0.4)
const NO_HINT := "No hint used yet."
const MINI_V := Vector2(30, 52)
const MINI_H := Vector2(56, 28)
const TINY_V := Vector2(28, 49)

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
	dim.color = Color(0.02, 0.07, 0.05, 0.64)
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
	b.text = I18n.t(text)
	b.accessibility_name = b.text
	b.custom_minimum_size = Vector2(0, 52)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fill := GOLD if primary else Color("#E8DDC2")
	Look.dress(b, {"normal": Look.key(fill, 12, GOLD_EDGE if primary else Color("#9C9275"), 3),
		"hover": Look.key(fill.lightened(0.08), 12, INK, 3), "pressed": Look.box(GOLD, 12, GOLD_EDGE, 1),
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
	return Look.label(v, I18n.t(text), host.f_title, size, INK)


func _text(v: Control, text: String, size: int = 18, color: Color = INK) -> Label:
	var l := Look.label(v, I18n.t(text), host.f_ui, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


# ── display-only tiles for the sheets ───────────────────────────────────────
func _mini(first: int, second: int, vertical: bool = true, dims: Vector2 = Vector2.ZERO) -> Tile:
	var d := Tile.new()
	d.setup(host.look, first, second)
	d.vertical = vertical
	var sz := dims if dims != Vector2.ZERO else (MINI_V if vertical else MINI_H)
	d.custom_minimum_size = sz
	d.size = sz
	d.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	d.make_inert()
	return d


func _mini_back(vertical: bool = true) -> Tile:
	var d := _mini(0, 0, vertical)
	d.face_down = true
	return d


func _row(sep: int = 6) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", sep)
	return row


func _arrow() -> Label:
	var l := Look.label(null, "→", host.f_title, 28, SOFT_INK, HORIZONTAL_ALIGNMENT_CENTER)
	l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.custom_minimum_size = Vector2(30, 0)
	l.accessibility_name = I18n.t("then")
	return l


func _yard_icon() -> Control:
	var y := Board._Boneyard.new(host)
	y.count = 3
	y.size = Vector2(66, 54)
	y.custom_minimum_size = y.size
	y.mouse_filter = Control.MOUSE_FILTER_IGNORE
	y.focus_mode = Control.FOCUS_NONE
	return y


func _slot_icon(lit: bool) -> Control:
	var s := Slot.new()
	s.setup(host.look)
	s.side = "r"
	s.value = 5
	s.vis = 30.0
	s.ghost_col = Color(SOFT_INK, 0.9)
	s.lit = lit
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.focus_mode = Control.FOCUS_NONE
	s.custom_minimum_size = Vector2(54, 48)
	s.size = Vector2(54, 48)
	return s


# ── help ("?") ──────────────────────────────────────────────────────────────
func help_sheet() -> Control:
	return help_root


func open_help() -> void:
	help_return = host.help_btn
	var v := _sheet()
	help_root = v
	v.name = "HelpSheet"
	_heading(v, "How to play", 28)
	_step(v, 1, "Play a tile that matches a number at either end of the line.", _illus_match())
	_step(v, 2, "No match? Draw from the boneyard until a tile fits.", _illus_draw())
	_step(v, 3, I18n.t("Play your last tile to win the round. You score the pips left in the other hand. First to %d wins.") % R.TARGET, _illus_score())
	_heading(v, "Key")
	_key(v, _yard_icon(), "Boneyard: tap it to draw when nothing fits")
	var lit := _mini(4, 2)
	lit.lit = true
	_key(v, lit, "Raised tile with a gold edge: you can play it")
	var chosen := _mini(6, 3)
	chosen.chosen = true
	_key(v, chosen, "Chosen tile: now tap a lit end")
	_key(v, _slot_icon(true), "Gold end with an arrow: tap to place the chosen tile")
	_key(v, _slot_icon(false), "Dashed end: the number the next tile must match")
	var last := _mini(2, 5, false)
	last.last = true
	_key(v, last, "Gold bar under a tile: the last one played")
	var hint := _mini(5, 5)
	hint.hinted = true
	_key(v, hint, "Gold marker above a tile: where the hint points")
	_key(v, _mini_back(), "Face-down tiles: the computer's hand")
	_key(v, _pip_icon(), "Pips: the total on your tiles")
	_heading(v, "Why?")
	var why := Look.label(v, host.why_text if host.why_text != "" else I18n.t(NO_HINT), host.f_ui, 18, INK)
	why.name = "WhyLabel"
	why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var close := _button(v, "Close", _close_and_return, true)
	close.accessibility_name = I18n.t("Close")
	_focus_later(close)


func _pip_icon() -> Control:
	var i := Board._PipIcon.new(host)
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(44, 24)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(i)
	return holder


func _step(v: VBoxContainer, n: int, text: String, art: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	var num := Look.label(row, str(n), host.f_num, 30, GREEN)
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


func _illus_match() -> Control:
	var row := _row(3)
	row.add_child(_mini(4, 2, false))
	row.add_child(_mini(2, 5, false))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(6, 1)
	row.add_child(gap)
	row.add_child(_slot_icon(false))
	return row


func _illus_draw() -> Control:
	var row := _row(8)
	row.add_child(_yard_icon())
	row.add_child(_arrow())
	row.add_child(_mini(3, 5))
	return row


func _illus_score() -> Control:
	var row := _row(6)
	row.add_child(_mini(6, 1))
	row.add_child(_mini(3, 2))
	var eq := Look.label(null, "= 12", host.f_num, 28, GREEN)
	eq.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	eq.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	eq.autowrap_mode = TextServer.AUTOWRAP_OFF
	eq.custom_minimum_size = Vector2(80, 0)
	eq.accessibility_name = I18n.t("equals 12 pips")
	row.add_child(eq)
	return row


func _key(v: VBoxContainer, icon: Control, text: String) -> void:
	text = I18n.t(text)
	var row := _row(12)
	row.accessibility_name = text
	row.add_to_group("help_key")
	v.add_child(row)
	var holder := CenterContainer.new()
	holder.custom_minimum_size = Vector2(70, 80)
	holder.add_child(icon)
	holder.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	row.add_child(holder)
	var l := _text(row, text)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL


# ── menu ────────────────────────────────────────────────────────────────────
func open_menu(refocus: String = "") -> void:
	help_return = host.menu_btn
	var v := _sheet()
	_heading(v, "Dominoes Table", 28)
	if host.games_played > 0:
		Look.label(v, I18n.t("Games won %d of %d") % [host.games_won, host.games_played], host.f_ui_bold, 18, INK)
	if host.rounds_played > 0:
		Look.label(v, I18n.t("Rounds won %d of %d") % [host.rounds_won, host.rounds_played], host.f_ui_bold, 18, INK)
	v.add_child(_switch("ReduceMotionToggle", "Reduce motion", host.reduced_motion, func(on: bool) -> void:
		host.reduced_motion = on
		host.motion.reduced_motion = on
		host.persist()))
	Feedback.attach_toggles(host)
	# The kit's switches show translated text on their own (auto-translate); their spoken
	# names come from the string table here.
	for n in ["FeedbackSoundToggle", "FeedbackVibrationToggle", "DisplayLargeTextToggle", "DisplayHighContrastToggle"]:
		var tb := v.find_child(n, true, false) as BaseButton
		if tb != null:
			tb.accessibility_name = I18n.t(tb.text)
			tb.accessibility_description = I18n.t(tb.accessibility_description)
	_heading(v, "Game", 20)
	var modes := _row(8)
	v.add_child(modes)
	_mode_button(modes, "mode|Draw", "draw")
	_mode_button(modes, "mode|Block", "block")
	_text(v, "Draw: when nothing fits, draw from the boneyard. Block: no drawing, you pass. Changing it starts a new game.", 16, SOFT_INK)
	_button(v, "New game", func() -> void:
		close_sheets()
		host.new_game())
	_heading(v, "Computer", 20)
	var levels := _row(8)
	v.add_child(levels)
	_level_button(levels, "Relaxed", "relaxed")
	_level_button(levels, "Sharp", "sharp")
	_text(v, "Sharp counts the tiles it can see. The round goes on.", 16, SOFT_INK)
	_text(v, "Out with all your tiles scores the pips left in the other hand. A blocked round scores the difference. First to 100 wins.", 16, SOFT_INK)
	_text(v, "No ads, no account. Plays offline. Sends anonymous usage statistics (you can switch this off).", 16, SOFT_INK)
	_heading(v, "Language", 20)
	var lang_btn := _button(v, _language_label(), open_languages)
	lang_btn.name = "LanguageButton"
	lang_btn.accessibility_name = I18n.t("Language: %s") % _language_label()
	_button(v, "Close", _close_and_return, true)
	if refocus == "language":
		_focus_later(lang_btn)
	elif refocus != "":
		var fb := v.find_child("Level" + refocus.capitalize(), true, false)
		if fb != null:
			_focus_later(fb)


func _level_button(parent: Node, text: String, level: String) -> Button:
	var on: bool = host.opp_level == level
	var b := Button.new()
	b.name = "Level" + level.capitalize()
	b.text = I18n.t(text) + (" ✓" if on else "")
	b.accessibility_name = (I18n.t("Computer: %s, selected") if on else I18n.t("Computer: %s")) % I18n.t(text)
	b.custom_minimum_size = Vector2(0, 52)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fill := GOLD if on else Color("#E8DDC2")
	Look.dress(b, {"normal": Look.key(fill, 12, GOLD_EDGE if on else Color("#9C9275"), 3),
		"hover": Look.key(fill.lightened(0.08), 12, INK, 3), "pressed": Look.box(GOLD, 12, GOLD_EDGE, 1),
		"focus": Look.focus_ring(INK, 12), "ink": INK}, host.f_ui_bold, 18)
	b.pressed.connect(func() -> void:
		host.motion.press(b)
		if host.opp_level != level:
			host.opp_level = level
			host.persist()
			open_menu(level))
	parent.add_child(b)
	return b


func _mode_button(parent: Node, text: String, m: String) -> Button:
	var on: bool = host.mode == m
	var b := Button.new()
	b.name = "Mode" + m.capitalize()
	b.text = I18n.t(text) + (" ✓" if on else "")
	b.accessibility_name = (I18n.t("%s dominoes, selected") if on else I18n.t("%s dominoes")) % I18n.t(text)
	b.custom_minimum_size = Vector2(0, 52)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fill := GOLD if on else Color("#E8DDC2")
	Look.dress(b, {"normal": Look.key(fill, 12, GOLD_EDGE if on else Color("#9C9275"), 3),
		"hover": Look.key(fill.lightened(0.08), 12, INK, 3), "pressed": Look.box(GOLD, 12, GOLD_EDGE, 1),
		"focus": Look.focus_ring(INK, 12), "ink": INK}, host.f_ui_bold, 18)
	b.pressed.connect(func() -> void:
		host.motion.press(b)
		if host.mode == m:
			_close_and_return()
		else:
			close_sheets()
			host.set_mode(m))
	parent.add_child(b)
	return b


func _switch(node_name: String, text: String, on: bool, cb: Callable) -> CheckButton:
	var b := CheckButton.new()
	b.name = node_name
	b.text = I18n.t(text)
	b.accessibility_name = b.text
	b.button_pressed = on
	b.add_theme_font_override("font", host.f_ui_bold)
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_color_override("font_color", INK)
	b.custom_minimum_size.y = 48
	# Long labels (Burmese "High contrast") wrap instead of pushing the sheet off screen;
	# the kit's switches are copies of this one and wrap too.
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Look.dress_switch(b, GREEN, Color("#8A958F"), IVORY)
	b.toggled.connect(cb)
	return b


# ── language ────────────────────────────────────────────────────────────────
func _language_label() -> String:
	if host.lang == "":
		return I18n.t("Device language") + " · " + I18n.name_of(TranslationServer.get_locale())
	return I18n.name_of(host.lang)


## Every language, each written in its own script, plus "Device language". Picking one
## rebuilds the screen in that language and returns to the menu.
func open_languages() -> void:
	help_return = host.menu_btn
	I18n.attach_fallbacks([host.f_ui, host.f_ui_bold, host.f_title, host.f_num], true)
	var v := _sheet(true, 0.8, 760.0)
	v.name = "LanguageSheet"
	_heading(v, "Language", 28)
	var device := _choice(v, I18n.t("Device language"), host.lang == "", "")
	device.name = "LangDevice"
	var chosen: Button = device
	for p in I18n.LANGS:
		var b := _choice(v, p[1], host.lang == p[0], p[0])
		b.name = "Lang_" + p[0]
		b.autowrap_mode = TextServer.AUTOWRAP_OFF
		if host.lang == p[0]:
			chosen = b
	_button(v, "Close", func() -> void:
		open_menu("language"), true)
	_focus_later(chosen)


func _choice(v: Control, text: String, on: bool, code: String) -> Button:
	var b := Button.new()
	b.text = text + (" ✓" if on else "")
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.accessibility_name = (I18n.t("%s, selected") if on else "%s") % text
	b.custom_minimum_size = Vector2(0, 52)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var fill := GOLD if on else Color("#E8DDC2")
	Look.dress(b, {"normal": Look.key(fill, 12, GOLD_EDGE if on else Color("#9C9275"), 3),
		"hover": Look.key(fill.lightened(0.08), 12, INK, 3), "pressed": Look.box(GOLD, 12, GOLD_EDGE, 1),
		"focus": Look.focus_ring(INK, 12), "ink": INK}, host.f_ui_bold, 18)
	b.pressed.connect(func() -> void:
		host.motion.press(b)
		if on:
			open_menu("language")
		else:
			close_sheets()
			host.set_language(code))
	v.add_child(b)
	return b


# ── end of round ────────────────────────────────────────────────────────────
func _title_for(res: Dictionary, match_win: int) -> String:
	if match_win == 0:
		return I18n.t("You win the game")
	if match_win == 1:
		return I18n.t("Computer wins the game")
	var winner: int = res.get("winner", -1)
	match str(res.get("kind", "")):
		"domino":
			return I18n.t("Domino. You went out") if winner == 0 else I18n.t("Computer went out")
		"block":
			return I18n.t("Blocked. You win") if winner == 0 else I18n.t("Blocked. Computer wins")
	return I18n.t("Blocked. A tie")


## One side's remaining tiles, face up, with their pip total.
func _tiles_row(v: VBoxContainer, who: String, hand: Array) -> void:
	var total := R.hand_pips(hand)
	var cap := I18n.t("%s · pips left: %d") % [who, total]
	if hand.is_empty():
		cap = I18n.t("%s · no tiles left") % who
	var l := Look.label(v, cap, host.f_ui_bold, 16, SOFT_INK)
	l.accessibility_name = cap
	if hand.is_empty():
		return
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	flow.accessibility_name = I18n.t("%s: tiles") % who
	var sorted: Array = hand.duplicate()
	sorted.sort()
	for t in sorted:
		var d := _mini(R.high(t), R.low(t), true, TINY_V)
		d.accessibility_name = R.spoken(t)
		flow.add_child(d)
	v.add_child(flow)


func show_round_end() -> void:
	if host.st["phase"] != "over":
		return
	var res: Dictionary = host.st["result"]
	var mw := R.match_winner(host.scores)
	var v := _sheet(false)
	var title := Look.label(v, _title_for(res, mw), host.f_title, 28, INK, HORIZONTAL_ALIGNMENT_CENTER, true)
	title.accessibility_name = title.text
	var winner: int = res.get("winner", -1)
	if winner >= 0:
		var big := Look.label(v, "+%d" % res["points"], host.f_num, 40, GREEN, HORIZONTAL_ALIGNMENT_CENTER)
		big.text_direction = Control.TEXT_DIRECTION_LTR  # "+30", not "30+", in Arabic and Hebrew
		big.accessibility_name = (I18n.t("You score %d") if winner == 0 else I18n.t("Computer scores %d")) % res["points"]
	var score := Look.label(v, I18n.t("You %d · Computer %d") % [host.scores[0], host.scores[1]], host.f_ui_bold, 20, INK, HORIZONTAL_ALIGNMENT_CENTER)
	score.accessibility_name = score.text
	var hands: Array = host.st["hands"]
	if str(res.get("kind", "")) == "domino":
		var other := 1 - winner
		_tiles_row(v, I18n.t("Computer") if other == 1 else I18n.t("You"), hands[other])
	else:
		_tiles_row(v, I18n.t("You"), hands[0])
		_tiles_row(v, I18n.t("Computer"), hands[1])
	var nx := _button(v, "New game" if mw >= 0 else "Next round", func() -> void:
		close_sheets()
		host.next_round(), true)
	_focus_later(nx)
	_button(v, "View the table", close_sheets)
	if winner == 0 and not host.motion.reduced_motion:
		host.motion.celebrate(host.fx_layer, host.board.root.get_global_rect().get_center(), [GREEN, GOLD, IVORY])
	Feedback.play("solve" if winner == 0 else "chime", host)


## Focuses a sheet button on the next frame, if the sheet is still open.
func _focus_later(b: Control) -> void:
	(func() -> void:
		if is_instance_valid(b) and b.is_inside_tree():
			b.grab_focus()).call_deferred()
