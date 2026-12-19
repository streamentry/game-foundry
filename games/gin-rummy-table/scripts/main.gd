extends Control
## Gin Rummy Table: flow, state and persistence. Rules live in rules.gd, the computer
## in ai.gd, the cards in board.gd, sheets in sheets.gd. Identity: burgundy felt, brass
## accent, cream cards. See ../DESIGN.md.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Look = preload("res://scripts/kit/skin.gd")
const CardFace = preload("res://scripts/kit/card_face.gd")
const Board = preload("res://scripts/board.gd")
const Sheets = preload("res://scripts/sheets.gd")

const FELT := Color("#4A1426")
const FELT_DEEP := Color("#2B0A16")
const SLOT := Color("#611F37")
const SLOT_EDGE := Color("#D69AA7")
const ON_FELT := Color("#F8EAE2")
const CREAM := Color("#FAF3E4")
const INK := Color("#241018")
const BRASS := Color("#D9A441")
const BRASS_EDGE := Color("#7C5A14")
const SAGE := Color("#9CCFB2")
const CARD_RED := Color("#B3261E")
const CARD_BLUE := Color("#1F5AA6")
const CARD_GREEN := Color("#2E6B3A")
const CARD_BACK := Color("#1F3A4D")

const SAVE := "user://gin_rummy_v1.json"
const COACH := [
	"Draw a card: tap the stock or the pile.",
	"Tap a card to pick it, then Discard.",
	"Make runs and sets. Knock at 10 or less.",
]
const AI_DELAY := 0.8

var hand_no := 1
var scores: Array = [0, 0]
var st: Dictionary = {}
var sel := -1
var hint_card := -1
var hint_pile := ""
var why_text := ""
var note := ""
var coach_step := 0
var undo_stack: Array = []
var busy := false
var reduced_motion := false
var four_colour := false
var instant := false
var games_played := 0
var games_won := 0
var hands_played := 0
var hands_won := 0
var gins := 0
var opp_anchor := Vector2.ZERO
var pending: Variant = null

var f_title: Font
var f_num: Font
var f_ui: Font
var f_ui_bold: Font
var look: Dictionary = {}
var motion := Motion.new()
var board: Board
var sheets: Sheets
var scroll: ScrollContainer
var margin: MarginContainer
var page: VBoxContainer
var fx_layer: Control
var sheet_layer: Control
var faces: Dictionary = {}
var title_sub: Label
var status: Label
var help_btn: Button
var menu_btn: Button
var undo_btn: Button
var hint_btn: Button
var knock_btn: Button
var key_btn: Button


func _ready() -> void:
	motion.owner = self
	instant = DisplayServer.get_name() == "headless"
	_fonts()
	_load()
	motion.reduced_motion = reduced_motion
	board = Board.new(self)
	sheets = Sheets.new(self)
	_build()
	Display.watch(self)
	get_viewport().size_changed.connect(_layout)
	if pending is Dictionary and _restore(pending):
		pass
	else:
		start_hand(hand_no)
	pending = null
	_layout()
	if st["phase"] == "over":
		sheets.show_hand_end.call_deferred()
	elif st["turn"] == 1:
		_ai_turn()


func _fonts() -> void:
	f_title = Look.font("res://fonts/IBMPlexSerif-Bold.ttf", 700)
	f_num = Look.font("res://fonts/IBMPlexSerif-Bold.ttf", 700)
	f_ui = Look.font("res://fonts/AtkinsonHyperlegible-Regular.ttf", 400)
	f_ui_bold = Look.font("res://fonts/AtkinsonHyperlegible-Bold.ttf", 700)
	look = {
		"paper": CREAM, "ink": INK, "red": CARD_RED, "blue": CARD_BLUE, "green": CARD_GREEN,
		"back": CARD_BACK, "back_ink": Color("#E8D2A0"), "edge": Color(0, 0, 0, 0.3), "select": BRASS,
		"font": f_num, "radius": 7, "four_color": four_colour,
	}


# ── persistence ─────────────────────────────────────────────────────────────
func _is_num(v: Variant) -> bool:
	return (v is int or v is float) and not is_nan(float(v)) and not is_inf(float(v))


func _int_or(v: Variant, lo: int, hi: int, fallback: int) -> int:
	return clampi(int(v), lo, hi) if _is_num(v) else fallback


func _load() -> void:
	var s := read_data()
	hand_no = _int_or(s.get("hand_no"), 1, 999999, 1)
	var sc: Variant = s.get("scores")
	scores = [0, 0]
	if sc is Array and sc.size() == 2:
		scores = [_int_or(sc[0], 0, 999, 0), _int_or(sc[1], 0, 999, 0)]
	var c: Variant = s.get("coach", 0 if s.is_empty() else COACH.size())
	coach_step = clampi(int(c), 0, COACH.size()) if _is_num(c) else COACH.size()
	reduced_motion = s.get("reduced_motion", false) == true
	four_colour = s.get("four_colour", false) == true
	look["four_color"] = four_colour
	games_played = _int_or(s.get("games_played"), 0, 1000000, 0)
	games_won = _int_or(s.get("games_won"), 0, games_played, 0)
	hands_played = _int_or(s.get("hands_played"), 0, 1000000, 0)
	hands_won = _int_or(s.get("hands_won"), 0, hands_played, 0)
	gins = _int_or(s.get("gins"), 0, hands_won, 0)
	pending = s.get("game")


func snapshot() -> Dictionary:
	return {"state": st, "undo": undo_stack}


func _restore(g: Dictionary) -> bool:
	if not R.valid(g.get("state")):
		return false
	st = R.normalised(g["state"])
	hand_no = int(st["number"]) if int(st["number"]) >= 1 else hand_no
	undo_stack.clear()
	var hist: Variant = g.get("undo", [])
	if hist is Array:
		for h in hist:
			if R.valid(h):
				undo_stack.append(R.normalised(h))
	if st["turn"] != 0 or st["phase"] == "over":
		undo_stack.clear()
	_clear_marks()
	note = ""
	why_text = ""
	return true


func persist() -> void:
	save_data({"hand_no": hand_no, "scores": scores, "coach": coach_step, "reduced_motion": reduced_motion,
		"four_colour": four_colour, "games_played": games_played, "games_won": games_won,
		"hands_played": hands_played, "hands_won": hands_won, "gins": gins, "game": snapshot()})


func save_data(v: Dictionary) -> bool:
	var f := FileAccess.open(SAVE + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("Save failed: %s" % FileAccess.get_open_error())
		return false
	f.store_string(JSON.stringify({"version": 1, "state": v}))
	f.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(SAVE + ".tmp"), ProjectSettings.globalize_path(SAVE)) == OK


func read_data() -> Dictionary:
	if not FileAccess.file_exists(SAVE):
		return {}
	var f := FileAccess.open(SAVE, FileAccess.READ)
	if f == null or f.get_length() > 400000:
		return {}
	var v: Variant = JSON.parse_string(f.get_as_text())
	if v is Dictionary and v.get("version") == 1 and v.get("state") is Dictionary:
		return v["state"]
	return {}


# ── build ───────────────────────────────────────────────────────────────────
func _ghost(text: String, a11y: String, w: float) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = a11y
	b.custom_minimum_size = Vector2(w, 48)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var pad := Vector4(8, 6, 8, 6)
	Look.dress(b, {"normal": Look.box(Color(0, 0, 0, 0), 24, ON_FELT.darkened(0.25), 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad),
		"hover": Look.box(SLOT, 24, ON_FELT, 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad),
		"pressed": Look.box(BRASS, 24, BRASS_EDGE, 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad),
		"disabled": Look.box(Color(0, 0, 0, 0), 24, ON_FELT.darkened(0.6), 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad),
		"focus": Look.focus_ring(BRASS, 24), "ink": ON_FELT, "ink_disabled": ON_FELT.darkened(0.45)}, f_ui_bold, 18)
	return b


func _key_button(text: String, a11y: String, w: float) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = a11y
	b.custom_minimum_size = Vector2(w, 52)
	var pad := Vector4(8, 6, 8, 6)
	var normal := Look.key(BRASS, 14, BRASS_EDGE, 4)
	var hover := Look.key(BRASS.lightened(0.08), 14, BRASS_EDGE, 4)
	for sb in [normal, hover]:
		(sb as StyleBoxFlat).content_margin_left = pad.x
		(sb as StyleBoxFlat).content_margin_right = pad.z
	Look.dress(b, {"normal": normal, "hover": hover, "pressed": Look.box(BRASS_EDGE, 14, BRASS_EDGE, 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad),
		"disabled": Look.box(SLOT, 14, SLOT, 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad),
		"focus": Look.focus_ring(ON_FELT, 14), "ink": INK, "ink_disabled": SLOT_EDGE}, f_ui_bold, 18)
	return b


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = FELT
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	Look.texture_layer(self, Look.grain(FELT_DEEP, 0.1, 128, 31))
	scroll = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	margin = MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 12)
	scroll.add_child(margin)
	page = VBoxContainer.new()
	page.add_theme_constant_override("separation", 8)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(page)
	SafeArea.attach(scroll)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", -2)
	row.add_child(titles)
	var title := Look.label(titles, "Gin Rummy Table", f_title, 24, ON_FELT, HORIZONTAL_ALIGNMENT_LEFT, true)
	title.accessibility_name = "Gin Rummy Table"
	title_sub = Look.label(titles, "", f_ui, 16, ON_FELT.darkened(0.08), HORIZONTAL_ALIGNMENT_LEFT, true)
	help_btn = _ghost("?", "Help", 48)
	help_btn.add_theme_font_override("font", f_title)
	help_btn.add_theme_font_size_override("font_size", 24)
	help_btn.pressed.connect(func() -> void:
		motion.press(help_btn)
		sheets.open_help())
	row.add_child(help_btn)
	menu_btn = _ghost("Menu", "Open menu", 76)
	menu_btn.pressed.connect(func() -> void:
		motion.press(menu_btn)
		sheets.open_menu())
	row.add_child(menu_btn)
	board.root = Control.new()
	board.root.custom_minimum_size = Vector2(0, 400)
	board.root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(board.root)
	board.build()
	board.root.resized.connect(board.snap_place)
	status = Look.label(page, "", f_ui_bold, 18, ON_FELT, HORIZONTAL_ALIGNMENT_CENTER, true)
	status.custom_minimum_size.y = 30
	status.accessibility_name = "Status"
	var actions := HFlowContainer.new()
	actions.add_theme_constant_override("h_separation", 8)
	actions.add_theme_constant_override("v_separation", 8)
	actions.alignment = FlowContainer.ALIGNMENT_CENTER
	page.add_child(actions)
	undo_btn = _ghost("Undo", "Undo", 68)
	undo_btn.pressed.connect(func() -> void:
		motion.press(undo_btn)
		undo())
	actions.add_child(undo_btn)
	hint_btn = _ghost("Hint", "Hint", 68)
	hint_btn.pressed.connect(func() -> void:
		motion.press(hint_btn)
		hint())
	actions.add_child(hint_btn)
	key_btn = _key_button("Discard", "Discard", 100)
	key_btn.pressed.connect(func() -> void:
		motion.press(key_btn)
		_on_key())
	actions.add_child(key_btn)
	knock_btn = _key_button("Knock", "Knock", 100)
	knock_btn.pressed.connect(func() -> void:
		motion.press(knock_btn)
		knock())
	actions.add_child(knock_btn)
	scroll.resized.connect(_fit_page)
	fx_layer = _layer()
	fx_layer.z_index = 90
	sheet_layer = _layer()
	sheet_layer.z_index = 100


func _layer() -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	return c


func _layout() -> void:
	_fit_page()
	render()


func _fit_page() -> void:
	if scroll == null or margin == null:
		return
	margin.custom_minimum_size.y = maxf(0.0, scroll.size.y)


func _clear_marks() -> void:
	sel = -1
	hint_card = -1
	hint_pile = ""


# ── flow ────────────────────────────────────────────────────────────────────
func start_hand(n: int) -> void:
	sheets.close_sheets()
	hand_no = clampi(n, 1, 999999)
	st = R.deal(hand_no)
	undo_stack.clear()
	_clear_marks()
	why_text = ""
	note = ""
	busy = false
	persist()
	render()
	if st["turn"] == 1 and is_inside_tree():
		_ai_turn()


func new_game() -> void:
	sheets.close_sheets()
	scores = [0, 0]
	start_hand(hand_no + 1)


func next_hand() -> void:
	if R.match_winner(scores) >= 0:
		new_game()
	else:
		start_hand(hand_no + 1)


func my_turn() -> bool:
	return not busy and st["turn"] == 0 and st["phase"] != "over"


func can_undo() -> bool:
	return my_turn() and not undo_stack.is_empty()


func _push_undo() -> void:
	undo_stack.append(R.copy(st))


func undo() -> void:
	if not can_undo():
		return
	st = undo_stack.pop_back()
	_clear_marks()
	note = ""
	Feedback.play("tap", self)
	persist()
	render()


func _refuse(message: String, card: int = -1) -> void:
	note = message
	Feedback.play("error", self)
	if card >= 0:
		motion.shake(face(card))
	render()


func tap_stock() -> void:
	if busy or st["phase"] == "over":
		return
	if not R.can_draw(st, 0, "stock"):
		_refuse("Discard a card first." if st["phase"] == "discard" else "Wait for your turn.")
		return
	_take("stock")


func tap_discard() -> void:
	if busy or st["phase"] == "over":
		return
	if st["phase"] == "draw":
		if R.can_draw(st, 0, "discard"):
			_take("discard")
		else:
			_refuse("Wait for your turn.")
		return
	if sel < 0:
		_refuse("Pick a card to discard first.")
		return
	_discard(sel)


func _take(from: String) -> void:
	_push_undo()
	var before: Array = (st["hands"][0] as Array).duplicate()
	st = R.draw(st, 0, from)
	for c in st["hands"][0]:
		if not c in before and from == "stock":
			board.spawn[c] = board.stock_card.position
	_clear_marks()
	note = ""
	coach_step = maxi(coach_step, 1)
	Feedback.play("place", self)
	persist()
	render()


func tap_card(c: int) -> void:
	if busy or st["phase"] == "over":
		return
	var pile: Array = st["discard"]
	if not pile.is_empty() and pile.back() == c and not c in st["hands"][0]:
		tap_discard()
		return
	if not c in st["hands"][0]:
		return
	hint_card = -1
	hint_pile = ""
	if st["phase"] != "discard" or st["turn"] != 0:
		_refuse("Draw a card first.", c)
		return
	if c == st["taken"]:
		_refuse("You just took that card.", c)
		return
	sel = -1 if sel == c else c
	note = ""
	if sel >= 0:
		coach_step = maxi(coach_step, 2)
	Feedback.play("tap", self)
	render()
	if sel >= 0:
		motion.pop(face(c), 0.6)


func _on_key() -> void:
	if st["phase"] == "over":
		next_hand()
	elif sel >= 0:
		_discard(sel)


func _discard(c: int) -> void:
	if not R.can_discard(st, 0, c):
		_refuse("You just took that card.", c)
		return
	st = R.discard(st, 0, c)
	undo_stack.clear()
	_clear_marks()
	note = ""
	coach_step = COACH.size()
	Feedback.play("place", self)
	persist()
	if st["phase"] == "over":
		_end_hand()
	else:
		render()
		_ai_turn()


func knock() -> void:
	if not my_turn() or sel < 0 or not R.can_knock(st, 0, sel):
		return
	st = R.knock(st, 0, sel)
	undo_stack.clear()
	_clear_marks()
	note = ""
	coach_step = COACH.size()
	_end_hand()


func _end_hand() -> void:
	var res: Dictionary = st["result"]
	scores = R.add_score(scores, res)
	var mw := R.match_winner(scores)
	if mw >= 0:
		games_played += 1
		if mw == 0:
			games_won += 1
	hands_played += 1
	if int(res.get("winner", -1)) == 0:
		hands_won += 1
		if res.get("kind", "") == "gin":
			gins += 1
	busy = false
	persist()
	render()
	sheets.show_hand_end.call_deferred()


# ── the computer ────────────────────────────────────────────────────────────
func _ai_turn() -> void:
	busy = true
	render()
	if instant or reduced_motion or not is_inside_tree():
		_ai_play()
	else:
		get_tree().create_timer(AI_DELAY).timeout.connect(_ai_play)


func _ai_play() -> void:
	if not is_inside_tree() or st["turn"] != 1 or st["phase"] != "draw":
		busy = false
		render()
		return
	var from := AI.draw_choice(st)
	var took: int = (st["discard"] as Array).back() if from == "discard" else -1
	st = R.draw(st, 1, from)
	var pick := AI.discard_choice(st)
	var card: int = pick["card"]
	var said := "Computer took the %s." % R.name_of(took) if took >= 0 else "Computer drew a card."
	if pick["knock"]:
		st = R.knock(st, 1, card)
		board.spawn[card] = opp_anchor
		_end_hand()
		return
	st = R.discard(st, 1, card)
	board.spawn[card] = opp_anchor
	note = said
	busy = false
	Feedback.play("place", self)
	if st["phase"] == "over":
		_end_hand()
		return
	persist()
	render()


# ── hint ────────────────────────────────────────────────────────────────────
func hint() -> void:
	if not my_turn():
		return
	sel = -1
	if st["phase"] == "draw":
		var h := AI.draw_hint(st, 0)
		hint_pile = h["from"]
		hint_card = -1
		why_text = h["why"]
	else:
		var h := AI.discard_hint(st, 0)
		hint_card = h["card"]
		hint_pile = ""
		why_text = h["why"]
	note = ""
	Feedback.play("tap", self)
	render()


func shown_deadwood() -> int:
	var hand: Array = st["hands"][0]
	if st["phase"] == "discard" and st["turn"] == 0:
		if sel >= 0:
			return R.deadwood_without(hand, sel)
		return int(R.best_discard(hand, st["taken"])["dw"])
	return R.deadwood(hand)


## Lowest deadwood left by the best discard when you may knock now, else -1.
func knock_ready() -> int:
	if not (my_turn() and st["phase"] == "discard"):
		return -1
	var dw := int(R.best_discard(st["hands"][0], st["taken"])["dw"])
	return dw if dw <= R.KNOCK_MAX else -1


# ── render ──────────────────────────────────────────────────────────────────
func result_line() -> String:
	var res: Dictionary = st["result"]
	var kind: String = res.get("kind", "")
	var winner: int = res.get("winner", -1)
	var pts: int = res.get("points", 0)
	match kind:
		"draw":
			return "Stock ran out. No score."
		"gin":
			return "Gin. You score %d." % pts if winner == 0 else "Computer went gin. It scores %d." % pts
		"knock":
			return "You knocked and score %d." % pts if winner == 0 else "Computer knocked. It scores %d." % pts
		"undercut":
			return "Undercut. You score %d." % pts if winner == 0 else "Undercut. Computer scores %d." % pts
	return "Hand over."


func status_text() -> String:
	if st["phase"] == "over":
		return result_line()
	if busy:
		return "Computer is thinking."
	if note != "":
		return note
	if coach_step < COACH.size():
		return COACH[coach_step]
	if hint_card >= 0:
		return "Try the lit card."
	if hint_pile != "":
		return "Try the lit pile."
	if st["phase"] == "discard":
		if sel >= 0 and R.can_knock(st, 0, sel):
			return "You can knock."
		if sel < 0 and knock_ready() == 0:
			return "You can go gin: pick a card."
		if sel < 0 and knock_ready() > 0:
			return "You can knock: pick a card."
		return "Choose a card to discard."
	return "Your turn: draw a card."


func render() -> void:
	if not is_inside_tree() or board == null or board.root == null or status == null or st.is_empty():
		return
	title_sub.text = "Hand %d · first to %d" % [hand_no, R.TARGET]
	status.text = status_text()
	undo_btn.disabled = not can_undo()
	hint_btn.disabled = not my_turn()
	var over: bool = st["phase"] == "over"
	var discarding: bool = my_turn() and st["phase"] == "discard"
	key_btn.visible = over or discarding
	key_btn.text = ("New game" if R.match_winner(scores) >= 0 else "Next hand") if over else "Discard"
	key_btn.accessibility_name = key_btn.text
	key_btn.disabled = discarding and sel < 0
	var can_k: bool = discarding and sel >= 0 and R.can_knock(st, 0, sel)
	knock_btn.visible = can_k
	if can_k:
		var gin: bool = R.deadwood_without(st["hands"][0], sel) == 0
		knock_btn.text = "Gin" if gin else "Knock"
		knock_btn.accessibility_name = "Gin, no deadwood" if gin else "Knock with %d deadwood" % R.deadwood_without(st["hands"][0], sel)
	board.place_all()


func face(c: int) -> CardFace:
	if faces.has(c):
		return faces[c]
	var f := CardFace.new()
	f.setup(R.RANKS[R.rank(c)], R.SUITS[R.suit(c)], look)
	f.pressed.connect(tap_card.bind(c))
	board.root.add_child(f)
	faces[c] = f
	return f


# ── QA hooks (tests, tools/qa_shot.gd, store capture) ───────────────────────
## A fresh deterministic hand, coach done, player to move.
func qa_reset(seed_no: int) -> void:
	instant = true
	scores = [0, 0]
	coach_step = COACH.size()
	start_hand(seed_no if seed_no % 2 == 1 else seed_no + 1)


## Plays n of your turns through the game's own methods (draw per hint, discard per hint).
func qa_play_moves(n: int) -> void:
	for _i in n:
		if not my_turn() or st["phase"] == "over":
			break
		var d := AI.draw_hint(st, 0)
		if d["from"] == "discard":
			tap_discard()
		else:
			tap_stock()
		var pick := AI.discard_hint(st, 0)
		tap_card(pick["card"])
		if R.can_knock(st, 0, pick["card"]) and (int(pick["dw"]) <= 4 or (st["stock"] as Array).size() < 16):
			knock()
			return
		_discard(pick["card"])


func _qa_hand(codes: String) -> Array:
	var out: Array = []
	for code in codes.split(" ", false):
		out.append(R.SUITS.find(code.right(1)) * 13 + R.RANKS.find(code.left(code.length() - 1)))
	return out


## A knock-ready table: you hold 11 cards, dropping the king leaves 6 deadwood.
func _qa_knock_table() -> void:
	var mine := _qa_hand("AH 2H 3H 5C 5D 5S 9S 10S JS 6D KC")
	var theirs := _qa_hand("4H 5H 8S 8D 8C QC KD 2D 3C 9D")
	var used := {}
	for c in mine + theirs:
		used[c] = true
	var rest: Array = []
	for c in 52:
		if not used.has(c):
			rest.append(c)
	var top: int = rest.pop_back()
	st = {"hands": [mine, theirs], "stock": rest, "discard": [top], "turn": 0, "phase": "discard",
		"taken": -1, "result": {}, "number": hand_no}
	undo_stack.clear()
	_clear_marks()


func qa_mode(mode: String) -> void:
	instant = true
	coach_step = COACH.size()
	match mode:
		"launch":
			start_hand(1)
		"mid", "help":
			qa_reset(7)
			qa_play_moves(3)
			if st["phase"] == "draw":
				tap_stock()
			hint()
			if mode == "help":
				sheets.open_help()
		"ready":
			qa_reset(3)
			_qa_knock_table()
			coach_step = COACH.size()
			sel = -1
			render()
		"knock":
			qa_reset(3)
			_qa_knock_table()
			sel = _qa_hand("KC")[0]
			render()
			knock()
		"gin":
			qa_reset(3)
			_qa_knock_table()
			st["hands"][0] = _qa_hand("AH 2H 3H 4H 5C 5D 5S 9S 10S JS KC")
			st["hands"][1] = _qa_hand("4D 5H 8S 8D 2C QC KD 2D 3C 9D")
			var used := {}
			for c in st["hands"][0] + st["hands"][1]:
				used[c] = true
			var rest: Array = []
			for c in 52:
				if not used.has(c):
					rest.append(c)
			st["discard"] = [rest.pop_back()]
			st["stock"] = rest
			sel = _qa_hand("KC")[0]
			knock()
		"menu":
			qa_reset(5)
			sheets.open_menu()
		"win":
			scores = [92, 60]
			qa_reset(3)
			scores = [92, 60]
			_qa_knock_table()
			sel = _qa_hand("KC")[0]
			knock()
	instant = DisplayServer.get_name() == "headless"
	render()
