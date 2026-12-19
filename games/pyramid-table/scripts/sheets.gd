extends RefCounted
## Pyramid Table sheets: the "?" help sheet (rules in three illustrated steps, a key to
## every mark, and "Why?" for the last hint), the menu and the deal-cleared sheet.

const R = preload("res://scripts/rules.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const CardFace = preload("res://scripts/kit/card_face.gd")
const Milestones = preload("res://scripts/milestones.gd")
const Seal = preload("res://scripts/seal.gd")
const PairMark = preload("res://scripts/pair_mark.gd")
const I18n = preload("res://scripts/i18n.gd")

const FELT := Color("#1D2455")
const IVORY := Color("#FBF7EE")
const INK := Color("#1C2230")
const SOFT_INK := Color("#454C7A")
const INDIGO := Color("#2A3472")
const SAFFRON := Color("#F5A524")
const SAFFRON_EDGE := Color("#7A4E06")
const LINE := Color("#CFD4EC")
const SHADOW := Color(0, 0, 0, 0.4)
const SLOT := Color("#2A3472")
const SLOT_EDGE := Color("#9AA6E6")
const NO_HINT := "No hint used yet."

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
	var fill := SAFFRON if primary else Color("#E4E7F6")
	Look.dress(b, {"normal": Look.key(fill, 12, SAFFRON_EDGE if primary else Color("#8590C4"), 3),
		"hover": Look.key(fill.lightened(0.08), 12, INK, 3), "pressed": Look.box(SAFFRON, 12, SAFFRON_EDGE, 1),
		"focus": Look.focus_ring(INK, 12), "ink": INK,
		"disabled": Look.box(IVORY, 12, LINE, 2), "ink_disabled": SOFT_INK}, host.f_ui_bold, 18)
	b.pressed.connect(func() -> void:
		host.motion.press(b)
		cb.call())
	parent.add_child(b)
	return b


## Safety net for long or fallback-font text: no sheet text may widen the sheet past the
## screen. A column label or a full-width button or switch whose whole text would not fit
## wraps onto a second line instead of growing (never an ellipsis: every word stays).
func _no_widen(root: Node) -> void:
	var budget: float = host.get_viewport_rect().size.x - 64.0
	for n in root.find_children("*", "Control", true, false):
		var c := n as Control
		if c is Label and c.get_parent() is VBoxContainer and (c as Label).autowrap_mode == TextServer.AUTOWRAP_OFF:
			if c.get_combined_minimum_size().x > budget:
				(c as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		elif c is Button and not (c is CardFace) and (c as Button).text != "":
			var holder: Control = c.get_parent() as Control if c.get_parent() is HBoxContainer else c
			if holder.get_combined_minimum_size().x > budget:
				(c as Button).autowrap_mode = TextServer.AUTOWRAP_WORD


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
	help_return = host.help_btn
	var v := _sheet()
	help_root = v
	v.name = "HelpSheet"
	Look.label(v, I18n.t("How to play"), host.f_title, 28, INK)
	_step(v, 1, I18n.t("Clear the pyramid. Remove two free cards, with nothing on top, that add up to 13."), _illus_pair())
	_step(v, 2, I18n.t("A king is 13, so tap a king on its own. Ace is 1, jack 11, queen 12."), _illus_king())
	_step(v, 3, I18n.t("Tap the stock to turn a card. You may go through the stock three times."), null)
	Look.label(v, I18n.t("Key"), host.f_title, 22, INK)
	_key(v, _mini(R.deal(1)["pyr"][27], true), I18n.t("Lifted card: chosen, tap its partner"))
	_key(v, _ring_icon(), I18n.t("Lit outline: the cards the hint points at"))
	_key(v, _stock_icon(), I18n.t("Stock: tap to turn a card"))
	_key(v, _slot_icon(false), I18n.t("Waste: its top card can be paired"))
	_key(v, _pips_icon(), I18n.t("Pips: passes left through the stock"))
	_key(v, _mini(12, false), I18n.t("King: tap it alone"))
	_key(v, _pair_icon(), I18n.t("Dashed outline: makes 13 with your card"))
	Look.label(v, I18n.t("Why?"), host.f_title, 22, INK)
	var why := Look.label(v, host.why_text if host.why_text != "" else I18n.t(NO_HINT), host.f_ui, 18, INK)
	why.name = "WhyLabel"
	why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var close := _button(v, I18n.t("Close"), _close_and_return, true)
	close.accessibility_name = I18n.t("Close")
	_no_widen(v)
	_focus_later(close)


func _step(v: VBoxContainer, n: int, text: String, art: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	var num := Look.label(row, str(n), host.f_num, 30, SAFFRON_EDGE)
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


func _mini(c: int, lifted: bool = false) -> CardFace:
	var f := CardFace.new()
	f.setup(R.RANKS[R.rank(c)], R.SUITS[R.suit(c)], host.look)
	f.custom_minimum_size = Vector2(40, 56)
	f.lifted = lifted
	f.focus_mode = Control.FOCUS_NONE
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return f


func _illus_pair() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	for c in [5, 13 + 6]:  # 6 of clubs, 7 of diamonds
		row.add_child(_mini(c))
	var eq := Look.label(row, I18n.t("= 13"), host.f_num, 24, INDIGO)
	eq.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return row


func _illus_king() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.add_child(_mini(39 + 12))
	var eq := Look.label(row, I18n.t("= 13"), host.f_num, 24, INDIGO)
	eq.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return row


func _ring_icon() -> Control:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(46, 62)
	p.add_theme_stylebox_override("panel", Look.box(Color(0, 0, 0, 0), 9, SAFFRON, 4, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(4, 4, 4, 4)))
	var inner := _mini(26 + 3)
	inner.custom_minimum_size = Vector2(36, 50)
	p.add_child(inner)
	return p


func _stock_icon() -> Control:
	var f := CardFace.new()
	f.setup("A", "S", host.look)
	f.face_down = true
	f.custom_minimum_size = Vector2(40, 56)
	f.focus_mode = Control.FOCUS_NONE
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return f


func _slot_icon(lit: bool) -> Control:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(40, 56)
	p.add_theme_stylebox_override("panel", Look.box(SLOT, 6, SAFFRON if lit else SLOT_EDGE, 3 if lit else 1))
	return p


func _pips_icon() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for on in [true, true, false]:
		var d := Panel.new()
		d.custom_minimum_size = Vector2(16, 16)
		d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		d.add_theme_stylebox_override("panel", Look.box(SAFFRON if on else Color(0, 0, 0, 0), 8, SAFFRON if on else SLOT_EDGE, 2))
		row.add_child(d)
	return row


## A mini card inside a dashed pair mark, the same shape the board draws.
func _pair_icon() -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(40, 56)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var card := _mini(5)
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(card)
	var mark := PairMark.new()
	mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mark.show_mark(false)
	holder.add_child(mark)
	return holder


func _key(v: VBoxContainer, icon: Control, text: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.accessibility_name = text
	row.add_to_group("help_key")
	v.add_child(row)
	var tile := PanelContainer.new()
	tile.custom_minimum_size = Vector2(72, 76)
	tile.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tile.add_theme_stylebox_override("panel", Look.box(FELT, 10, FELT, 0, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(6, 6, 6, 6)))
	var holder := CenterContainer.new()
	holder.add_child(icon)
	tile.add_child(holder)
	row.add_child(tile)
	var l := Look.label(row, text, host.f_ui, 18, INK)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


# ── menu ────────────────────────────────────────────────────────────────────
func open_menu(focus_language: bool = false) -> void:
	help_return = host.menu_btn
	var v := _sheet()
	Look.label(v, I18n.t("Pyramid Table"), host.f_title, 28, INK)
	if host.games_played > 0:
		var stats := I18n.t("Deals %d · won %d") % [host.games_played, host.games_won]
		if host.best_moves > 0:
			stats = I18n.t("Deals %d · won %d · best %d moves") % [host.games_played, host.games_won, host.best_moves]
		var stats_line := Look.label(v, stats, host.f_ui_bold, 18, INK)
		stats_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if host.games_won >= 1:
		var seals := HFlowContainer.new()  # wraps, so every earned seal fits a 375-wide sheet
		seals.name = "SealRow"
		seals.add_theme_constant_override("h_separation", 8)
		seals.add_theme_constant_override("v_separation", 6)
		v.add_child(seals)
		for m in Milestones.earned(host.games_won):
			var s := Seal.new()
			var a11y := I18n.t("Seal: 1 deal won") if m == 1 else I18n.t("Seal: %d deals won") % m
			s.setup(m, 42.0, host.f_num, false, a11y)
			seals.add_child(s)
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
	v.add_child(_switch("WinnableToggle", I18n.t("Only winnable deals"), host.winnable_only, func(on: bool) -> void:
		host.winnable_only = on
		host.persist()))
	v.add_child(_switch("PairsToggle", I18n.t("Show pairs"), host.show_pairs, func(on: bool) -> void:
		host.show_pairs = on
		host.persist()
		host.render()))
	Feedback.attach_toggles(host)
	_localize_kit(v)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	_button(row, I18n.t("New deal"), func() -> void:
		close_sheets()
		host.new_deal(host.next_deal_no()))
	_button(row, I18n.t("Start over"), func() -> void:
		close_sheets()
		host.restart_deal())
	var pick := HBoxContainer.new()
	pick.add_theme_constant_override("separation", 8)
	v.add_child(pick)
	var prev := _button(pick, I18n.t("Previous deal"), func() -> void:
		close_sheets()
		host.new_deal(host.previous_deal_no()))
	prev.name = "PreviousDeal"
	# On the first deal there is nothing before it; a tap would only restart this deal.
	prev.disabled = host.previous_deal_no() == host.deal_no
	var lang_btn := _button(v, I18n.t("Language: %s") % I18n.name_of(host.lang), open_language)
	lang_btn.name = "LanguageRow"
	if focus_language:
		_focus_later(lang_btn)
	Look.label(v, I18n.t("No ads, no account. Plays offline. Sends anonymous usage statistics (you can switch this off)."), host.f_ui, 16, SOFT_INK)
	_button(v, I18n.t("Close"), _close_and_return, true)
	_no_widen(v)


## The language picker: "Phone setting" first, then each language with a loaded translation in
## its own name. Choosing one saves it, redraws the whole screen and returns to the menu.
func open_language() -> void:
	help_return = host.menu_btn
	var v := _sheet()
	Look.label(v, I18n.t("Language"), host.f_title, 28, INK)
	for code in [""] + I18n.available():
		var choice: String = code
		var chosen: bool = host.lang == choice
		var b := _button(v, I18n.name_of(choice), func() -> void:
			host.set_language(choice)
			host.relocalize()
			host.sheets.open_menu(true), chosen)
		if chosen:
			b.accessibility_name = I18n.name_of(choice) + I18n.t(", chosen")
	_button(v, I18n.t("Back"), func() -> void:
		host.sheets.open_menu(true))
	_no_widen(v)


## The kit adds its sound, vibration, larger text and contrast switches from English keys:
## let Godot translate their text and translate what a screen reader says.
func _localize_kit(v: Node) -> void:
	var kit: Array = v.find_children("Feedback*Toggle", "BaseButton", true, false)
	kit.append_array(v.find_children("Display*Toggle", "BaseButton", true, false))
	for n in kit:
		var b := n as BaseButton
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_ALWAYS
		b.accessibility_name = I18n.t(b.accessibility_name)
		b.accessibility_description = I18n.t(b.accessibility_description)


## A switch label steps down (never below 16 px) until it fits the sheet's width.
func _fit_switch(b: CheckButton) -> void:
	var budget: float = host.get_viewport_rect().size.x - 64.0
	var fs := 18
	while fs > 16 and b.get_combined_minimum_size().x > budget:
		fs -= 1
		b.add_theme_font_size_override("font_size", fs)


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
	_fit_switch(b)
	Look.dress_switch(b, INDIGO, Color("#A4ACD6"), IVORY)
	b.toggled.connect(cb)
	return b


# ── deal won ────────────────────────────────────────────────────────────────
func show_win() -> void:
	if not host.done:
		return
	var v := _sheet(false)
	var title := Look.label(v, I18n.t("Deal %d cleared") % host.deal_no, host.f_title, 30, INK, HORIZONTAL_ALIGNMENT_CENTER)
	title.accessibility_name = title.text
	Look.label(v, I18n.t("%d moves") % host.moves, host.f_num, 40, INDIGO, HORIZONTAL_ALIGNMENT_CENTER)
	if host.last_seal > 0:
		var seal := Seal.new()
		seal.setup(host.last_seal, 84.0, host.f_num, not host.motion.reduced_motion, Milestones.line(host.last_seal))
		seal.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(seal)
		var seal_line := Look.label(v, Milestones.line(host.last_seal), host.f_ui_bold, 18, INK, HORIZONTAL_ALIGNMENT_CENTER)
		seal_line.name = "SealLine"
	if host.games_played > 0:
		Look.label(v, I18n.t("Deals %d · won %d") % [host.games_played, host.games_won], host.f_ui, 18, INK, HORIZONTAL_ALIGNMENT_CENTER)
	var nx := _button(v, I18n.t("Next deal"), func() -> void:
		close_sheets()
		host.new_deal(host.next_deal_no()), true)
	_focus_later(nx)
	_button(v, I18n.t("View the table"), close_sheets)
	_no_widen(v)
	if not host.motion.reduced_motion:
		host.motion.celebrate(host.fx_layer, host.board.root.get_global_rect().get_center(), [SAFFRON, SLOT_EDGE, IVORY])
	Feedback.play("solve", host)


## Focuses a sheet button on the next frame, if the sheet is still open.
func _focus_later(b: Control) -> void:
	(func() -> void:
		if is_instance_valid(b) and b.is_inside_tree():
			b.grab_focus()).call_deferred()
