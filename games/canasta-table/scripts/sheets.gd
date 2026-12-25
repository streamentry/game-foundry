extends RefCounted
## Canasta Table sheets: the "?" help sheet (rules in three illustrated steps, a key to
## every mark, the house rules, and "Why?" for the last hint), the menu and the
## end-of-hand sheet.

const R = preload("res://scripts/rules.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Card = preload("res://scripts/canasta_card.gd")
const Tile = preload("res://scripts/meld_tile.gd")
const MeldMark = preload("res://scripts/meld_mark.gd")
const Board = preload("res://scripts/board.gd")
const Goals = preload("res://scripts/goal_strip.gd")

const CREAM := Color("#F8F1DE")
const INK := Color("#1B1A14")
const SOFT_INK := Color("#4A4636")
const FOREST := Color("#0F4630")
const BRASS := Color("#CFA24A")
const BRASS_EDGE := Color("#7A5A12")
const LINE := Color("#DDD0AE")
const FELT := Color("#0F4630")
const SHADOW := Color(0, 0, 0, 0.4)
const NO_HINT := "No hint used yet."
const MINI := Vector2(38, 54)
const TINY := Vector2(32, 45)
const FOOT_RULES := [
	"Three decks with jokers. You each get 11 cards in hand and 11 face down: the foot.",
	"The pile gives you its top seven cards, for two natural cards that match the top one.",
	"A group holds at most three wild cards. A finished canasta takes no more of them.",
	"First melds need 50, 90, 120 and 150 points in rounds 1 to 4.",
	"Clean canasta 500, dirty 300, going out 100, each red 3 100. No melds: red 3s count against you.",
	"Cards left in your hand and your foot count against you. Four rounds; the higher score wins.",
	"Black 3s cannot be melded. Discard one to block the pile.",
	"Card values: joker 50, 2 and ace 20, 8 to king 10, 3 to 7 five.",
]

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
	dim.color = Color(0.0, 0.07, 0.03, 0.66)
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
	var fill := BRASS if primary else Color("#EDE5CC")
	Look.dress(b, {"normal": Look.key(fill, 12, BRASS_EDGE if primary else Color("#A89B72"), 3),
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
	var foot: bool = host.mode == R.FOOT
	_heading(v, "Hand and Foot" if foot else "How to play", 28)
	if foot:
		_step(v, 1, "Each turn: draw two cards or take the pile, meld if you can, then discard one.", _illus_turn())
		_step(v, 2, "Meld three or more of one rank. Play every card in your hand to pick up your foot.", _illus_foot())
		_step(v, 3, "To go out, finish your foot with a clean and a dirty canasta on the table.", _illus_goals())
	else:
		_step(v, 1, "Each turn: draw a card or take the pile, meld if you can, then discard one.", _illus_turn())
		_step(v, 2, "Meld three or more of one rank. Twos and jokers are wild: up to three per group.", _illus_group())
		_step(v, 3, "Take the pile with two matching cards. If it is frozen, they must be natural.", _illus_pile())
	_heading(v, "Key")
	_key(v, _mini_back(), "Stock: tap to draw %s" % ("two cards" if foot else "the top card"))
	_key(v, _mini(R.deal(1)["discard"][0]), "Discard pile: tap to take it, or to discard a lifted card")
	_key(v, _mini(R.deal(1)["hands"][0][0], true), "Lifted card: lift cards, then tap Meld or Discard")
	_key(v, _mark("set"), "Three dots under cards: enough of one rank for a group")
	_key(v, _mark("pair"), "Two dots under cards: a pair, one more card needed")
	_key(v, _star_icon(), "Star: a wild card, a 2 or a joker")
	_key(v, _tile(8, 4, 1), "Group on the table: its rank, and how many cards it holds")
	if foot:
		_key(v, _tile(12, 7, 0), "Filled crown: a clean canasta, seven cards and no wild card")
		_key(v, _tile(12, 7, 2), "Outlined crown: a dirty canasta, seven cards with a wild card")
		_key(v, _goal_icon(0), "Card with a ring: your foot is still face down. A check: picked up")
		_key(v, _goal_icon(1), "Crowns with a check: that canasta is made, so you need it no more")
		_key(v, _pile_icon("snow"), "Snowflake: the pile always needs two natural cards from your hand")
	else:
		_key(v, _tile(12, 7, 0), "Filled crown: a natural canasta, seven cards and no wild card")
		_key(v, _tile(12, 7, 2), "Outlined crown: a mixed canasta, seven cards with a wild card")
		_key(v, _pile_icon("snow"), "Snowflake: the pile is frozen, so use two natural cards")
	_key(v, _pile_icon("block"), "Bar in a circle: the top card blocks the pile")
	_key(v, _red3_icon(), "Red 3: a bonus card, set aside for you at once")
	_key(v, _chip_icon(), "Opening: points you have laid, then points you need")
	_key(v, _mini_back(), "Computer's hand: the number is how many cards it holds")
	_key(v, _mini(R.deal(2)["hands"][0][3], true), "Lit outline: where the hint points")
	_key(v, _new_tile(), "Brass dot: the computer laid or grew this group")
	_heading(v, "House rules")
	for line in FOOT_RULES if foot else ["A canasta is seven or more of a rank: natural scores 500, mixed 300.",
			"Your first melds need 50 points. The minimum is 90 from 1500 and 120 from 3000.",
			"You may go out only with a canasta. Going out scores 100. Red 3s score 100 each.",
			"Black 3s cannot be melded. Discard one to block the pile.",
			"A canasta takes no more wild cards. Cards left in hand count against you.",
			"Card values: joker 50, 2 and ace 20, 8 to king 10, 3 to 7 five."]:
		_text(v, line, 16, SOFT_INK)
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
	var num := Look.label(row, str(n), host.f_num, 30, FOREST)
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


func c_of(rank_code: String, suit_i: int) -> int:
	return suit_i * 13 + R.RANKS.find(rank_code)


func _mini(c: int, lifted: bool = false, dims: Vector2 = MINI) -> Card:
	var f := Card.new()
	if R.is_joker(c):
		f.setup("JK", "J", host.look)
	else:
		f.setup(R.RANKS[R.rank(c)], R.SUITS[R.suit(c)], host.look)
	f.custom_minimum_size = dims
	f.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	f.lifted = lifted
	f.focus_mode = Control.FOCUS_NONE
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return f


func _mini_back() -> Card:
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
	l.custom_minimum_size = Vector2(26, 0)
	l.accessibility_name = "then"
	return l


func _illus_turn() -> Control:
	var row := _row(6)
	row.add_child(_mini_back())
	row.add_child(_arrow())
	row.add_child(_mini(c_of("9", 2)))
	row.add_child(_arrow())
	row.add_child(_mini(c_of("K", 3)))
	return row


func _illus_group() -> Control:
	var row := _row(4)
	row.add_child(_mini(c_of("9", 0)))
	row.add_child(_mini(c_of("9", 1)))
	row.add_child(_mini(c_of("2", 2)))
	row.add_child(_arrow())
	row.add_child(_tile(8, 3, 1))
	return row


func _illus_pile() -> Control:
	var row := _row(4)
	row.add_child(_pile_icon("snow"))
	row.add_child(_mini(c_of("5", 3)))
	row.add_child(_arrow())
	row.add_child(_mini(c_of("5", 0)))
	row.add_child(_mini(c_of("5", 1)))
	return row


func _illus_foot() -> Control:
	var row := _row(4)
	for s in [0, 1, 2]:
		row.add_child(_mini(c_of("J", s)))
	row.add_child(_arrow())
	row.add_child(_mini_back())
	return row


func _illus_goals() -> Control:
	var row := _row(8)
	row.add_child(_tile(12, 7, 0))
	row.add_child(_tile(8, 7, 2))
	return row


## One mark of the going-out strip: 0 the foot still to pick up, 1 a clean canasta made.
func _goal_icon(kind: int) -> Control:
	var i := Goals.new(host)
	i.done = [false, true, true]
	i.position = Vector2(4.0 - kind * Goals.SLOT_W, 4)
	i.size = Vector2(Goals.WIDTH, 34)
	var box := _holder(i, Vector2(56, 42))
	box.clip_contents = true
	return box


func _holder(icon: Control, size: Vector2) -> Control:
	var tint := ColorRect.new()
	tint.color = FELT
	tint.custom_minimum_size = size
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tint.add_child(icon)
	return tint


func _mark(kind: String) -> MeldMark:
	var m := MeldMark.new()
	m.setup(kind, host.BRASS if kind == "set" else host.PALE, host.INK, "Three dots" if kind == "set" else "Two dots")
	m.custom_minimum_size = Vector2(56, 18)
	return m


func _tile(rank_i: int, count: int, wilds: int) -> Control:
	var t := Tile.new()
	t.setup(rank_i, count, wilds, host.look, false)
	t.custom_minimum_size = Vector2(48, 58)
	return t


func _new_tile() -> Control:
	var t := _tile(8, 3, 0)
	t.fresh = true
	return t


func _star_icon() -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(44, 44)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		Card.draw_star(c, Vector2(22, 23), 16.0, host.BRASS, host.INK))
	return c


func _pile_icon(kind: String) -> Control:
	var i: Control = Board._Snow.new(host) if kind == "snow" else Board._Block.new(host)
	i.position = Vector2(7, 6)
	i.size = Vector2(30, 30)
	return _holder(i, Vector2(44, 42))


func _red3_icon() -> Control:
	var i := Board._Red3.new(host)
	i.position = Vector2(10, 6)
	i.size = Vector2(Board.ICON_W, 30)
	return _holder(i, Vector2(44, 42))


func _chip_icon() -> Control:
	var i := Board._OpenChip.new(host)
	i.laid = 35
	i.need = 50
	i.position = Vector2(0, 4)
	i.size = Vector2(120, 32)
	return _holder(i, Vector2(124, 42))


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
	_heading(v, "Canasta Table", 28)
	if host.games_played > 0:
		Look.label(v, "Games won %d of %d" % [host.games_won, host.games_played], host.f_ui_bold, 18, INK)
	if int(host.stats["hands"]) > 0:
		var s: Dictionary = host.stats
		Look.label(v, "Hands played %d · Canastas %d · Best hand %d" % [s["hands"], s["canastas"], s["best_hand"]], host.f_ui_bold, 18, INK).name = "LedgerLabel"
	var other: String = R.CLASSIC if host.mode == R.FOOT else R.FOOT
	_button(v, "Play Classic Canasta" if host.mode == R.FOOT else "Play Hand and Foot", func() -> void:
		host.set_mode(other)).name = "ModeButton"
	_text(v, "Your %s game waits for you." % ("Hand and Foot" if host.mode == R.FOOT else "Classic"), 16, SOFT_INK)
	v.add_child(_switch("ReduceMotionToggle", "Reduce motion", host.reduced_motion, func(on: bool) -> void:
		host.reduced_motion = on
		host.motion.reduced_motion = on
		host.persist()))
	v.add_child(_switch("FourColourToggle", "Four-colour suits", host.four_colour, func(on: bool) -> void:
		host.four_colour = on
		host.look["four_color"] = on
		for f in host.faces.values():
			(f as Card).queue_redraw()
		host.persist()))
	Feedback.attach_toggles(host)
	v.add_child(_switch("OneHandToggle", "One hand only", host.one_hand, func(on: bool) -> void:
		host.one_hand = on
		host.persist()
		host.render()))
	_button(v, "New game", func() -> void:
		close_sheets()
		host.new_game())
	_text(v, "One hand only: a single hand, and the higher score wins. Otherwise %s." % ("the higher score after four rounds" if host.mode == R.FOOT else "the first to 5000 wins"), 16, SOFT_INK)
	_text(v, "Fair play: a plain shuffle, and the computer never looks at your cards.", 16, SOFT_INK)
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
	Look.dress_switch(b, FOREST, Color("#8F9A8C"), CREAM)
	b.toggled.connect(cb)
	return b


# ── end of hand ─────────────────────────────────────────────────────────────
func _title_for(res: Dictionary, gr: int) -> String:
	if gr == 0:
		return "You win the game"
	if gr == 1:
		return "Computer wins the game"
	if gr == 2:
		return "The game is tied"
	if res.get("kind") == "stock":
		return "Stock ran out"
	return "You went out" if res.get("out", -1) == 0 else "Computer went out"


func _cell(grid: GridContainer, text: String, bold: bool = false, align: int = HORIZONTAL_ALIGNMENT_RIGHT) -> void:
	var l := Look.label(grid, text, host.f_ui_bold if bold else host.f_ui, 18, INK, align)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.accessibility_name = text


func _score_table(v: VBoxContainer, res: Dictionary) -> void:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 4)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(grid)
	_cell(grid, "", false, HORIZONTAL_ALIGNMENT_LEFT)
	_cell(grid, "You", true)
	_cell(grid, "Computer", true)
	var a: Dictionary = res["sides"][0]
	var b: Dictionary = res["sides"][1]
	for item in [["Melds", "melds"], ["Canastas", "canastas"], ["Red 3s", "reds"], ["Went out", "out"], ["Cards left", "hand"]]:
		_cell(grid, item[0], false, HORIZONTAL_ALIGNMENT_LEFT)
		_cell(grid, str(a[item[1]]))
		_cell(grid, str(b[item[1]]))
	_cell(grid, "Total", true, HORIZONTAL_ALIGNMENT_LEFT)
	_cell(grid, str(a["total"]), true)
	_cell(grid, str(b["total"]), true)


func show_hand_end() -> void:
	if host.st["phase"] != "over":
		return
	var res: Dictionary = host.st["result"]
	var gr: int = host.game_result()
	var v := _sheet(true, 0.92, 590.0)
	var title := Look.label(v, _title_for(res, gr), host.f_title, 28, INK, HORIZONTAL_ALIGNMENT_CENTER, true)
	title.accessibility_name = title.text
	var winner: int = res.get("winner", -1)
	if winner >= 0:
		var who := "You" if winner == 0 else "Computer"
		var big := Look.label(v, "+%d" % res["points"][winner], host.f_num, 40, FOREST, HORIZONTAL_ALIGNMENT_CENTER)
		big.accessibility_name = "%s scored %d this hand" % [who, res["points"][winner]]
	_score_table(v, res)
	if not host.one_hand:
		var score := Look.label(v, "Game: You %d · Computer %d" % [host.scores[0], host.scores[1]], host.f_ui_bold, 20, INK, HORIZONTAL_ALIGNMENT_CENTER)
		score.accessibility_name = score.text
		score.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var nx := _button(v, "New game" if gr >= 0 else host.next_label(), func() -> void:
		close_sheets()
		host.next_hand(), true)
	_focus_later(nx)
	_button(v, "View the table", close_sheets)
	if winner == 0 and not host.motion.reduced_motion:
		host.motion.celebrate(host.fx_layer, host.board.root.get_global_rect().get_center(), [FOREST, BRASS, CREAM])
	Feedback.play("solve" if winner == 0 else "chime", host)


## Focuses a sheet button on the next frame, if the sheet is still open.
func _focus_later(b: Control) -> void:
	(func() -> void:
		if is_instance_valid(b) and b.is_inside_tree():
			b.grab_focus()).call_deferred()
