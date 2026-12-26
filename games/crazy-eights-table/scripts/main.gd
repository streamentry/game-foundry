extends Control
## Crazy Eights Table: flow, state and persistence. Rules live in rules.gd, the computer
## in ai.gd, the cards in board.gd, sheets in sheets.gd. Identity: plum-violet table,
## amber accent, ivory cards. See ../DESIGN.md.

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
const Qa = preload("res://scripts/qa.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")

## Raise with every store release (the build number): the system review request is made at
## most once per release.
const RELEASE := 4
const REST_S := 2.5

const FELT := Color("#3A2A5C")
const FELT_DEEP := Color("#231838")
const SLOT := Color("#4B3A72")
const SLOT_EDGE := Color("#B7A6DD")
const ON_FELT := Color("#F5EEFB")
const CREAM := Color("#FBF6E9")
const INK := Color("#1F1630")
const AMBER := Color("#F2B24A")
const AMBER_EDGE := Color("#8A5A0B")
const CARD_RED := Color("#B3261E")
const CARD_BLUE := Color("#1F5AA6")
const CARD_GREEN := Color("#2E6B3A")
const CARD_BACK := Color("#7A2E5A")

const SAVE := "user://crazy_eights_v1.json"
const NAMES := ["Ada", "Ben", "Eli"]
const COACH := [
	"Tap a raised card to play it.",
	"An 8 is wild: play it, name a suit.",
	"Be first to empty your hand.",
]
const AI_DELAY := 0.8

var hand_no := 1
var opponents := 1
var draw_one := false
var actions := false  # house rule: 2 draws two, queen skips, ace reverses
var draw_any := true  # you may draw although a card fits (to keep an 8, say)
var single := false
var scores: Array = [0, 0]
var st: Dictionary = {}
var hint_card := -1
var hint_kind := ""
var why_text := ""
var note := ""
var coach_step := 0
var coach_plays := 0
var undo_stack: Array = []
var busy := false
var reduced_motion := false
var four_colour := false
var instant := false
var games_played := 0
var games_won := 0
var hands_played := 0
var hands_won := 0
var opp_anchors: Array = []
var pending: Variant = null

var f_title: Font
var f_num: Font
var f_ui: Font
var f_ui_bold: Font
var look: Dictionary = {}
var motion := Motion.new()
var board: Board
var sheets: Sheets
var review := ReviewBridge.new()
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
	if st["phase"] == "over":
		sheets.show_hand_end.call_deferred()
	elif st["phase"] == "play" and int(st["turn"]) != 0:
		_ai_turn()


func _fonts() -> void:
	f_title = Look.font("res://fonts/Alegreya-Variable.ttf", 700, {}, {"lnum": 1, "tnum": 1})
	f_num = Look.font("res://fonts/Alegreya-Variable.ttf", 700, {}, {"lnum": 1, "tnum": 1})
	f_ui = Look.font("res://fonts/Lato-Regular.ttf", 400)
	f_ui_bold = Look.font("res://fonts/Lato-Bold.ttf", 700)
	look = {
		"paper": CREAM, "ink": INK, "red": CARD_RED, "blue": CARD_BLUE, "green": CARD_GREEN,
		"back": CARD_BACK, "back_ink": Color("#F2D9A0"), "edge": Color(0, 0, 0, 0.3), "select": AMBER,
		"font": f_num, "radius": 7, "four_color": four_colour,
	}


func pname(who: int) -> String:
	if who == 0:
		return "You"
	return "Computer" if opponents == 1 else NAMES[clampi(who - 1, 0, NAMES.size() - 1)]


## The colour a suit is drawn in (red for hearts and diamonds, ink for the rest;
## blue and green replace diamonds and clubs with four-colour suits).
func suit_ink(s: int) -> Color:
	if four_colour:
		if s == 1:
			return CARD_BLUE
		if s == 0:
			return CARD_GREEN
	return CARD_RED if s in [1, 2] else INK


# ── persistence ─────────────────────────────────────────────────────────────
func _is_num(v: Variant) -> bool:
	return (v is int or v is float) and not is_nan(float(v)) and not is_inf(float(v))


func _int_or(v: Variant, lo: int, hi: int, fallback: int) -> int:
	return clampi(int(v), lo, hi) if _is_num(v) else fallback


func _zero_scores() -> Array:
	var out: Array = []
	for i in opponents + 1:
		out.append(0)
	return out


func _load() -> void:
	var s := read_data()
	hand_no = _int_or(s.get("hand_no"), 1, 999999, 1)
	opponents = _int_or(s.get("opponents"), 1, 3, 1)
	draw_one = s.get("draw_one", false) == true
	actions = s.get("actions", false) == true
	draw_any = s.get("draw_any", true) != false
	single = s.get("single", false) == true
	var sc: Variant = s.get("scores")
	scores = _zero_scores()
	if sc is Array and sc.size() == opponents + 1:
		for i in sc.size():
			scores[i] = _int_or(sc[i], 0, 9999, 0)
	var c: Variant = s.get("coach", 0 if s.is_empty() else COACH.size())
	coach_step = clampi(int(c), 0, COACH.size()) if _is_num(c) else COACH.size()
	reduced_motion = s.get("reduced_motion", false) == true
	four_colour = s.get("four_colour", false) == true
	look["four_color"] = four_colour
	games_played = _int_or(s.get("games_played"), 0, 1000000, 0)
	games_won = _int_or(s.get("games_won"), 0, games_played, 0)
	hands_played = _int_or(s.get("hands_played"), 0, 1000000, 0)
	hands_won = _int_or(s.get("hands_won"), 0, hands_played, 0)
	pending = s.get("game")


func snapshot() -> Dictionary:
	return {"state": st, "undo": undo_stack}


func _restore(g: Dictionary) -> bool:
	if not R.valid(g.get("state")):
		return false
	var restored: Dictionary = R.normalised(g["state"])
	if int(restored["players"]) != opponents + 1:
		return false
	st = restored
	st["draw_one"] = draw_one
	st["actions"] = actions
	st["draw_any"] = draw_any
	hand_no = int(st["number"]) if int(st["number"]) >= 1 else hand_no
	undo_stack.clear()
	var hist: Variant = g.get("undo", [])
	if hist is Array:
		for h in hist:
			if R.valid(h) and int(h["players"]) == opponents + 1:
				undo_stack.append(R.normalised(h))
	if int(st["turn"]) != 0 or st["phase"] == "over":
		undo_stack.clear()
	_clear_marks()
	note = ""
	why_text = ""
	return true


func persist() -> void:
	save_data({"hand_no": hand_no, "opponents": opponents, "draw_one": draw_one, "actions": actions, "draw_any": draw_any, "single": single, "scores": scores,
		"coach": coach_step, "reduced_motion": reduced_motion, "four_colour": four_colour,
		"games_played": games_played, "games_won": games_won,
		"hands_played": hands_played, "hands_won": hands_won, "game": snapshot()})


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
		"pressed": Look.box(AMBER, 24, AMBER_EDGE, 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad),
		"disabled": Look.box(Color(0, 0, 0, 0), 24, ON_FELT.darkened(0.6), 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad),
		"focus": Look.focus_ring(AMBER, 24), "ink": ON_FELT, "ink_disabled": ON_FELT.darkened(0.45)}, f_ui_bold, 18)
	return b


func _key_button(text: String, a11y: String, w: float) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = a11y
	b.custom_minimum_size = Vector2(w, 52)
	var pad := Vector4(8, 6, 8, 6)
	var normal := Look.key(AMBER, 14, AMBER_EDGE, 4)
	var hover := Look.key(AMBER.lightened(0.08), 14, AMBER_EDGE, 4)
	for sb in [normal, hover]:
		(sb as StyleBoxFlat).content_margin_left = pad.x
		(sb as StyleBoxFlat).content_margin_right = pad.z
	Look.dress(b, {"normal": normal, "hover": hover, "pressed": Look.box(AMBER_EDGE, 14, AMBER_EDGE, 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad),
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
	var title := Look.label(titles, "Crazy Eights Table", f_title, 26, ON_FELT, HORIZONTAL_ALIGNMENT_LEFT, true)
	title.accessibility_name = "Crazy Eights Table"
	title_sub = Look.label(titles, "", f_ui, 16, ON_FELT.darkened(0.08), HORIZONTAL_ALIGNMENT_LEFT, true)
	help_btn = _ghost("?", "Help", 48)
	help_btn.add_theme_font_override("font", f_title)
	help_btn.add_theme_font_size_override("font_size", 26)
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
	key_btn = _key_button("Pass", "Pass", 110)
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
	hint_card = -1
	hint_kind = ""


# ── flow ────────────────────────────────────────────────────────────────────
func players() -> int:
	return opponents + 1


func start_hand(n: int) -> void:
	sheets.close_sheets()
	hand_no = clampi(n, 1, 999999)
	if scores.size() != players():
		scores = _zero_scores()
	st = R.deal(hand_no, players(), draw_one, actions, draw_any)
	undo_stack.clear()
	_clear_marks()
	why_text = ""
	note = ""
	busy = false
	persist()
	render()
	if int(st["turn"]) != 0 and is_inside_tree():
		_ai_turn()


func new_game() -> void:
	sheets.close_sheets()
	scores = _zero_scores()
	start_hand(hand_no + 1)


func match_over() -> bool:
	return st["phase"] == "over" and R.match_winner(scores, single, int(st["result"].get("winner", -1))) >= 0


func next_hand() -> void:
	if match_over():
		new_game()
	else:
		start_hand(hand_no + 1)


func set_opponents(n: int) -> void:
	n = clampi(n, 1, 3)
	if n == opponents:
		return
	opponents = n
	new_game()


## Hints and refusals given under the old rule no longer hold.
func _forget_advice() -> void:
	_clear_marks()
	note = ""
	why_text = ""


func set_draw_one(on: bool) -> void:
	draw_one = on
	_forget_advice()
	if not st.is_empty():
		st["draw_one"] = on
	persist()
	render()


## Turning it off means a card that fits must be played.
func set_draw_any(on: bool) -> void:
	draw_any = on
	_forget_advice()
	if not st.is_empty():
		st["draw_any"] = on
	persist()
	render()


## Action cards take effect at once, like the other house rule. Turning them off puts the
## direction back to clockwise.
func set_actions(on: bool) -> void:
	actions = on
	_forget_advice()
	if not st.is_empty():
		st["actions"] = on
		if not on:
			st["dir"] = 1
	persist()
	render()


func set_single(on: bool) -> void:
	single = on
	persist()
	render()


func my_turn() -> bool:
	return not busy and int(st["turn"]) == 0 and st["phase"] == "play"


func can_undo() -> bool:
	return not busy and int(st["turn"]) == 0 and st["phase"] in ["play", "suit"] and not undo_stack.is_empty()


func _push_undo() -> void:
	undo_stack.append(R.copy(st))


func undo() -> void:
	if not can_undo():
		return
	st = undo_stack.pop_back()
	st["draw_one"] = draw_one
	st["actions"] = actions
	st["draw_any"] = draw_any
	if not actions:
		st["dir"] = 1
	_clear_marks()
	note = ""
	sheets.close_sheets()
	Feedback.play("tap", self)
	persist()
	render()


func _refuse(message: String, card: int = -1) -> void:
	note = message
	Feedback.play("error", self)
	if card >= 0:
		motion.shake(face(card))
	render()


func _rank_phrase(c: int) -> String:
	var w: String = R.RANK_WORD[R.rank(c)] if R.RANK_WORD.has(R.rank(c)) else str(R.rank(c) + 1)
	return ("an " if w == "ace" else "a ") + w


func tap_stock() -> void:
	if busy or st["phase"] == "over":
		return
	if st["phase"] == "suit":
		_refuse("Name a suit first.")
		return
	if int(st["turn"]) != 0:
		_refuse("Wait for your turn.")
		return
	if not R.can_draw(st, 0):
		if not R.legal_plays(st, 0).is_empty():
			if not draw_any:
				_refuse("You have a card to play.")
			elif draw_one and int(st["drew"]) >= 1:
				_refuse("You already drew. Play or pass.")
			else:
				_refuse("The stock is empty. Play a card.")
		elif R.can_pass(st, 0):
			_refuse("Nothing to draw. Pass.")
		else:
			_refuse("You already drew. Pass.")
		return
	_push_undo()
	var before: Array = (st["hands"][0] as Array).duplicate()
	st = R.draw(st, 0)
	for c in st["hands"][0]:
		if not c in before:
			board.spawn[c] = board.stock_card.position
	_clear_marks()
	note = ""
	Feedback.play("place", self)
	persist()
	render()


func tap_card(c: int) -> void:
	if busy or st["phase"] == "over" or not c in st["hands"][0]:
		return
	hint_card = -1
	hint_kind = ""
	if st["phase"] == "suit":
		_refuse("Name a suit first.", c)
		return
	if int(st["turn"]) != 0:
		_refuse("Wait for your turn.", c)
		return
	if not R.can_play(st, 0, c):
		_refuse("Needs %s or %s." % [R.SUIT_WORD[int(st["suit"])], _rank_phrase(R.top(st))], c)
		return
	_push_undo()
	st = R.play(st, 0, c)
	_coach_play(R.is_eight(c))
	_clear_marks()
	note = _my_effect_note(c)
	Feedback.play("place", self)
	persist()
	if st["phase"] == "over":
		undo_stack.clear()
		_end_hand()
	elif st["phase"] == "suit":
		render()
	else:
		undo_stack.clear()
		render()
		_ai_turn()


func choose_suit(s: int) -> void:
	if busy or st["phase"] != "suit" or int(st["turn"]) != 0:
		return
	st = R.choose_suit(st, 0, s)
	undo_stack.clear()
	_clear_marks()
	note = ""
	sheets.close_sheets()
	Feedback.play("tap", self)
	persist()
	if st["phase"] == "over":
		_end_hand()
		return
	render()
	_ai_turn()


func pass_turn() -> void:
	if busy or st["phase"] != "play" or int(st["turn"]) != 0:
		return
	if not R.can_pass(st, 0):
		_refuse("You can still play or draw.")
		return
	st = R.pass_turn(st, 0)
	undo_stack.clear()
	_clear_marks()
	note = ""
	Feedback.play("tap", self)
	persist()
	if st["phase"] == "over":
		_end_hand()
	else:
		render()
		_ai_turn()


func _on_key() -> void:
	if st["phase"] == "over":
		next_hand()
	elif R.can_pass(st, 0):
		pass_turn()


func _coach_play(eight: bool) -> void:
	coach_plays += 1
	if coach_step == 0:
		coach_step = 1
		coach_plays = 0
	elif coach_step == 1 and (eight or coach_plays >= 3):
		coach_step = 2
	elif coach_step == 2:
		coach_step = COACH.size()


func _end_hand() -> void:
	var res: Dictionary = st["result"]
	scores = R.add_score(scores, res)
	hands_played += 1
	if int(res["winner"]) == 0:
		hands_won += 1
	if match_over():
		games_played += 1
		if R.match_winner(scores, single, int(res["winner"])) == 0:
			games_won += 1
	busy = false
	persist()
	review.record_completion(maxi(hands_played, review.completions() + 1))
	render()
	sheets.show_hand_end.call_deferred()
	if not instant and is_inside_tree():
		get_tree().create_timer(REST_S).timeout.connect(at_rest)


## A finished hand is saved and its result is on screen: the one pause where the system review
## request may appear. The bridge decides; without the native plugin it does nothing.
func at_rest() -> void:
	review.maybe_request_review(RELEASE, not busy and not st.is_empty() and st["phase"] == "over")


# ── the computer ────────────────────────────────────────────────────────────
func _ai_turn() -> void:
	if st["phase"] != "play" or int(st["turn"]) == 0:
		busy = false
		render()
		return
	busy = true
	render()
	_ai_wait()


func _ai_wait() -> void:
	if instant or reduced_motion or not is_inside_tree():
		_ai_play()
	else:
		get_tree().create_timer(AI_DELAY).timeout.connect(_ai_play)


func _ai_play() -> void:
	if not is_inside_tree() or st["phase"] != "play" or int(st["turn"]) == 0:
		busy = false
		render()
		return
	var who := int(st["turn"])
	var parts: Array = []
	var drawn := 0
	while R.must_draw(st, who):
		st = R.draw(st, who)
		drawn += 1
	if drawn > 0:
		parts.append("drew %d" % drawn)
	var card := AI.choose_play(st, who)
	if card >= 0:
		st = R.play(st, who, card)
		var anchor: Vector2 = opp_anchors[who - 1] if who - 1 < opp_anchors.size() else Vector2.ZERO
		board.spawn[card] = anchor
		if st["phase"] == "suit":
			var s := AI.choose_suit(st, who)
			st = R.choose_suit(st, who, s)
			parts.append("played 8, chose %s" % R.SUIT_WORD[s])
		else:
			parts.append("played %s" % R.name_of(card))
			var effect := _effect_note(card, who)
			if effect != "":
				parts.append(effect)
	else:
		st = R.pass_turn(st, who)
		parts.append("passed")
	note = "%s %s." % [pname(who), ", ".join(parts)]
	Feedback.play("place", self)
	if st["phase"] == "over":
		_end_hand()
		return
	persist()
	if int(st["turn"]) != 0:
		render()
		_ai_wait()
	else:
		busy = false
		render()


## What an action card just did, in a few words ("you draw two", "skips Ben", "turns play").
## Call right after `R.play`, when the turn has already moved on.
func _effect_note(card: int, who: int) -> String:
	var act := R.action_of(st, card)
	if act == "" or st["phase"] == "over":
		return ""
	if act == "reverse":
		return "turns play"
	var victim := R.next_seat(st, who)
	if act == "skip":
		return "skips %s" % ("you" if victim == 0 else pname(victim))
	return "you draw two" if victim == 0 else "%s draws two" % pname(victim)


## The status line after you play an action card ("Ben misses a turn."), or "".
func _my_effect_note(card: int) -> String:
	var act := R.action_of(st, card)
	if act == "" or st["phase"] != "play":
		return ""
	if act == "reverse":
		return "Play turns around."
	var victim := pname(R.next_seat(st, 0))
	return ("%s misses a turn." if act == "skip" else "%s draws two and misses a turn.") % victim


# ── hint ────────────────────────────────────────────────────────────────────
func hint() -> void:
	if not my_turn():
		return
	var h := AI.hint(st, 0)
	hint_kind = h["kind"]
	hint_card = h["card"]
	why_text = h["why"]
	note = ""
	Feedback.play("tap", self)
	render()
	if hint_card >= 0 and not reduced_motion:
		motion.pulse(face(hint_card))


# ── render ──────────────────────────────────────────────────────────────────
func result_line() -> String:
	var res: Dictionary = st["result"]
	var winner: int = res.get("winner", -1)
	if res.get("kind", "") == "blocked":
		return "Blocked. %s has the lowest hand." % ("You have" if winner == 0 else pname(winner))
	if winner == 0:
		return "You went out. The others score their cards."
	return "%s went out." % pname(winner)


func status_text() -> String:
	if st["phase"] == "over":
		return result_line()
	if st["phase"] == "suit":
		return "Name a suit for the 8."
	if busy:
		return note if note != "" else "%s is thinking." % pname(int(st["turn"]))
	if note != "":
		return note
	var must_draw: bool = R.must_draw(st, 0)
	var fits: Array = R.legal_plays(st, 0)
	if hint_kind == "card":
		return "Try the marked card."
	if hint_kind == "stock":
		return "Try the stock."
	if hint_kind == "pass":
		return "Try Pass."
	if coach_step < COACH.size() and not must_draw and not R.can_pass(st, 0):
		return COACH[coach_step]
	if must_draw:
		return "No match. Tap the stock to draw."
	if R.can_pass(st, 0):
		return "Nothing to play. Pass." if fits.is_empty() else "Play a card or pass."
	if R.can_draw(st, 0) and fits.all(func(c: int) -> bool: return R.is_eight(c)):
		return "Play the 8, or draw to save it."
	return "Match the suit or number."


func render() -> void:
	if not is_inside_tree() or board == null or board.root == null or status == null or st.is_empty():
		return
	title_sub.text = "Hand %d · %s" % [hand_no, "one hand only" if single else "ends at %d" % R.TARGET]
	status.text = status_text()
	undo_btn.disabled = not can_undo()
	hint_btn.disabled = not my_turn()
	var over: bool = st["phase"] == "over"
	var can_p: bool = my_turn() and R.can_pass(st, 0)
	key_btn.visible = over or can_p
	key_btn.text = ("New game" if match_over() else "Next hand") if over else "Pass"
	key_btn.accessibility_name = key_btn.text
	board.place_all()
	if st["phase"] == "suit" and int(st["turn"]) == 0 and sheet_layer.get_child_count() == 0:
		sheets.open_suit.call_deferred()


func face(c: int) -> CardFace:
	if faces.has(c):
		return faces[c]
	var f := CardFace.new()
	f.setup(R.RANKS[R.rank(c)], R.SUITS[R.suit(c)], look)
	f.pressed.connect(tap_card.bind(c))
	board.root.add_child(f)
	faces[c] = f
	return f


# ── QA hooks (tests, tools/qa_shot.gd, store capture): see qa.gd ────────────
func qa_reset(seed_no: int) -> void:
	Qa.reset(self, seed_no)


func qa_play_moves(n: int) -> void:
	Qa.play_moves(self, n)


func qa_table(mine: String, theirs: Array, top: String, suit_code: String = "") -> void:
	Qa.table(self, mine, theirs, top, suit_code)


func qa_mode(mode: String) -> void:
	Qa.mode(self, mode)
