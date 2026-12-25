extends Control
## Canasta Table: flow, state and persistence. Rules live in rules.gd, the computer and
## the hints in ai.gd, the table in board.gd, sheets in sheets.gd. Identity: evergreen
## felt, brass accent, ivory cards, oxblood card backs. See ../DESIGN.md.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Card = preload("res://scripts/canasta_card.gd")
const Board = preload("res://scripts/board.gd")
const Sheets = preload("res://scripts/sheets.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")

## Raise with every store release (1.0.0 was 1, 1.1.0 is 2, as the build number): the system
## review request is made at most once per release.
const RELEASE := 2
const REST_S := 2.5

const FELT := Color("#0F4630")
const FELT_DEEP := Color("#082A1C")
const SLOT := Color("#17583E")
const SLOT_EDGE := Color("#8FC7A8")
const ON_FELT := Color("#F3EBD3")
const CREAM := Color("#F8F1DE")
const INK := Color("#1B1A14")
const BRASS := Color("#CFA24A")
const BRASS_EDGE := Color("#7A5A12")
const PALE := Color("#CFE3D4")
const CARD_RED := Color("#B3261E")
const CARD_BLUE := Color("#1F5AA6")
const CARD_GREEN := Color("#2E6B3A")
const CARD_BACK := Color("#6B1D2A")

const SAVE := "user://canasta_v1.json"
const COACH := [
	"Draw a card: tap the stock.",
	"Tap a card to lift it.",
	"Three of a rank? Lift them, tap Meld.",
]
const AI_DELAY := 0.8

var hand_no := 1
var scores: Array = [0, 0]
var st: Dictionary = {}
var sel: Array = []
var hint_cards: Array = []
var hint_pile := ""
var hint_rank := -1
var why_text := ""
var note := ""
var coach_step := 0
var undo_stack: Array = []
var busy := false
var reduced_motion := false
var four_colour := false
var one_hand := false
var mode := R.CLASSIC  # "classic" or "foot" (Hand and Foot)
var round_no := 1  # Hand and Foot: 1 to 4
var parked: Dictionary = {}  # the other mode's unfinished game, so switching loses nothing
var instant := false
var games_played := 0
var games_won := 0
var stats: Dictionary = {"hands": 0, "canastas": 0, "best_hand": 0}  # the table ledger, saved on this device only
var ledger_done := false  # this hand is already in the ledger (not saved)
var opp_anchor := Vector2.ZERO
var pending: Variant = null
var review := ReviewBridge.new()
var foot_next := false  # your last discard picked up your foot: say so on your next turn (not saved)
var ai_changed: Array = []  # ranks of computer groups it laid or grew on its last turn (not saved)
var ai_threw := -1  # the card the computer discarded on its last turn (not saved)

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
var mode_btn: Button
var meld_btn: Button
var key_btn: Button


func _ready() -> void:
	motion.owner = self
	instant = DisplayServer.get_name() == "headless"
	_fonts()
	_load()
	review.load_state()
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
	_resume()


func _resume() -> void:
	if st["phase"] == "over":
		sheets.show_hand_end.call_deferred()
	elif st["turn"] == 1:
		_ai_turn()


func _fonts() -> void:
	f_title = Look.font("res://fonts/SourceSerif4-Variable.ttf", 700)
	f_num = Look.font("res://fonts/SourceSerif4-Variable.ttf", 700, {}, {"lnum": 1, "tnum": 1})
	f_ui = Look.font("res://fonts/AtkinsonHyperlegible-Regular.ttf", 400)
	f_ui_bold = Look.font("res://fonts/AtkinsonHyperlegible-Bold.ttf", 700)
	look = {
		"paper": CREAM, "ink": INK, "red": CARD_RED, "blue": CARD_BLUE, "green": CARD_GREEN,
		"back": CARD_BACK, "back_ink": Color("#E5C98A"), "edge": Color(0, 0, 0, 0.3), "select": BRASS,
		"gold_edge": BRASS_EDGE, "font": f_num, "radius": 7, "four_color": four_colour,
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
		scores = [_int_or(sc[0], -99999, 999999, 0), _int_or(sc[1], -99999, 999999, 0)]
	var c: Variant = s.get("coach", 0 if s.is_empty() else COACH.size())
	coach_step = clampi(int(c), 0, COACH.size()) if _is_num(c) else COACH.size()
	reduced_motion = s.get("reduced_motion", false) == true
	four_colour = s.get("four_colour", false) == true
	one_hand = s.get("one_hand", false) == true
	look["four_color"] = four_colour
	games_played = _int_or(s.get("games_played"), 0, 1000000, 0)
	games_won = _int_or(s.get("games_won"), 0, games_played, 0)
	stats = _load_stats(s.get("stats"))
	mode = R.FOOT if s.get("mode") is String and s["mode"] == R.FOOT else R.CLASSIC
	round_no = _int_or(s.get("round"), 1, R.ROUNDS, 1)
	parked = s["parked"] if s.get("parked") is Dictionary else {}
	pending = s.get("game")


## Old saves have no "stats" key; anything malformed reads as zero. Floats are clamped
## before the int cast so a huge or negative number never wraps.
func _load_stats(v: Variant) -> Dictionary:
	var out := {"hands": 0, "canastas": 0, "best_hand": 0}
	if not (v is Dictionary):
		return out
	for k in out:
		var x: Variant = v.get(k)
		out[k] = int(clampf(float(x), 0.0, 9999999.0)) if _is_num(x) else 0
	return out


func snapshot() -> Dictionary:
	return {"state": st, "undo": undo_stack}


func _restore(g: Dictionary) -> bool:
	if not R.valid(g.get("state")) or str(g["state"].get("mode", R.CLASSIC)) != mode:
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
	if st["phase"] == "play" and undo_stack.is_empty() and int(st["laid"]) > 0 and not R.opening_ok(st):
		return false  # a half-opened turn with no undo left could never be finished
	_clear_marks()
	_clear_ai_marks()
	note = ""
	why_text = ""
	ledger_done = st["phase"] == "over"  # a saved finished hand was tallied before it was saved
	return true


func persist() -> void:
	save_data({"hand_no": hand_no, "scores": scores, "coach": coach_step, "reduced_motion": reduced_motion,
		"four_colour": four_colour, "one_hand": one_hand, "games_played": games_played, "games_won": games_won,
		"stats": stats, "mode": mode, "round": round_no, "parked": parked, "game": snapshot()})


# ── Classic Canasta and Hand and Foot ───────────────────────────────────────
## Switches the game played. The game being left is kept and comes back when you return.
func set_mode(m: String) -> void:
	if m == mode or not m in [R.CLASSIC, R.FOOT]:
		return
	sheets.close_sheets()
	parked[mode] = {"hand_no": hand_no, "scores": scores, "round": round_no, "game": snapshot().duplicate(true)}
	mode = m
	busy = false
	foot_next = false
	var slot: Variant = parked.get(m)
	parked.erase(m)
	if slot is Dictionary:
		hand_no = _int_or(slot.get("hand_no"), 1, 999999, 1)
		round_no = _int_or(slot.get("round"), 1, R.ROUNDS, 1)
		var sc: Variant = slot.get("scores")
		scores = [_int_or(sc[0], -99999, 999999, 0), _int_or(sc[1], -99999, 999999, 0)] if sc is Array and sc.size() == 2 else [0, 0]
		if slot.get("game") is Dictionary and _restore(slot["game"]):
			persist()
			render()
			_resume()
			return
	scores = [0, 0]
	round_no = 1
	start_hand(1)


## Nothing has happened yet in this game, so the other game is offered beside Hint.
func untouched() -> bool:
	return my_turn() and st["phase"] == "draw" and undo_stack.is_empty() and scores == [0, 0] and round_no == 1 \
		and (st["melds"][0] as Array).is_empty() and (st["melds"][1] as Array).is_empty() and (st["discard"] as Array).size() <= 2 \
		and (st["hands"][0] as Array).size() == (R.FOOT_HAND if mode == R.FOOT else R.HAND)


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
	if f == null or f.get_length() > 600000:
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
	Look.texture_layer(self, Look.grain(FELT_DEEP, 0.12, 128, 17))
	scroll = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	margin = MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 10)
	scroll.add_child(margin)
	page = VBoxContainer.new()
	page.add_theme_constant_override("separation", 6)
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
	var title := Look.label(titles, "Canasta Table", f_title, 24, ON_FELT, HORIZONTAL_ALIGNMENT_LEFT, true)
	title.accessibility_name = "Canasta Table"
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
	status.custom_minimum_size.y = 28
	status.accessibility_name = "Status"
	var actions := HFlowContainer.new()
	actions.add_theme_constant_override("h_separation", 8)
	actions.add_theme_constant_override("v_separation", 6)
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
	mode_btn = _ghost("Hand and Foot", "Play Hand and Foot", 140)
	mode_btn.pressed.connect(func() -> void:
		motion.press(mode_btn)
		set_mode(R.CLASSIC if mode == R.FOOT else R.FOOT))
	actions.add_child(mode_btn)
	meld_btn = _key_button("Meld", "Meld the lifted cards", 84)
	meld_btn.pressed.connect(func() -> void:
		motion.press(meld_btn)
		meld())
	actions.add_child(meld_btn)
	key_btn = _key_button("Discard", "Discard", 100)
	key_btn.pressed.connect(func() -> void:
		motion.press(key_btn)
		_on_key())
	actions.add_child(key_btn)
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
	sel = []
	hint_cards = []
	hint_pile = ""
	hint_rank = -1


## The computer's "what it did" marks last until you draw, so they are cleared by the draw
## and by a new hand, a restore or a computer turn, never by your melds or discards.
func _clear_ai_marks() -> void:
	ai_changed = []
	ai_threw = -1


# ── flow ────────────────────────────────────────────────────────────────────
func start_hand(n: int) -> void:
	sheets.close_sheets()
	hand_no = clampi(n, 1, 999999)
	st = R.deal(hand_no, scores, mode, round_no)
	undo_stack.clear()
	_clear_marks()
	_clear_ai_marks()
	why_text = ""
	note = ""
	busy = false
	foot_next = false
	ledger_done = false
	persist()
	render()
	if st["turn"] == 1 and is_inside_tree():
		_ai_turn()


func new_game() -> void:
	sheets.close_sheets()
	scores = [0, 0]
	round_no = 1
	start_hand(hand_no + 1)


## -1 while the game goes on, else 0 you, 1 computer, 2 tie.
func game_result() -> int:
	if st.is_empty() or st["phase"] != "over":
		return -1
	if one_hand:
		var p: Array = st["result"]["points"]
		return 0 if p[0] > p[1] else (1 if p[1] > p[0] else 2)
	if mode == R.FOOT:
		return R.rounds_winner(scores, round_no)
	return R.match_winner(scores)


func next_hand() -> void:
	if game_result() >= 0:
		new_game()
	else:
		round_no = mini(round_no + 1, R.ROUNDS) if mode == R.FOOT else 1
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
	if card >= 0 and faces.has(card):
		motion.shake(face(card))
	render()


func tap_stock() -> void:
	if busy or st["phase"] == "over":
		return
	if st["turn"] != 0:
		_refuse("Wait for your turn.")
		return
	if st["phase"] != "draw":
		_refuse("You drew already. Meld or discard.")
		return
	if (st["stock"] as Array).is_empty():
		_refuse("The stock is empty. Take the pile.")
		return
	_push_undo()
	var before: Array = (st["hands"][0] as Array).duplicate()
	var reds_before: int = (st["reds"][0] as Array).size()
	st = R.draw_stock(st, 0)
	for c in st["hands"][0]:
		if not c in before:
			board.spawn[c] = board.stock_card.position
	var red_note := " Red 3 set aside." if (st["reds"][0] as Array).size() > reds_before else ""
	_clear_marks()
	_clear_ai_marks()
	note = red_note.strip_edges()
	coach_step = maxi(coach_step, 1)
	Feedback.play("place", self)
	if st["phase"] == "over":
		undo_stack.clear()
		_end_hand()
		return
	persist()
	render()


## The pile slot: take the pile in the draw phase (with the lifted cards as partners, or
## the best ones), discard the lifted card in the play phase.
func tap_discard() -> void:
	if busy or st["phase"] == "over":
		return
	if st["turn"] != 0:
		_refuse("Wait for your turn.")
		return
	if st["phase"] == "draw":
		var res := R.take_pile(st, 0, sel)
		if not res["ok"]:
			_refuse(res["why"])
			return
		_push_undo()
		var had_foot := R.foot_waiting(st, 0)
		st = res["state"]
		_clear_marks()
		_clear_ai_marks()
		note = "You took %d cards." % int(st["taken"]) if mode == R.FOOT else "You took the pile."
		if had_foot and not R.foot_waiting(st, 0):
			note = "You picked up your foot."
		coach_step = maxi(coach_step, 1)
		Feedback.play("place", self)
		if st["phase"] == "over":
			undo_stack.clear()
			_end_hand()
			return
		persist()
		render()
		return
	if sel.size() != 1:
		_refuse("Lift one card to discard.")
		return
	_discard(sel[0])


func tap_card(c: int) -> void:
	if busy or st["phase"] == "over":
		return
	var pile: Array = st["discard"]
	if not pile.is_empty() and pile.back() == c and not c in st["hands"][0]:
		tap_discard()
		return
	if not c in st["hands"][0] or st["turn"] != 0:
		return
	hint_cards = []
	hint_pile = ""
	hint_rank = -1
	note = ""
	var next_sel: Array = sel.duplicate()
	if c in next_sel:
		next_sel.erase(c)
	else:
		next_sel.append(c)
	sel = next_sel
	if not sel.is_empty():
		coach_step = maxi(coach_step, 2)
	Feedback.play("tap", self)
	render()
	if c in sel:
		motion.pop(face(c), 0.6)


## Tap one of your groups: the lifted cards join it (wild cards need this).
func tap_meld(r: int) -> void:
	if not my_turn():
		return
	if st["phase"] != "play":
		_refuse("Draw a card first.")
		return
	if sel.is_empty():
		_refuse("Lift cards first, then tap a group.")
		return
	meld(r)


func meld(rank_hint: int = -1) -> void:
	if not my_turn():
		return
	if st["phase"] != "play":
		_refuse("Draw a card first.")
		return
	if sel.is_empty():
		_refuse("Lift the cards to meld first.")
		return
	var res := R.try_meld(st, 0, sel, rank_hint if rank_hint >= 0 else hint_rank)
	if not res["ok"]:
		_refuse(res["why"], sel[0])
		return
	var canastas_before := R.canasta_count(st, 0)
	var foot_before := R.foot_waiting(st, 0)
	_push_undo()
	st = res["state"]
	_clear_marks()
	note = ""
	if foot_before and not R.foot_waiting(st, 0):
		note = "You picked up your foot."
	coach_step = COACH.size() if coach_step >= 2 else coach_step
	persist()
	if st["phase"] == "over":
		Feedback.play("place", self)
		_end_hand()
		return
	var made: bool = R.canasta_count(st, 0) > canastas_before
	Feedback.play("chime" if made else "place", self)
	render()
	if made:
		note = "Canasta, and you picked up your foot." if note != "" else "Canasta."
		render()
		if not reduced_motion:
			motion.celebrate(fx_layer, board.root.get_global_rect().get_center(), [BRASS, ON_FELT, SLOT_EDGE])


func _on_key() -> void:
	if st["phase"] == "over":
		next_hand()
	elif sel.size() == 1:
		_discard(sel[0])
	elif my_turn():
		_refuse("Lift one card to discard.")


func _discard(c: int) -> void:
	if not my_turn():
		return
	var why := R.discard_refusal(st, 0, c)
	if why != "":
		_refuse(why, c)
		return
	foot_next = R.foot_waiting(st, 0) and (st["hands"][0] as Array).size() == 1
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


func _end_hand() -> void:
	scores = R.add_score(scores, st["result"])
	var gr := game_result()
	if gr >= 0:
		games_played += 1
		if gr == 0:
			games_won += 1
	_tally_hand()
	busy = false
	persist()
	review.record_completion(maxi(int(stats["hands"]), review.completions() + 1))
	render()
	sheets.show_hand_end.call_deferred()
	if not instant and is_inside_tree():
		get_tree().create_timer(REST_S).timeout.connect(at_rest)


## A finished hand is saved and its result is on screen: the one pause where the system review
## request may appear. The bridge decides; without the native plugin it does nothing.
func at_rest() -> void:
	review.maybe_request_review(RELEASE, not busy and not st.is_empty() and st["phase"] == "over")


## Adds this finished hand to the ledger once. Runs before persist() so the save carries it.
func _tally_hand() -> void:
	if ledger_done or st.is_empty() or st["phase"] != "over":
		return
	ledger_done = true
	var pts: Array = st["result"].get("points", [0, 0])
	var mine := int(clampf(float(pts[0]) if pts.size() > 0 and _is_num(pts[0]) else 0.0, 0.0, 9999999.0))
	stats = {
		"hands": mini(int(stats["hands"]) + 1, 9999999),
		"canastas": mini(int(stats["canastas"]) + R.canasta_count(st, 0), 9999999),
		"best_hand": maxi(int(stats["best_hand"]), mine),
	}


# ── the computer ────────────────────────────────────────────────────────────
func _ai_turn() -> void:
	busy = true
	render()
	if instant or reduced_motion or not is_inside_tree():
		_ai_play()
	else:
		get_tree().create_timer(AI_DELAY).timeout.connect(_ai_play)


func _ai_play() -> void:
	_clear_ai_marks()
	if not is_inside_tree() or st["turn"] != 1 or st["phase"] != "draw":
		busy = false
		render()
		return
	var took_pile := false
	if AI.choose_draw(st, 1)["from"] == "pile":
		var t := R.take_pile(st, 1)
		if t["ok"]:
			st = t["state"]
			took_pile = true
	if not took_pile:
		st = R.draw_stock(st, 1)
	var counts_before := _rank_counts(st["melds"][1])
	var lay := AI.lay_all(st, 1)
	st = lay["state"]
	var laid: bool = lay["laid"]
	ai_changed = _grown_ranks(counts_before, st["melds"][1])
	if st["phase"] == "over":
		note = ""
		_end_hand()
		return
	var said := "Computer took the pile" if took_pile else "Computer drew"
	said += " and melded." if laid else "."
	var card := AI.choose_discard(st, 1)
	if card < 0:
		busy = false
		note = said
		render()
		return
	st = R.discard(st, 1, card)
	ai_threw = card
	board.spawn[card] = opp_anchor
	note = "You picked up your foot. Your turn." if foot_next else said
	foot_next = false
	busy = false
	Feedback.play("place", self)
	if st["phase"] == "over":
		_end_hand()
		return
	persist()
	render()


func _rank_counts(side: Array) -> Dictionary:
	var out := {}
	for m in side:
		out[int(m["rank"])] = (m["cards"] as Array).size()
	return out


## Ranks whose group is new or now holds more cards than before.
func _grown_ranks(before: Dictionary, side: Array) -> Array:
	var out: Array = []
	for m in side:
		var r := int(m["rank"])
		if (m["cards"] as Array).size() > int(before.get(r, 0)):
			out.append(r)
	return out


# ── hint ────────────────────────────────────────────────────────────────────
func hint() -> void:
	if not my_turn():
		return
	sel = []
	hint_cards = []
	hint_pile = ""
	hint_rank = -1
	if st["phase"] == "draw":
		var h := AI.hint_draw(st, 0)
		hint_pile = h["from"]
		hint_cards = h["cards"]
		why_text = h["why"]
	else:
		var h := AI.hint_play(st, 0)
		why_text = h["why"]
		if h["kind"] == "meld":
			sel = (h["cards"] as Array).duplicate()
			if R.find_meld(st, 0, int(h["rank"])) >= 0:
				hint_rank = int(h["rank"])
		else:
			hint_cards = h["cards"]
		if h["kind"] == "undo":
			note = "Undo: this turn cannot be finished."
			Feedback.play("tap", self)
			render()
			return
	note = ""
	Feedback.play("tap", self)
	render()


# ── render ──────────────────────────────────────────────────────────────────
func result_line() -> String:
	var res: Dictionary = st["result"]
	var p: Array = res.get("points", [0, 0])
	if res.get("kind") == "stock":
		return "Stock ran out. You scored %d." % p[0]
	if res.get("out", -1) == 0:
		return "You went out and scored %d." % p[0]
	return "Computer went out. You scored %d." % p[0]


func status_text() -> String:
	if st["phase"] == "over":
		return result_line()
	if busy:
		return "Computer is thinking."
	if note != "":
		return note
	if coach_step < COACH.size():
		return COACH[coach_step]
	if hint_pile == "stock":
		return "Try the stock."
	if hint_pile == "pile":
		return "Try the pile."
	if not hint_cards.is_empty():
		return "Try the lit card."
	if st["phase"] == "draw":
		return "Your turn: draw two or take the pile." if mode == R.FOOT else "Your turn: draw or take the pile."
	if not sel.is_empty() and hint_rank >= 0:
		return "Tap Meld to add the lifted cards."
	if int(st["open_need"]) > 0 and int(st["laid"]) > 0 and not R.opening_ok(st):
		return "Open with %d points: you have %d." % [st["open_need"], st["laid"]]
	if sel.size() == 1:
		return "Tap Discard, or tap a group."
	if sel.size() > 1:
		return "Tap Meld to lay them down."
	return "Meld if you can, then discard."


func next_label() -> String:
	return "Next round" if mode == R.FOOT else "Next hand"


func render() -> void:
	if not is_inside_tree() or board == null or board.root == null or status == null or st.is_empty():
		return
	if mode == R.FOOT:
		title_sub.text = "Hand and Foot" if one_hand else "Hand and Foot · round %d of %d" % [round_no, R.ROUNDS]
	else:
		title_sub.text = "One hand" if one_hand else "Hand %d · first to %d" % [hand_no, R.TARGET]
	mode_btn.visible = untouched()
	mode_btn.text = "Classic Canasta" if mode == R.FOOT else "Hand and Foot"
	mode_btn.accessibility_name = "Play " + mode_btn.text
	status.text = status_text()
	undo_btn.disabled = not can_undo()
	hint_btn.disabled = not my_turn()
	var over: bool = st["phase"] == "over"
	var playing: bool = my_turn() and st["phase"] == "play"
	meld_btn.visible = playing and not sel.is_empty()
	key_btn.visible = over or playing
	key_btn.text = ("New game" if game_result() >= 0 else next_label()) if over else "Discard"
	key_btn.accessibility_name = key_btn.text
	key_btn.disabled = playing and sel.size() != 1
	board.place_all()


func face(c: int) -> Card:
	if faces.has(c):
		return faces[c]
	var f := Card.new()
	if R.is_joker(c):
		f.setup("JK", "J", look)
	else:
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
	mode = R.CLASSIC
	round_no = 1
	start_hand(seed_no if seed_no % 2 == 1 else seed_no + 1)


## Plays one of your turns through the game's own methods (hint-style play).
func qa_play_turn() -> void:
	if not my_turn() or st["phase"] != "draw":
		return
	var h := AI.hint_draw(st, 0)
	if h["from"] == "pile":
		sel = (h["cards"] as Array).duplicate()
		tap_discard()
	else:
		tap_stock()
	if not my_turn() or st["phase"] != "play":
		return
	for a in AI.plan_melds(st, 0):
		sel = (a["cards"] as Array).duplicate()
		meld()
		if st["phase"] == "over" or not my_turn():
			return
	var card := AI.choose_discard(st, 0)
	if card >= 0:
		sel = [card]
		_discard(card)


func qa_play_moves(n: int) -> void:
	for _i in n:
		if not my_turn() or st["phase"] == "over":
			break
		qa_play_turn()


## Picks unused card ids for codes like "9H", "KS", "2C", "JK" (joker).
func _qa_pick(codes: String, used: Dictionary) -> Array:
	var out: Array = []
	for code in codes.split(" ", false):
		var found := -1
		for deck in 3:
			var c: int
			if code == "JK":
				c = (R.JOKER0 if deck < 2 else R.JOKER_EXTRA) + (deck % 2) * 2
				if used.has(c):
					c += 1
			else:
				c = (deck * 52 if deck < 2 else R.DECK3) + R.SUITS.find(code.right(1)) * 13 + R.RANKS.find(code.left(code.length() - 1))
			if not used.has(c):
				found = c
				break
		if found >= 0:
			used[found] = true
			out.append(found)
	return out


## A table built by hand: both sides hold groups (one natural canasta), a short pile on
## top of a black 3, the player to play with a drawn card.
func _qa_table(phase: String = "play") -> void:
	var used := {}
	var mine := _qa_pick("KS KH KD KC KS KH KD", used)
	var nines := _qa_pick("9C 9D 9H 2D", used)
	var fives := _qa_pick("5S 5H 5C", used)
	var theirs_q := _qa_pick("QC QD QH QS 2S", used)
	var theirs_7 := _qa_pick("7S 7H 7C", used)
	var theirs_a := _qa_pick("AS AH AD JK", used)
	var hand := _qa_pick("JC JD 10S 10H 8C 8D 8S 6D 6H 4S 3S 2C", used)
	var opp_hand := _qa_pick("4C 4D 5D 9S 9C QD JH 10C 8H 6C 6S", used)
	var reds := _qa_pick("3H", used)
	var reds2 := _qa_pick("3D", used)
	var pile := _qa_pick("10D 7D 4H 3C", used)
	var rest: Array = []
	for c in R.CARDS:
		if not used.has(c):
			rest.append(c)
	st = {"hands": [hand, opp_hand], "reds": [reds, reds2],
		"melds": [[{"rank": 12, "cards": mine}, {"rank": 8, "cards": nines}, {"rank": 4, "cards": fives}],
			[{"rank": 11, "cards": theirs_q}, {"rank": 6, "cards": theirs_7}, {"rank": 0, "cards": theirs_a}]],
		"stock": rest, "discard": pile, "turn": 0, "phase": phase, "taken": 0, "laid": 0, "open_need": 0,
		"mins": [50, 50], "result": {}, "number": hand_no, "mode": R.CLASSIC, "feet": [[], []]}
	mode = R.CLASSIC
	round_no = 1
	undo_stack.clear()
	_clear_marks()
	ledger_done = false
	scores = [1240, 980]


## A Hand and Foot round built by hand. `stage` 0: the foot still face down, one group from
## picking it up. 1: playing from the foot with both canastas made.
func _qa_foot_table(stage: int = 0) -> void:
	var used := {}
	var kings := _qa_pick("KS KH KD KC KS KH KD", used)
	var nines := _qa_pick("9C 9D 9H 9S 9C 2D JK" if stage == 1 else "9C 9D 9H 2D", used)
	var fives := _qa_pick("5S 5H 5C", used)
	var theirs_q := _qa_pick("QC QD QH QS 2S", used)
	var theirs_7 := _qa_pick("7S 7H 7C", used)
	var hand := _qa_pick("JC JD JH 8C 8S 4S" if stage == 0 else "10S 10H JC JD 6S", used)
	var opp_hand := _qa_pick("4C 4D 5D 9S QD JH 10C 8H", used)
	var pile := _qa_pick("6C 10D 7D 4H 8D 10C 6H 8H", used)
	var reds := _qa_pick("3H", used)
	var spare: Array = []
	for c in R.FOOT_CARDS:
		if not used.has(c) and not R.is_red3(c):
			spare.append(c)
	var feet: Array = [spare.slice(0, 11) if stage == 0 else [], spare.slice(11, 22)]
	var rest: Array = []
	for c in R.FOOT_CARDS:
		if not used.has(c) and not c in feet[0] and not c in feet[1]:
			rest.append(c)
	mode = R.FOOT
	round_no = 2
	st = {"hands": [hand, opp_hand], "reds": [reds, []],
		"melds": [[{"rank": 12, "cards": kings}, {"rank": 8, "cards": nines}, {"rank": 4, "cards": fives}],
			[{"rank": 11, "cards": theirs_q}, {"rank": 6, "cards": theirs_7}]],
		"stock": rest, "discard": pile, "turn": 0, "phase": "play", "taken": 0, "laid": 0, "open_need": 0,
		"mins": [90, 90], "result": {}, "number": hand_no, "mode": R.FOOT, "feet": feet}
	undo_stack.clear()
	_clear_marks()
	ledger_done = false
	scores = [1240, 980]


## Leaves one card in hand (the rest return to the stock) and discards it: you go out.
func _qa_one_card() -> void:
	var hand: Array = st["hands"][0]
	var keep: int = hand[0]
	(st["stock"] as Array).append_array(hand.slice(1))
	st["hands"][0] = [keep]
	sel = [keep]
	_discard(keep)


func qa_mode(mode: String) -> void:
	instant = true
	coach_step = COACH.size()
	match mode:
		"launch":
			start_hand(1)
		"mid":
			qa_reset(7)
			qa_play_moves(4)
			if st["phase"] == "draw":
				hint()
			render()
		"table":
			_qa_table()
			hint()
		"help":
			_qa_table()
			hint()
			sheets.open_help()
		"menu":
			qa_reset(5)
			sheets.open_menu()
		"out":
			_qa_table()
			_qa_one_card()
		"foot":
			_qa_foot_table(0)
			hint()
		"foot_ready":
			_qa_foot_table(1)
		"foot_launch":
			qa_reset(1)
			set_mode(R.FOOT)
		"foot_mid":
			qa_reset(1)
			set_mode(R.FOOT)
			qa_play_moves(7)
			render()
		"foot_help":
			_qa_foot_table(0)
			hint()
			sheets.open_help()
		"foot_menu":
			_qa_foot_table(0)
			sheets.open_menu()
		"foot_out":
			_qa_foot_table(1)
			_qa_one_card()
		"win":
			_qa_table()
			scores = [4800, 3900]
			_qa_one_card()
	instant = DisplayServer.get_name() == "headless"
	render()
