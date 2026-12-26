extends RefCounted
## Crazy Eights Table sheets: the "?" help sheet (rules in three illustrated steps, a key
## to every mark, and "Why?" for the last hint), the suit picker after an 8, the menu and
## the end-of-hand sheet.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const CardFace = preload("res://scripts/kit/card_face.gd")
const Glyph = preload("res://scripts/glyph.gd")
const Board = preload("res://scripts/board.gd")

const CREAM := Color("#FBF6E9")
const INK := Color("#1F1630")
const SOFT_INK := Color("#4F4468")
const VIOLET := Color("#4B2F86")
const AMBER := Color("#F2B24A")
const AMBER_EDGE := Color("#8A5A0B")
const LINE := Color("#E0D6EC")
const FELT := Color("#3A2A5C")
const SHADOW := Color(0, 0, 0, 0.4)
const PRIVACY_URL := "https://runlumi.app/games/privacy/"
const SUPPORT_URL := "https://runlumi.app/games/crazy-eights-table/"
const NO_HINT := "No hint used yet."
const MINI := Vector2(38, 54)
const TINY := Vector2(32, 45)
const SUIT_SHOW := [3, 2, 0, 1]  # spades, hearts, clubs, diamonds

var host = null
var help_root: Control = null
var help_return: Control = null
## Opens the menu's web links. Tests replace it to capture the address.
var open_url: Callable = OS.shell_open


func _init(h) -> void:
	host = h


func close_sheets() -> void:
	var layer: Control = host.sheet_layer
	for c in layer.get_children():
		layer.remove_child(c)
		c.queue_free()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	help_root = null


func _sheet(scrollable: bool = true, frac: float = 0.72, cap: float = 660.0, dismissable: bool = true) -> VBoxContainer:
	close_sheets()
	var layer: Control = host.sheet_layer
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.02, 0.1, 0.64)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if dismissable:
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
		var inset := MarginContainer.new()  # keeps buttons clear of the scroll bar and focus rings whole
		inset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for side in ["left", "top", "bottom"]:
			inset.add_theme_constant_override("margin_" + side, 6)
		inset.add_theme_constant_override("margin_right", 14)
		sc.add_child(inset)
		inset.add_child(v)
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
	var fill := AMBER if primary else Color("#EBE3F4")
	Look.dress(b, {"normal": Look.key(fill, 12, AMBER_EDGE if primary else Color("#9B8CB8"), 3),
		"hover": Look.key(fill.lightened(0.08), 12, INK, 3), "pressed": Look.box(AMBER, 12, AMBER_EDGE, 1),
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
	host.render()


func _heading(v: Control, text: String, size: int = 22) -> Label:
	return Look.label(v, text, host.f_title, size, INK)


func _text(v: Control, text: String, size: int = 18, color: Color = INK) -> Label:
	var l := Look.label(v, text, host.f_ui, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _row(sep: int = 6) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", sep)
	return row


func c_of(rank_code: String, suit_i: int) -> int:
	return suit_i * 13 + R.RANKS.find(rank_code)


# ── help ("?") ──────────────────────────────────────────────────────────────
func help_sheet() -> Control:
	return help_root


func open_help() -> void:
	help_return = host.help_btn
	var v := _sheet()
	help_root = v
	v.name = "HelpSheet"
	_heading(v, "How to play", 28)
	_step(v, 1, "Play a card that matches the pile: same suit or same number.", _illus_match())
	_step(v, 2, "An 8 is wild. Play it any time, then name the suit you want.", _illus_wild())
	_step(v, 3, "No match? Draw until you can play. Empty your hand first to win.", _illus_draw())
	_heading(v, "Key")
	_key(v, _mini_back(), "Stock: tap to draw when nothing fits, or to keep a card back" if host.draw_any else "Stock: tap to draw when you cannot play")
	_key(v, _mini(c_of("6", 2)), "Discard pile: play onto this card")
	_key(v, _mini(c_of("9", 2), true), "Raised card: you can play it")
	_key(v, _mini(c_of("4", 1), false, MINI, true), "Dim card: no match right now")
	_key(v, _suit_badge(2), "Current suit: match it, or the number")
	_key(v, _mini(c_of("8", 3), true), "8: wild, play it any time")
	_key(v, _mini(c_of("7", 0), true, MINI, false, "Try"), "Try mark: where the hint points")
	_key(v, _star_icon(), "Star: the score. Lower is better")
	_key(v, _arrow_icon(), "Round arrow: the way play goes, with action cards")
	_key(v, _mini(c_of("2", 0), true), "Action cards (menu): 2 makes the next player draw two")
	_key(v, _mini(c_of("Q", 2), true), "Action cards: queen skips the next player")
	_key(v, _mini(c_of("A", 3), true), "Action cards: ace turns play around")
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
	var num := Look.label(row, str(n), host.f_num, 32, VIOLET)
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
		# Raised cards stand above their own box; the margin keeps them off the words.
		var room := MarginContainer.new()
		room.add_theme_constant_override("margin_top", 8)
		room.add_child(art)
		col.add_child(room)


func _mini(c: int, lifted: bool = false, dims: Vector2 = MINI, dim: bool = false, badge: String = "") -> CardFace:
	var f := CardFace.new()
	f.setup(R.RANKS[R.rank(c)], R.SUITS[R.suit(c)], host.look)
	f.custom_minimum_size = dims
	f.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	f.lifted = lifted
	f.dimmed = dim
	f.badge = badge
	f.focus_mode = Control.FOCUS_NONE
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return f


func _mini_back() -> CardFace:
	var f := _mini(0)
	f.face_down = true
	return f


func _arrow() -> Label:
	var l := Look.label(null, "→", host.f_title, 28, SOFT_INK, HORIZONTAL_ALIGNMENT_CENTER)
	l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.custom_minimum_size = Vector2(30, 0)
	l.accessibility_name = "then"
	return l


func _illus_match() -> Control:
	var row := _row(8)
	row.add_child(_mini(c_of("6", 2)))
	row.add_child(_arrow())
	row.add_child(_mini(c_of("9", 2), true))
	row.add_child(_mini(c_of("6", 0), true))
	return row


func _illus_wild() -> Control:
	var row := _row(8)
	row.add_child(_mini(c_of("8", 3), true))
	row.add_child(_arrow())
	var suits := _row(6)
	for s in SUIT_SHOW:
		suits.add_child(_suit_chip(s, 36))
	row.add_child(suits)
	return row


func _illus_draw() -> Control:
	var row := _row(8)
	row.add_child(_mini_back())
	row.add_child(_arrow())
	row.add_child(_mini(c_of("Q", 1), true))
	return row


## A drawn suit on an ivory rounded chip (cream is the sheet colour, so it gets a line).
func _suit_chip(s: int, side: float) -> Control:
	var p := Panel.new()
	p.custom_minimum_size = Vector2(side, side)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_theme_stylebox_override("panel", Look.box(Color("#FFFFFF"), 10, LINE, 2))
	p.accessibility_name = R.SUIT_WORD[s]
	var g := Glyph.new()
	g.setup(R.SUITS[s], host.suit_ink(s))
	g.position = Vector2(side * 0.2, side * 0.2)
	g.size = Vector2(side * 0.6, side * 0.6)
	p.add_child(g)
	return p


func _suit_badge(s: int) -> Control:
	var p := Panel.new()
	p.custom_minimum_size = Vector2(44, 44)
	p.add_theme_stylebox_override("panel", Look.box(CREAM, 12, AMBER, 4, Color(0, 0, 0, 0.3), 4, Vector2(0, 2)))
	p.accessibility_name = "Current suit"
	var g := Glyph.new()
	g.setup(R.SUITS[s], host.suit_ink(s))
	g.position = Vector2(10, 10)
	g.size = Vector2(24, 24)
	p.add_child(g)
	return p


func _star_icon() -> Control:
	var tint := ColorRect.new()
	tint.color = FELT
	tint.custom_minimum_size = Vector2(44, 40)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var g := Glyph.new()
	g.setup("star", AMBER)
	g.position = Vector2(10, 8)
	g.size = Vector2(24, 24)
	tint.add_child(g)
	return tint


func _arrow_icon() -> Control:
	var tint := ColorRect.new()
	tint.color = FELT
	tint.custom_minimum_size = Vector2(44, 40)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var g := Glyph.new()
	g.setup("cw", host.ON_FELT)
	g.position = Vector2(8, 6)
	g.size = Vector2(28, 28)
	tint.add_child(g)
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


# ── suit picker (after an 8) ────────────────────────────────────────────────
func open_suit() -> void:
	if host.st["phase"] != "suit" or int(host.st["turn"]) != 0:
		return
	if host.sheet_layer.get_child_count() > 0:
		return
	help_return = null
	var v := _sheet(false, 0.72, 660.0, false)
	v.name = "SuitSheet"
	_heading(v, "Name a suit", 28)
	var counts: Array = AI.suit_counts(host.st["hands"][0])
	var best: int = AI.best_suit(host.st["hands"][0], int(host.st["suit"]))
	var grid := GridContainer.new()
	grid.columns = 2 if host.get_viewport_rect().size.x >= 520.0 else 1
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(grid)
	var first: Button = null
	for s in SUIT_SHOW:
		var b := _suit_button(s, counts[s], s == best)
		grid.add_child(b)
		if s == best:
			first = b
	_text(v, "The amber suit is the one you hold most.", 16, SOFT_INK)
	_button(v, "Take the 8 back", func() -> void: host.undo())
	if first != null:
		_focus_later(first)


func _suit_button(s: int, count: int, best: bool) -> Button:
	var b := Button.new()
	b.text = "%s  %d" % [R.SUIT_WORD[s].capitalize(), count]
	b.accessibility_name = "%s, you hold %d" % [R.SUIT_WORD[s].capitalize(), count]
	b.custom_minimum_size = Vector2(0, 66)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_text = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var fill := AMBER if best else Color("#EBE3F4")
	var normal := Look.key(fill, 14, AMBER_EDGE if best else Color("#9B8CB8"), 4)
	var hover := Look.key(fill.lightened(0.08), 14, INK, 4)
	for sb in [normal, hover]:
		(sb as StyleBoxFlat).content_margin_left = 62
		(sb as StyleBoxFlat).content_margin_right = 8
	Look.dress(b, {"normal": normal, "hover": hover, "pressed": Look.box(AMBER, 14, AMBER_EDGE, 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(62, 6, 8, 6)),
		"focus": Look.focus_ring(INK, 14), "ink": INK}, host.f_ui_bold, 20)
	var g := Glyph.new()
	g.setup(R.SUITS[s], host.suit_ink(s))
	var chip := Panel.new()
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_theme_stylebox_override("panel", Look.box(Color("#FFFFFF"), 10, LINE, 2))
	chip.position = Vector2(10, 10)
	chip.size = Vector2(46, 46)
	b.add_child(chip)
	g.position = Vector2(8, 8)
	g.size = Vector2(30, 30)
	chip.add_child(g)
	b.pressed.connect(func() -> void:
		host.motion.press(b)
		host.choose_suit(s))
	return b


# ── menu ────────────────────────────────────────────────────────────────────
func open_menu() -> void:
	help_return = host.menu_btn
	var v := _sheet()
	_heading(v, "Crazy Eights Table", 28)
	if host.games_played > 0:
		Look.label(v, "Games won %d of %d" % [host.games_won, host.games_played], host.f_ui_bold, 18, INK)
	if host.hands_played > 0:
		Look.label(v, "Hands won %d of %d" % [host.hands_won, host.hands_played], host.f_ui, 18, INK)
	v.add_child(_switch("ReduceMotionToggle", "Reduce motion", host.reduced_motion, func(on: bool) -> void:
		host.reduced_motion = on
		host.motion.reduced_motion = on
		host.persist()))
	v.add_child(_switch("FourColourToggle", "Four-colour suits", host.four_colour, func(on: bool) -> void:
		host.four_colour = on
		host.look["four_color"] = on
		for f in host.faces.values():
			(f as CardFace).queue_redraw()
		host.persist()
		host.render()))
	Feedback.attach_toggles(host)
	_heading(v, "Opponents", 22)
	var opp := _row(8)
	opp.add_to_group("opponent_buttons")
	v.add_child(opp)
	for n in [1, 2, 3]:
		_opp_button(opp, n)
	_text(v, "Changing the number starts a new game.", 16, SOFT_INK)
	_heading(v, "House rules", 22)
	v.add_child(_switch("DrawAnyToggle", "Draw even if a card fits", host.draw_any, func(on: bool) -> void:
		host.set_draw_any(on)))
	v.add_child(_switch("DrawOneToggle", "Draw one card, then pass", host.draw_one, func(on: bool) -> void:
		host.set_draw_one(on)))
	v.add_child(_switch("ActionCardsToggle", "Action cards", host.actions, func(on: bool) -> void:
		host.set_actions(on)))
	_text(v, "2: next player draws two and misses a turn. Queen: skip. Ace: reverse (a skip with one opponent).", 16, SOFT_INK)
	v.add_child(_switch("SingleHandToggle", "One hand only", host.single, func(on: bool) -> void:
		host.set_single(on)))
	_button(v, "New game", func() -> void:
		close_sheets()
		host.new_game())
	_text(v, "Cards left in a hand score against you: 8 is 50, J Q K 10 are 10, ace is 1, others their number. At 100 the lowest total wins.", 16, SOFT_INK)
	_text(v, "Every deal comes from its hand number. The computer sees only its own cards and the pile.", 16, SOFT_INK)
	_text(v, "No ads, no account. Plays offline. Sends anonymous usage statistics (you can switch this off).", 16, SOFT_INK)
	_button(v, "Privacy policy", func() -> void: open_url.call(PRIVACY_URL)).name = "PrivacyButton"
	_button(v, "Support", func() -> void: open_url.call(SUPPORT_URL)).name = "SupportButton"
	_button(v, "Close", _close_and_return, true)


func _opp_button(row: HBoxContainer, n: int) -> void:
	var on: bool = host.opponents == n
	var b := Button.new()
	b.text = str(n)
	b.accessibility_name = "%d opponent%s%s" % [n, "" if n == 1 else "s", ", selected" if on else ""]
	b.custom_minimum_size = Vector2(0, 52)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fill := AMBER if on else Color("#EBE3F4")
	Look.dress(b, {"normal": Look.key(fill, 12, AMBER_EDGE if on else Color("#9B8CB8"), 3 if on else 2),
		"hover": Look.key(fill.lightened(0.08), 12, INK, 3), "pressed": Look.box(AMBER, 12, AMBER_EDGE, 1),
		"focus": Look.focus_ring(INK, 12), "ink": INK}, host.f_num, 26)
	b.pressed.connect(func() -> void:
		close_sheets()
		host.set_opponents(n))
	row.add_child(b)


func _switch(node_name: String, text: String, on: bool, cb: Callable) -> CheckButton:
	var b := CheckButton.new()
	b.name = node_name
	b.text = text
	b.accessibility_name = text
	b.button_pressed = on
	b.add_theme_font_override("font", host.f_ui_bold)
	b.add_theme_font_size_override("font_size", 18)
	# Every state: a switched-on label fell back to the theme's white and vanished on the sheet.
	for state in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(state, INK)
	b.custom_minimum_size.y = 48
	Look.dress_switch(b, VIOLET, Color("#8E82A8"), CREAM)
	b.toggled.connect(cb)
	return b


# ── end of hand ─────────────────────────────────────────────────────────────
func _title_for(res: Dictionary, match_win: int) -> String:
	if match_win == 0:
		return "You win the game"
	if match_win > 0:
		return "%s wins the game" % host.pname(match_win)
	var winner: int = res.get("winner", -1)
	if str(res.get("kind", "")) == "blocked":
		return "Blocked table"
	return "You went out" if winner == 0 else "%s went out" % host.pname(winner)


## One player's leftover cards, overlapped if there are many, with the points they add.
func _hand_row(v: VBoxContainer, who: int, res: Dictionary) -> void:
	var hand: Array = host.st["hands"][who]
	var winner: int = res["winner"]
	var cap: String
	if who == winner:
		cap = "%s · %s" % [host.pname(who), "out" if res["kind"] == "out" else "lowest hand"]
	else:
		cap = "%s · +%d" % [host.pname(who), int(res["added"][who])]
	var l := Look.label(v, cap, host.f_ui_bold, 16, SOFT_INK)
	l.accessibility_name = cap
	if hand.is_empty():
		return
	var row := _row(0)
	row.accessibility_name = "%s cards" % host.pname(who)
	var avail := 300.0
	var step: float = minf(TINY.x + 4.0, (avail - TINY.x) / maxf(float(hand.size() - 1), 1.0))
	row.add_theme_constant_override("separation", int(step - TINY.x))
	for c in Board.sorted_hand(hand):
		row.add_child(_mini(c, false, TINY))
	v.add_child(row)


func show_hand_end() -> void:
	if host.st["phase"] != "over":
		return
	var res: Dictionary = host.st["result"]
	var mw: int = R.match_winner(host.scores, host.single, int(res["winner"]))
	var v := _sheet(true, 0.92, 300.0 + 90.0 * host.players())
	var title := Look.label(v, _title_for(res, mw), host.f_title, 30, INK, HORIZONTAL_ALIGNMENT_CENTER, true)
	title.accessibility_name = title.text
	var parts: Array = []
	for p in host.players():
		parts.append("%s %d" % [host.pname(p), int(host.scores[p])])
	var score := Look.label(v, " · ".join(parts), host.f_ui_bold, 20, INK, HORIZONTAL_ALIGNMENT_CENTER, true)
	score.accessibility_name = "Scores: " + score.text
	for p in host.players():
		_hand_row(v, p, res)
	var nx := _button(v, "New game" if mw >= 0 else "Next hand", func() -> void:
		close_sheets()
		host.next_hand(), true)
	_focus_later(nx)
	_button(v, "View the table", _close_and_return)
	if int(res["winner"]) == 0 and not host.motion.reduced_motion:
		host.motion.celebrate(host.fx_layer, host.board.root.get_global_rect().get_center(), [VIOLET, AMBER, CREAM])
	Feedback.play("solve" if int(res["winner"]) == 0 else "chime", host)


## Focuses a sheet button on the next frame, if the sheet is still open.
func _focus_later(b: Control) -> void:
	(func() -> void:
		if is_instance_valid(b) and b.is_inside_tree():
			b.grab_focus()).call_deferred()
