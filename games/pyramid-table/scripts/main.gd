extends Control
## Pyramid Table: flow, state and persistence. Rules live in rules.gd, the cards and
## slots in board.gd, sheets in sheets.gd. Identity: indigo felt, ivory cards, saffron.
## See ../DESIGN.md.

const R = preload("res://scripts/rules.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Look = preload("res://scripts/kit/skin.gd")
const CardFace = preload("res://scripts/kit/card_face.gd")
const Board = preload("res://scripts/board.gd")
const Sheets = preload("res://scripts/sheets.gd")
const HintSearch = preload("res://scripts/hint_search.gd")
const QaHooks = preload("res://scripts/qa_hooks.gd")
const FontChain = preload("res://scripts/font_chain.gd")
const Winnable = preload("res://scripts/winnable_deals.gd")
const Milestones = preload("res://scripts/milestones.gd")
const I18n = preload("res://scripts/i18n.gd")
const PairCard = preload("res://scripts/pair_card.gd")

const FELT := Color("#1D2455")
const FELT_DEEP := Color("#121738")
const SLOT := Color("#2A3472")
const SLOT_EDGE := Color("#9AA6E6")
const ON_FELT := Color("#EEF0FB")
const IVORY := Color("#FBF7EE")
const INK := Color("#1C2230")
const SAFFRON := Color("#F5A524")
const SAFFRON_EDGE := Color("#7A4E06")
const CARD_RED := Color("#B3261E")
const CARD_BLUE := Color("#1F5AA6")
const CARD_GREEN := Color("#2E6B3A")
const CARD_BACK := Color("#4B3F9E")
const CARD_BACK_INK := Color("#D9D2FA")

const SAVE := "user://pyramid_v1.json"
const UNDO_DEPTH := 150
const MAX_DEAL := 999999
## A hint searches for a winning line with at most this many nodes and this much time.
const HINT_BUDGET := 30000
const HINT_TIME_MS := 300
## Deals the QA captures use: both are won by the built-in solver in a few milliseconds.
const QA_DEAL := 9
## English source lines; every one is shown through I18n.t(). Keep each a whole sentence.
const COACH := [
	"Tap two free cards that add up to 13.",
	"A king is 13. Tap it alone.",
	"No pair? Tap the stock for a card.",
]
const SUIT_WORD := ["clubs", "diamonds", "hearts", "spades"]
const NO_MOVES_WHY := "No moves left. Undo, or start a new deal."
const NO_MOVES := "No moves left."
const NO_SURE := "%s No sure way out found from here; Undo may help."

var deal_no := 1
var st: Dictionary = {}
var start_st: Dictionary = {}
var moves := 0
var sel := -1  # location of the selected card, or -1
var hint_move: Dictionary = {}
var hint_sure := true  # false when the hint is a one-move guess with no known way out
var hint_line: Array = []  # winning line from the last sure hint; its first move is the hint
var hint_line_key := ""  # R.key of the position hint_line[0] is played from
var hint_failed_key := ""  # R.key of the last position where the search found no line
## Wall-clock cap for one hint search. Play keeps HINT_TIME_MS; tests that check what the search
## finds lift it so only the node budget, which does not depend on machine speed, ends a search.
var hint_time_ms := HINT_TIME_MS
var why_text := ""  # the explanation of the last hint, in the current language
var why_move: Dictionary = {}  # the last hinted move, explained again after a language change
var why_none := false  # true when the last hint found no move at all
var lang := ""  # the chosen language; "" follows the phone
var note := ""
var coach_step := 0
var undo_stack: Array = []
var done := false
var reduced_motion := false
var four_colour := false
var winnable_only := true  # new and next deals come from Winnable.DEALS
var show_pairs := true  # mark the free cards that make 13 with the selected card
var instant := false
var games_played := 0
var games_won := 0
var best_moves := 0
var recorded := false
var pending: Variant = null
var last_seal := 0  # mark won by the latest win this session (0 = none); never saved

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
var key_btn: Button


func _ready() -> void:
	motion.owner = self
	_fonts()
	_load()
	# Language is applied before any control is built. Every string is translated explicitly
	# (I18n.t), so the scene itself must not translate text a second time.
	I18n.apply(lang)
	_font_fallbacks()
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	motion.reduced_motion = reduced_motion
	_construct()
	Display.watch(self)
	get_viewport().size_changed.connect(_layout)
	if pending is Dictionary and _restore(pending):
		pass
	else:
		new_deal(deal_no)
	pending = null
	_layout()


func _fonts() -> void:
	f_title = Look.font("res://fonts/Fraunces-Variable.ttf", 700, {}, {"lnum": 1})
	f_num = Look.font("res://fonts/Fraunces-Variable.ttf", 800, {}, {"lnum": 1, "tnum": 1})
	f_ui = Look.font("res://fonts/Nunito-Variable.ttf", 600)
	f_ui_bold = Look.font("res://fonts/Nunito-Variable.ttf", 800)
	look = {
		"paper": IVORY, "ink": INK, "red": CARD_RED, "blue": CARD_BLUE, "green": CARD_GREEN,
		"back": CARD_BACK, "back_ink": CARD_BACK_INK, "edge": Color(0, 0, 0, 0.3), "select": SAFFRON,
		"font": f_num, "radius": 6, "four_color": four_colour,
	}


## Explicit CJK fallbacks on every game font, ordered for the current language.
func _font_fallbacks() -> void:
	FontChain.apply(f_title, f_num, f_ui, f_ui_bold)


# ── persistence ─────────────────────────────────────────────────────────────
func _is_num(v: Variant) -> bool:
	return (v is int or v is float) and not is_nan(float(v)) and not is_inf(float(v))


func _int_or(v: Variant, lo: int, hi: int, fallback: int) -> int:
	return clampi(int(v), lo, hi) if _is_num(v) else fallback


func _load() -> void:
	var s := read_data()
	# A fresh install starts on the first winnable deal; a saved game keeps its own deal.
	deal_no = _int_or(s.get("deal_no"), 1, MAX_DEAL, Winnable.DEALS[0] if s.is_empty() else 1)
	winnable_only = s.get("winnable_only", true) != false
	show_pairs = s.get("show_pairs", true) != false
	var c: Variant = s.get("coach", 0 if s.is_empty() else COACH.size())
	coach_step = clampi(int(c), 0, COACH.size()) if _is_num(c) else COACH.size()
	reduced_motion = s.get("reduced_motion", false) == true
	four_colour = s.get("four_colour", false) == true
	look["four_color"] = four_colour
	games_played = _int_or(s.get("games_played"), 0, 1000000, 0)
	games_won = _int_or(s.get("games_won"), 0, games_played, 0)
	best_moves = _int_or(s.get("best_moves"), 0, 100000, 0)
	recorded = s.get("recorded", false) == true
	lang = _saved_lang(s.get("lang"))
	pending = s.get("game")


## Optional key: the chosen language. "" (follow the phone) is the default; anything that is not
## a supported or loaded locale reads as "".
func _saved_lang(raw: Variant) -> String:
	if not (raw is String):
		return ""
	var code: String = raw
	if code == "" or code in I18n.LANGS or TranslationServer.get_loaded_locales().has(code):
		return code
	return ""


func snapshot() -> Dictionary:
	var hist: Array = []
	for h in undo_stack.slice(maxi(0, undo_stack.size() - 40)):
		hist.append(h)
	return {"deal": deal_no, "state": st, "moves": moves, "done": done, "undo": hist}


func _restore(g: Dictionary) -> bool:
	if not R.valid(g.get("state")) or not _is_num(g.get("deal")) or not _is_num(g.get("moves")):
		return false
	deal_no = _int_or(g["deal"], 1, MAX_DEAL, 1)
	start_st = R.deal(deal_no)
	st = R.normalised(g["state"])
	moves = _int_or(g["moves"], 0, 1000000, 0)
	done = g.get("done", false) == true and R.won(st)
	undo_stack.clear()
	var hist: Variant = g.get("undo", [])
	if hist is Array:
		for h in hist:
			if h is Dictionary and R.valid(h.get("state")) and _is_num(h.get("moves")):
				undo_stack.append({"state": R.normalised(h["state"]), "moves": int(h["moves"])})
	sel = -1
	hint_move = {}
	_clear_hint_line()
	why_text = ""
	why_move = {}
	why_none = false
	note = ""
	return true


func persist() -> void:
	save_data({"deal_no": deal_no, "coach": coach_step, "reduced_motion": reduced_motion,
		"four_colour": four_colour, "winnable_only": winnable_only, "show_pairs": show_pairs, "games_played": games_played,
		"games_won": games_won, "best_moves": best_moves, "recorded": recorded, "game": snapshot(), "lang": lang})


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
func _construct() -> void:
	board = Board.new(self)
	sheets = Sheets.new(self)
	_build()


## Saves and applies a language ("" follows the phone). Call relocalize() to redraw.
func set_language(code: String) -> void:
	lang = code
	I18n.apply(code)
	_font_fallbacks()
	persist()


## Rebuilds the screen in the current language: every control is made again from the table.
## The game itself (board, cards, undo, hint) is untouched; the last hint is explained again.
func relocalize() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	faces.clear()
	if why_text != "":
		if why_none:
			why_text = I18n.t(NO_MOVES_WHY)
		elif not why_move.is_empty() and why_move in R.legal_moves(st):
			why_text = _hint_why(why_move, hint_sure)
	_construct()
	_layout()


func _ghost(text: String, a11y: String, w: float) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = a11y
	b.custom_minimum_size = Vector2(w, 48)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Look.dress(b, {"normal": Look.box(Color(0, 0, 0, 0), 24, ON_FELT.darkened(0.25), 2),
		"hover": Look.box(SLOT, 24, ON_FELT, 2), "pressed": Look.box(SAFFRON, 24, SAFFRON_EDGE, 2),
		"disabled": Look.box(Color(0, 0, 0, 0), 24, ON_FELT.darkened(0.6), 2),
		"focus": Look.focus_ring(SAFFRON, 24), "ink": ON_FELT, "ink_disabled": ON_FELT.darkened(0.45)}, f_ui_bold, 18)
	return b


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = FELT
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	Look.texture_layer(self, Look.grain(FELT_DEEP, 0.08, 128, 41))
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
	var title := Look.label(titles, I18n.t("Pyramid Table"), f_title, 28, ON_FELT)
	title.accessibility_name = I18n.t("Pyramid Table")
	title_sub = Look.label(titles, "", f_ui, 16, ON_FELT.darkened(0.1))
	title_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # a long language wraps rather than widening the header
	help_btn = _ghost(I18n.t("?"), I18n.t("Help"), 48)
	help_btn.add_theme_font_override("font", f_title)
	help_btn.add_theme_font_size_override("font_size", 24)
	help_btn.pressed.connect(func() -> void:
		motion.press(help_btn)
		sheets.open_help())
	row.add_child(help_btn)
	menu_btn = _ghost(I18n.t("Menu"), I18n.t("Open menu"), 84)
	menu_btn.pressed.connect(func() -> void:
		motion.press(menu_btn)
		sheets.open_menu())
	row.add_child(menu_btn)
	board.root = Control.new()
	board.root.custom_minimum_size = Vector2(0, 420)
	board.root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(board.root)
	board.build_slots()
	board.root.resized.connect(board.snap_place)
	status = Look.label(page, "", f_ui_bold, 18, ON_FELT, HORIZONTAL_ALIGNMENT_CENTER)
	status.custom_minimum_size.y = 30
	status.accessibility_name = I18n.t("Status")
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	page.add_child(actions)
	undo_btn = _ghost(I18n.t("Undo"), I18n.t("Undo"), 84)
	undo_btn.pressed.connect(func() -> void:
		motion.press(undo_btn)
		undo())
	actions.add_child(undo_btn)
	hint_btn = _ghost(I18n.t("Hint"), I18n.t("Hint"), 84)
	hint_btn.pressed.connect(func() -> void:
		motion.press(hint_btn)
		hint())
	actions.add_child(hint_btn)
	key_btn = Button.new()
	key_btn.custom_minimum_size = Vector2(0, 52)
	key_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Look.dress(key_btn, {"normal": Look.key(SAFFRON, 14, SAFFRON_EDGE, 4), "hover": Look.key(SAFFRON.lightened(0.08), 14, SAFFRON_EDGE, 4),
		"pressed": Look.box(SAFFRON_EDGE, 14, SAFFRON_EDGE, 1), "disabled": Look.box(SLOT, 14, SLOT, 1),
		"focus": Look.focus_ring(ON_FELT, 14), "ink": INK, "ink_disabled": ON_FELT}, f_ui_bold, 20)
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


func _on_key() -> void:
	if done or R.won(st) or stuck():
		new_deal(next_deal_no())


## The deal after this one: the next winnable deal when that switch is on, else the next number.
func next_deal_no() -> int:
	if winnable_only:
		return mini(Winnable.next_after(deal_no), MAX_DEAL)
	return mini(deal_no + 1, MAX_DEAL)


## The deal before this one, on the same rule as next_deal_no().
func previous_deal_no() -> int:
	if winnable_only:
		return Winnable.previous_before(deal_no)
	return maxi(1, deal_no - 1)


# ── flow ────────────────────────────────────────────────────────────────────
func new_deal(n: int) -> void:
	sheets.close_sheets()
	if not done and moves > 0 and not recorded:
		games_played += 1
	deal_no = clampi(n, 1, MAX_DEAL)
	start_st = R.deal(deal_no)
	st = R.copy(start_st)
	moves = 0
	undo_stack.clear()
	sel = -1
	hint_move = {}
	_clear_hint_line()
	why_text = ""
	note = ""
	done = false
	recorded = false
	last_seal = 0
	persist()
	render()


func restart_deal() -> void:
	sheets.close_sheets()
	st = R.copy(start_st)
	moves = 0
	undo_stack.clear()
	sel = -1
	hint_move = {}
	_clear_hint_line()
	note = ""
	done = false
	last_seal = 0
	persist()
	render()


func stuck() -> bool:
	return R.stuck(st)


## Where a card is right now: {zone: "pyr"|"waste"|"stock", loc: int} or {} if it is gone.
func locate(c: int) -> Dictionary:
	var idx: int = (st["pyr"] as Array).find(c)
	if idx >= 0:
		return {"zone": "pyr", "loc": idx}
	var w: Array = st["waste"]
	if not w.is_empty() and w[w.size() - 1] == c:
		return {"zone": "waste", "loc": R.WASTE}
	var s: Array = st["stock"]
	if not s.is_empty() and s[s.size() - 1] == c:
		return {"zone": "stock", "loc": -1}
	return {}


func selected_card() -> int:
	return R.card_at(st, sel) if sel >= 0 else -1


## Free cards that make 13 with the selected card (never the selected card itself).
## Empty when nothing is selected, when pair marks are off, or when the pyramid is cleared.
func pair_locs() -> Array:
	var out: Array = []
	if sel < 0 or not show_pairs or done:
		return out
	for loc in R.exposed_locs(st):
		if loc != sel and R.can_pair(st, sel, loc):
			out.append(loc)
	return out


func tap_card(c: int) -> void:
	if done:
		return
	var where := locate(c)
	if where.is_empty():
		return
	hint_move = {}
	if where["zone"] == "stock":
		tap_stock()
		return
	var loc: int = where["loc"]
	if not R.exposed(st, loc):
		note = I18n.t("That card is covered.")
		motion.shake(face(c))
		Feedback.play("error", self)
		render()
		return
	if R.can_king(st, loc):
		_try({"kind": "king", "a": loc}, c)
		return
	if sel < 0:
		sel = loc
		note = ""
		Feedback.play("tap", self)
		render()
		return
	if sel == loc:
		sel = -1
		note = ""
		render()
		return
	var other := R.card_at(st, sel)
	var m := {"kind": "pair", "a": sel, "b": loc}
	if R.can_move(st, m):
		_try(m, c)
		return
	note = I18n.t("%s and %s make %d, not 13.") % [R.RANKS[R.rank(other)], R.RANKS[R.rank(c)], R.value(other) + R.value(c)]
	sel = loc
	motion.shake(face(c))
	Feedback.play("error", self)
	render()


## Taps on the stock: turn a card, or turn the waste over for another pass.
func tap_stock() -> void:
	if done:
		return
	hint_move = {}
	sel = -1
	if R.can_draw(st):
		_try({"kind": "draw"}, -1)
	elif R.can_recycle(st):
		_try({"kind": "recycle"}, -1)
	else:
		note = I18n.t("No cards left to turn.") if (st["waste"] as Array).is_empty() or int(st["passes"]) <= 1 else ""
		Feedback.play("error", self)
		render()


func _try(m: Dictionary, shake_card: int) -> void:
	if not R.can_move(st, m):
		note = I18n.t("That move is not allowed.")
		Feedback.play("error", self)
		if shake_card >= 0:
			motion.shake(face(shake_card))
		render()
		return
	var on_line := _is_hinted(m)
	_push_undo()
	st = R.apply(st, m)
	moves += 1
	sel = -1
	note = ""
	if on_line:
		hint_line = hint_line.slice(1)
		hint_line_key = R.key(st)
	match m["kind"]:
		"pair", "king":
			if coach_step < COACH.size():
				coach_step = maxi(coach_step, 2 if m["kind"] == "king" else 1)
			Feedback.play("place", self)
		_:
			if coach_step < COACH.size():
				coach_step = COACH.size()
			Feedback.play("tap", self)
	if R.won(st):
		_finish()
	persist()
	render()


func _finish() -> void:
	done = true
	if not recorded:
		recorded = true
		games_played += 1
		var won_before := games_won
		games_won += 1
		last_seal = Milestones.reached(won_before, games_won)
		if best_moves == 0 or moves < best_moves:
			best_moves = moves
	coach_step = COACH.size()
	persist()
	render.call_deferred()
	sheets.show_win.call_deferred()


func _push_undo() -> void:
	undo_stack.append({"state": R.copy(st), "moves": moves})
	if undo_stack.size() > UNDO_DEPTH:
		undo_stack.pop_front()


func can_undo() -> bool:
	return not undo_stack.is_empty() and not done


func undo() -> void:
	if not can_undo():
		return
	var h: Dictionary = undo_stack.pop_back()
	st = h["state"]
	moves = int(h["moves"])
	sel = -1
	hint_move = {}
	_clear_hint_line()
	note = ""
	last_seal = 0
	Feedback.play("tap", self)
	persist()
	render()


# ── hint ────────────────────────────────────────────────────────────────────
func hint() -> void:
	if done:
		return
	sel = -1
	var best := _sure_move()
	hint_sure = not best.is_empty()
	if best.is_empty():
		best = R.best_move(st)
	if best.is_empty():
		hint_move = {}
		why_text = I18n.t(NO_MOVES_WHY)
		why_move = {}
		why_none = true
		note = I18n.t(NO_MOVES)
		render()
		return
	hint_move = best
	why_move = best
	why_none = false
	why_text = _hint_why(best, hint_sure)
	note = ""
	Feedback.play("tap", self)
	render()


## The next move of a winning line from here: the cached line's first move when this position
## is on it, else one search (never repeated for a position it failed on). {} if none is known.
func _sure_move() -> Dictionary:
	var key := R.key(st)
	if not hint_line.is_empty() and hint_line_key == key:
		return hint_line[0]
	if key == hint_failed_key:
		return {}
	hint_line = HintSearch.line(st, HINT_BUDGET, hint_time_ms)
	hint_line_key = key
	if hint_line.is_empty():
		hint_failed_key = key
		return {}
	return hint_line[0]


## True if `m` is the next move of the cached line from the current position.
func _is_hinted(m: Dictionary) -> bool:
	if hint_line.is_empty() or hint_line_key != R.key(st):
		return false
	var h: Dictionary = hint_line[0]
	if m["kind"] != h["kind"]:
		return false
	match m["kind"]:
		"pair":
			return (m["a"] == h["a"] and m["b"] == h["b"]) or (m["a"] == h["b"] and m["b"] == h["a"])
		"king":
			return m["a"] == h["a"]
	return true


func _clear_hint_line() -> void:
	hint_line = []
	hint_line_key = ""
	hint_failed_key = ""


## A card's name in the current language, e.g. "Seven of spades" or "Ace of clubs".
func card_name(c: int) -> String:
	var rn: String = I18n.t(R.RANK_WORD[R.rank(c)]) if R.RANK_WORD.has(R.rank(c)) else str(R.rank(c) + 1)
	return I18n.t("%s of %s") % [rn, I18n.t(SUIT_WORD[R.suit(c)])]


func _short(c: int) -> String:
	return I18n.t(R.RANK_WORD[R.rank(c)]) if R.RANK_WORD.has(R.rank(c)) else str(R.value(c))


## The hint's explanation; an unsure hint says there is no known way out.
func _hint_why(m: Dictionary, sure: bool) -> String:
	return _why(m) if sure else I18n.t(NO_SURE) % _why(m)


func _why(m: Dictionary) -> String:
	match m["kind"]:
		"pair":
			var a: int = R.card_at(st, m["a"])
			var b: int = R.card_at(st, m["b"])
			return I18n.t("The %s (%d) and the %s (%d) add up to 13.") % [_short(a), R.value(a), _short(b), R.value(b)]
		"king":
			return I18n.t("The king is worth 13, so it leaves on its own.")
		"draw":
			return I18n.t("No pair is free, so turn a card from the stock.")
	return I18n.t("The stock is empty. Turn the waste over for another pass.")


# ── render ──────────────────────────────────────────────────────────────────
func status_text() -> String:
	if done:
		return I18n.t("Pyramid cleared.")
	if note != "":
		return note
	if stuck():
		return I18n.t("No moves left. Undo, or try a new deal.")
	if coach_step < COACH.size():
		return I18n.t(COACH[coach_step])
	if not hint_move.is_empty():
		return I18n.t("Try the lit cards.")
	return ""


func render() -> void:
	if not is_inside_tree() or board == null or board.root == null or status == null:
		return
	title_sub.text = I18n.t("Deal %d · %d of %d") % [deal_no, R.PYR - R.pyramid_left(st), R.PYR]
	status.text = status_text()
	undo_btn.disabled = not can_undo()
	hint_btn.disabled = done
	key_btn.visible = done or stuck()
	key_btn.text = I18n.t("Next deal")
	key_btn.accessibility_name = key_btn.text
	_fit_actions()
	board.place_all()


## The action row (Undo, Hint, the key button) steps its text down together, never below 16 px,
## until the row fits the phone. Longer languages take smaller labels; the row never widens the page.
func _fit_actions() -> void:
	var row: Container = undo_btn.get_parent()
	var budget := get_viewport_rect().size.x - 32.0
	var delta := 0
	while true:
		undo_btn.add_theme_font_size_override("font_size", maxi(16, 18 - delta))
		hint_btn.add_theme_font_size_override("font_size", maxi(16, 18 - delta))
		key_btn.add_theme_font_size_override("font_size", maxi(16, 20 - delta))
		var w := 8.0 * maxf(row.get_child_count() - 1, 0)
		for b in row.get_children():
			w += (b as Control).get_combined_minimum_size().x
		if w <= budget or delta >= 4:
			break
		delta += 1
	# The wide key button ("Next deal") wraps onto two lines rather than push the row past
	# the screen edge; Undo and Hint are single short words and keep their whole text.
	key_btn.autowrap_mode = TextServer.AUTOWRAP_OFF
	if _row_min_width(row) > budget:
		key_btn.autowrap_mode = TextServer.AUTOWRAP_WORD


## Width the visible buttons of a row need.
func _row_min_width(row: Container) -> float:
	var shown: Array = row.get_children().filter(func(b): return (b as Control).visible)
	var w := 8.0 * maxf(shown.size() - 1, 0)
	for b in shown:
		w += (b as Control).get_combined_minimum_size().x
	return w


func face(c: int) -> CardFace:
	if faces.has(c):
		return faces[c]
	var f := PairCard.new()
	f.setup(R.RANKS[R.rank(c)], R.SUITS[R.suit(c)], look)
	f.card_text = card_name(c)
	f.pressed.connect(tap_card.bind(c))
	board.root.add_child(f)
	faces[c] = f
	return f


# ── QA hooks (tools/qa_shot.gd, store capture; the modes live in qa_hooks.gd) ──
func qa_mode(mode: String) -> void:
	QaHooks.run(self, mode)


## Plays n moves of a solver line from move from_k (tests and store captures use it).
func _qa_play(n: int, from_k: int = 0) -> void:
	QaHooks.play(self, n, from_k)
