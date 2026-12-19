extends RefCounted
## Spades Table sheets, drawn over the table: the "?" help sheet (rules in three
## illustrated steps, a key to every mark, and "Why?" for the last hint), the
## menu, the end-of-hand score and the game-won sheet. The host owns all state.

const R = preload("res://scripts/rules.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const CardFace = preload("res://scripts/kit/card_face.gd")
const Pips = preload("res://scripts/pips.gd")
const Hud = preload("res://scripts/hud.gd")
const I18n = preload("res://scripts/i18n.gd")

const IVORY := Color("#FBF7EE")
const INK := Color("#1E2629")
const SOFT_INK := Color("#46545A")
const US := Color("#1D6A85")
const THEM := Color("#A4502A")
const COPPER := Color("#D9894A")
const COPPER_EDGE := Color("#8E4F22")
const BRASS := Color("#F2C14E")
const LINE := Color("#C9D6D2")
const SHADOW := Color(0, 0, 0, 0.4)
const NO_HINT := "No hint used this hand yet."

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
	# Long translations wrap inside the button instead of widening the sheet.
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var fill := COPPER if primary else Color("#E6EDEA")
	Look.dress(b, {"normal": Look.key(fill, 12, COPPER_EDGE if primary else Color("#8FA6A1"), 3),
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
	Look.label(v, I18n.t("How to play"), host.f_title, 28, INK)
	_step(v, 1, I18n.t("Bid the tricks you expect to win. Aces, kings and high spades win tricks. Nil means none, for 100."), _illus_bid())
	_step(v, 2, I18n.t("Follow the suit led. With none, play any card: a spade beats every other suit. Spades lead only after one is played."), _illus_trick())
	_step(v, 3, I18n.t("Your bid plus Partner's is the goal: 10 a trick. Extra tricks are bags; 10 bags cost 100. First to %d wins.") % host.target, null)
	Look.label(v, I18n.t("Key"), host.f_title, 22, INK)
	_key(v, _key_card(true, false), I18n.t("Gold edge: the card winning the trick so far"))
	_key(v, _key_card(false, true), I18n.t("Faded and lower: you can't play it now"))
	_key(v, _key_pips(3, 1), I18n.t("Rings: tricks bid. Filled: tricks won"))
	_key(v, _key_pips(2, 3), I18n.t("Red square: an extra trick, a bag"))
	_key(v, _key_pips(0, 0), I18n.t("Nil: aiming to win no tricks"))
	_key(v, _key_last_trick(), I18n.t("Last trick: the cards just played and who won."))
	_key(v, _key_badge(false), I18n.t("Hollow spade: spades not broken yet"))
	_key(v, _key_badge(true), I18n.t("Filled spade: spades are broken"))
	Look.label(v, I18n.t("Why?"), host.f_title, 22, INK)
	var why := Look.label(v, host.why_text if host.why_text != "" else I18n.t(NO_HINT), host.f_ui, 18, INK)
	why.name = "WhyLabel"
	why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var close := _button(v, I18n.t("Close"), _close_and_return, true)
	close.accessibility_name = I18n.t("Close")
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


func _illus_bid() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	for c in [51, 38, 24, 49]:
		row.add_child(_mini_card(c))
	var p := Pips.new()
	p.ink = INK
	p.fill = US
	p.custom_minimum_size = Vector2(70, 56)
	p.set_state(3, 0)
	row.add_child(p)
	return row


func _illus_trick() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	# 9 of hearts led, queen of hearts, the three of spades wins, five of hearts.
	for pair in [[33, false], [36, false], [40, true], [29, false]]:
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
	return _mini_card(36, lifted, dimmed)


func _key_pips(bid: int, took: int) -> Control:
	var p := Pips.new()
	p.ink = INK
	p.fill = US
	p.bad = Color("#B3261E")
	p.font = host.f_ui_bold
	p.custom_minimum_size = Vector2(62, 24)
	p.set_state(bid, took)
	return p


func _key_last_trick() -> Control:
	var icon := Hud.LastTrickIcon.new()
	icon.ink = INK
	return icon


func _key_badge(on: bool) -> Control:
	var b := Hud.SpadeBadge.new()
	b.ink = INK
	b.lit = BRASS
	b.font = host.f_num
	b.custom_minimum_size = Vector2(36, 36)
	b.set_broken(on)
	return b


# ── menu ────────────────────────────────────────────────────────────────────
func open_menu() -> void:
	help_return = host.hud.menu_btn
	var v := _sheet()
	Look.label(v, I18n.t("Spades Table"), host.f_title, 28, INK)
	if host.games_played > 0:
		var tally := Look.label(v, I18n.t("Games %d · won %d · best hand %+d · Nils made %d") % [host.games_played, host.games_won, host.best_hand, host.nils_made], host.f_ui_bold, 18, INK)
		tally.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_switch("ReduceMotionToggle", I18n.t("Reduce motion"), host.reduced_motion, func(on: bool) -> void:
		host.reduced_motion = on
		host.motion.reduced_motion = on
		host.persist()))
	v.add_child(_switch("FourColourToggle", I18n.t("Four-colour suits"), host.four_colour, func(on: bool) -> void:
		host.four_colour = on
		host.look["four_color"] = on
		for f in host.faces.values():
			(f as CardFace).queue_redraw()
		host.persist()))
	v.add_child(_switch("ShortGameToggle", I18n.t("Short game: first to 300"), host.target == 300, func(on: bool) -> void:
		host.target = 300 if on else 500
		host.persist()
		host.render()))
	Feedback.attach_toggles(host)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	_button(row, I18n.t("New game"), func() -> void:
		close_sheets()
		host.new_game())
	_button(row, I18n.t("Replay tips"), func() -> void:
		host.coach_step = 0
		close_sheets()
		host.persist()
		host.render())
	Look.label(v, I18n.t("Language"), host.f_title, 20, INK)
	var lang_btn := _button(v, _language_label(), open_languages)
	lang_btn.name = "LanguageButton"
	lang_btn.accessibility_name = I18n.t("Language: %s") % _language_label()
	var ads := Look.label(v, I18n.t("No ads, no account. Plays offline. Sends anonymous usage statistics (you can switch this off)."), host.f_ui, 16, SOFT_INK)
	ads.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_button(v, I18n.t("Close"), _close_and_return, true)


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
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # long labels wrap instead of pushing the sheet off screen
	Look.dress_switch(b, US, Color("#9DB0AC"), IVORY)
	b.toggled.connect(cb)
	return b


# ── language ────────────────────────────────────────────────────────────────
func _language_label() -> String:
	if host.lang == "":
		return I18n.t("Device language") + " · " + I18n.name_of(TranslationServer.get_locale())
	return I18n.name_of(host.lang)


## Every language the game ships, each written in its own script, plus "Device language".
## Picking one rebuilds the screen in that language and reopens the menu.
func open_languages() -> void:
	help_return = host.hud.menu_btn
	I18n.attach_fallbacks([host.f_ui, host.f_ui_bold, host.f_title, host.f_num], true)
	var v := _sheet()
	v.name = "LanguageSheet"
	Look.label(v, I18n.t("Language"), host.f_title, 28, INK)
	var chosen := _choice(v, I18n.t("Device language"), host.lang == "", "")
	chosen.name = "LangDevice"
	for p in I18n.offered():
		var b := _choice(v, p[1], host.lang == p[0], p[0])
		b.name = "Lang_" + p[0]
		if host.lang == p[0]:
			chosen = b
	_button(v, I18n.t("Close"), func() -> void:
		open_menu(), true)
	_focus_later(chosen)


func _choice(v: Control, text: String, on: bool, code: String) -> Button:
	var b := Button.new()
	b.text = text + (" ✓" if on else "")
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.accessibility_name = (I18n.t("%s, selected") if on else "%s") % text
	b.custom_minimum_size = Vector2(0, 52)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var fill := COPPER if on else Color("#E6EDEA")
	Look.dress(b, {"normal": Look.key(fill, 12, COPPER_EDGE if on else Color("#8FA6A1"), 3),
		"hover": Look.key(fill.lightened(0.08), 12, INK, 3), "pressed": Look.box(BRASS, 12, COPPER_EDGE, 1),
		"focus": Look.focus_ring(INK, 12), "ink": INK}, host.f_ui_bold, 18)
	b.pressed.connect(func() -> void:
		host.motion.press(b)
		if on:
			open_menu()
		else:
			close_sheets()
			host.set_language(code))
	v.add_child(b)
	return b


# ── last trick ──────────────────────────────────────────────────────────────
## The four cards of the last trick collected, in play order, with the winner lifted.
func open_last_trick() -> void:
	if not host.can_peek():
		return
	help_return = host.hud.last_btn
	var v := _sheet(false)
	Look.label(v, I18n.t("Last trick"), host.f_title, 28, INK)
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
	var who: String = I18n.t("you") if winner == 0 else str(host.seat_name(winner))
	Look.label(v, I18n.t("Won by %s") % who, host.f_ui_bold, 18, INK, HORIZONTAL_ALIGNMENT_CENTER)
	var close := _button(v, I18n.t("Close"), _close_and_return, true)
	_focus_later(close)


# ── hand end and game end ───────────────────────────────────────────────────
func show_hand(result: Dictionary) -> void:
	var v := _sheet(false)
	var t0: bool = result["made"][0]
	var title := Look.label(v, I18n.t("Hand made") if t0 else I18n.t("Hand set"), host.f_title, 30, INK, HORIZONTAL_ALIGNMENT_CENTER)
	title.accessibility_name = I18n.t("Your team made its bid") if t0 else I18n.t("Your team was set")
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 12)
	v.add_child(cols)
	for t in 2:
		var box := VBoxContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cols.add_child(box)
		var col: Color = US if t == 0 else THEM
		Look.label(box, I18n.t("Us") if t == 0 else I18n.t("Them"), host.f_ui_bold, 18, col)
		for line in result["lines"][t]:
			var l := Look.label(box, "%s  %+d" % [line["text"], line["pts"]], host.f_ui, 16, INK)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var before: int = result["before"][t]
		var after: int = host.scores[t]
		Look.label(box, "%d → %d" % [before, after], host.f_num, 26, col)
	var nx := _button(v, I18n.t("Next hand") if R.winner(host.scores, host.target) < 0 else I18n.t("See result"), host.next_hand, true)
	_focus_later(nx)
	_button(v, I18n.t("View the table"), close_sheets)
	Feedback.play("chime" if t0 else "error", host)


func show_win() -> void:
	var w := R.winner(host.scores, host.target)
	if w < 0:
		return
	var v := _sheet(false)
	var title := Look.label(v, I18n.t("You and Partner won") if w == 0 else I18n.t("West and East won"), host.f_title, 30, INK, HORIZONTAL_ALIGNMENT_CENTER)
	title.accessibility_name = title.text
	Look.label(v, "%d–%d" % [host.scores[w], host.scores[1 - w]], host.f_num, 40, US if w == 0 else THEM, HORIZONTAL_ALIGNMENT_CENTER)
	if host.games_played > 0:
		Look.label(v, I18n.t("Games %d · won %d") % [host.games_played, host.games_won], host.f_ui, 18, INK, HORIZONTAL_ALIGNMENT_CENTER)
	var nx := _button(v, I18n.t("New game"), func() -> void:
		close_sheets()
		host.new_game(), true)
	_focus_later(nx)
	_button(v, I18n.t("View the table"), close_sheets)
	if w == 0 and not host.motion.reduced_motion:
		host.motion.celebrate(host.fx_layer, host.table.get_global_rect().get_center(), [US, BRASS, IVORY, COPPER])
		Feedback.play("solve", host)


## Focuses a sheet button on the next frame, if the sheet is still open.
func _focus_later(b: Control) -> void:
	(func() -> void:
		if is_instance_valid(b) and b.is_inside_tree():
			b.grab_focus()).call_deferred()
