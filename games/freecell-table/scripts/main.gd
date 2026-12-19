extends Control
## FreeCell Table: flow, state and persistence. Rules live in rules.gd, the cards and
## slots in board.gd, sheets in sheets.gd. Identity: sunroom teal, ivory cards, coral.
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
const Daily = preload("res://scripts/daily.gd")
const HintSearch = preload("res://scripts/hint_search.gd")
const TargetCard = preload("res://scripts/target_card.gd")
const Milestones = preload("res://scripts/milestones.gd")
const I18n = preload("res://scripts/i18n.gd")
const FontChain = preload("res://scripts/font_chain.gd")

const FELT := Color("#0E3D4A")
const FELT_DEEP := Color("#082A33")
const SLOT := Color("#14505F")
const SLOT_EDGE := Color("#7FB3BC")
const ON_FELT := Color("#EAF5F5")
const IVORY := Color("#FBF7EE")
const INK := Color("#1C2230")
const CORAL := Color("#F08A5D")
const CORAL_EDGE := Color("#9A4A2B")
const CARD_RED := Color("#B3261E")
const CARD_BLUE := Color("#1F5AA6")
const CARD_GREEN := Color("#2E6B3A")

const SAVE := "user://freecell_v1.json"
const UNDO_DEPTH := 120
var hint_ms := 400  # and at most this long, so a hint never stalls the table (tests may set 0: steps only)
const COACH := [
	"Tap a card, then tap where it goes.",
	"Build down, alternating colours.",
	"Send aces up first. Clear the table.",
]
const SUIT_WORD := ["clubs", "diamonds", "hearts", "spades"]
const NO_MOVES_WHY := "No moves left. Undo, or start the deal again."

var deal_no := 1
var st: Dictionary = {}
var start_st: Dictionary = {}
var moves := 0
var sel: Dictionary = {}  # {from, i, n} or empty
var hint_move: Dictionary = {}
var hint_line: Array = []  # solver line from the last sure hint; the first move is the one hinted
var hint_line_key := ""  # R.key of the position after hint_line[0] is played
var hint_sure := true  # false when the hint is a one-move guess with no known way out
var hint_solves := 0  # how many times the solver ran (tests check the cache)
var hint_fail_key := ""  # R.key of the last position where the solver found no line (not searched again)
var why_text := ""
var note := ""
var coach_step := 0
var undo_stack: Array = []
var done := false
var reduced_motion := false
var four_colour := false
var auto_home := true
var show_targets := true  # destination marks while a card is selected (menu switch)
var instant := false
var games_played := 0
var games_won := 0
var best_moves := 0
var recorded := false
var last_seal := 0  # mark won by the latest win this session (0 = none); never saved
var daily_day := -1  # day index when the current deal is a daily deal, else -1
var daily_cleared: Array = []  # day indices of cleared daily deals (see daily.gd)
var home_deal := 1  # the numbered deal the player returns to after a daily deal
var home_game: Dictionary = {}  # that deal's saved position while a daily deal is open
var today_override := -1  # tests and captures pin "today" to a day index
var pending: Variant = null
var lang := ""  # the chosen language; "" follows the phone
var why_move: Dictionary = {}  # the last hinted move, explained again after a language change
var why_none := false  # the last hint found no move at all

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
		"back": Color("#2D4370"), "back_ink": Color("#D3DCEE"), "edge": Color(0, 0, 0, 0.3), "select": CORAL,
		"font": f_num, "radius": 6, "four_color": four_colour,
	}


## Bundled fallbacks (Nunito, Lato Greek) ahead of the system ones, so Greek, Cyrillic and
## Vietnamese never fall to a device font; then explicit CJK fallbacks for the current language.
func _font_fallbacks() -> void:
	FontChain.apply(f_title, f_num, f_ui, f_ui_bold)


# ── persistence ─────────────────────────────────────────────────────────────
func _is_num(v: Variant) -> bool:
	return (v is int or v is float) and not is_nan(float(v)) and not is_inf(float(v))


func _int_or(v: Variant, lo: int, hi: int, fallback: int) -> int:
	return clampi(int(v), lo, hi) if _is_num(v) else fallback


func _load() -> void:
	var s := read_data()
	deal_no = _int_or(s.get("deal_no"), 1, 999999, 1)
	var c: Variant = s.get("coach", 0 if s.is_empty() else COACH.size())
	coach_step = clampi(int(c), 0, COACH.size()) if _is_num(c) else COACH.size()
	reduced_motion = s.get("reduced_motion", false) == true
	lang = _saved_lang(s.get("lang"))
	four_colour = s.get("four_colour", false) == true
	auto_home = s.get("auto_home", true) != false
	var tv: Variant = s.get("show_targets", true)
	show_targets = not (tv is bool and tv == false)
	look["four_color"] = four_colour
	games_played = _int_or(s.get("games_played"), 0, 1000000, 0)
	games_won = _int_or(s.get("games_won"), 0, games_played, 0)
	best_moves = _int_or(s.get("best_moves"), 0, 100000, 0)
	recorded = s.get("recorded", false) == true
	home_deal = _int_or(s.get("home_deal"), 1, 999999, deal_no)
	var dc: Variant = s.get("daily_cleared", [])
	if dc is Array:
		for d in dc:
			if _is_num(d):
				daily_cleared = Daily.mark(daily_cleared, int(d))
	var hg: Variant = s.get("home_game", {})
	home_game = hg if hg is Dictionary else {}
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
	return {"deal": deal_no, "state": st, "moves": moves, "done": done, "undo": hist, "daily": daily_day}


func _restore(g: Dictionary) -> bool:
	if not R.valid(g.get("state")) or not _is_num(g.get("deal")) or not _is_num(g.get("moves")):
		return false
	deal_no = _int_or(g["deal"], 1, 999999, 1)
	start_st = R.deal(deal_no)
	st = R.normalised(g["state"])
	moves = _int_or(g["moves"], 0, 1000000, 0)
	done = g.get("done", false) == true and R.won(st)
	daily_day = _int_or(g.get("daily"), -1, 1000000, -1)
	if daily_day >= 0 and Daily.deal_for(daily_day) != deal_no:
		daily_day = -1
	undo_stack.clear()
	var hist: Variant = g.get("undo", [])
	if hist is Array:
		for h in hist:
			if h is Dictionary and R.valid(h.get("state")) and _is_num(h.get("moves")):
				undo_stack.append({"state": R.normalised(h["state"]), "moves": int(h["moves"])})
	sel = {}
	hint_move = {}
	_clear_hint_line()
	why_text = ""
	why_move = {}
	why_none = false
	note = ""
	last_seal = 0
	return true


func persist() -> void:
	save_data({"deal_no": deal_no, "coach": coach_step, "reduced_motion": reduced_motion,
		"four_colour": four_colour, "auto_home": auto_home, "show_targets": show_targets, "games_played": games_played,
		"games_won": games_won, "best_moves": best_moves, "recorded": recorded, "game": snapshot(),
		"home_deal": home_deal, "home_game": home_game, "daily_cleared": daily_cleared, "lang": lang})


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
		"hover": Look.box(SLOT, 24, ON_FELT, 2), "pressed": Look.box(CORAL, 24, CORAL_EDGE, 2),
		"disabled": Look.box(Color(0, 0, 0, 0), 24, ON_FELT.darkened(0.6), 2),
		"focus": Look.focus_ring(CORAL, 24), "ink": ON_FELT, "ink_disabled": ON_FELT.darkened(0.45)}, f_ui_bold, 18)
	return b


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = FELT
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	Look.texture_layer(self, Look.grain(FELT_DEEP, 0.08, 128, 23))
	scroll = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# Scrolls by touch with no bar. An automatic bar took width when it appeared, which made the
	# board shorter, which hid the bar again: an endless relayout when the page was within a few
	# pixels of the screen height (Bulgarian, 375x667, 2026-12-19).
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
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
	var title := Look.label(titles, I18n.t("FreeCell Table"), f_title, 28, ON_FELT)
	title.accessibility_name = I18n.t("FreeCell Table")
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
	Look.dress(key_btn, {"normal": Look.key(CORAL, 14, CORAL_EDGE, 4), "hover": Look.key(CORAL.lightened(0.08), 14, CORAL_EDGE, 4),
		"pressed": Look.box(CORAL_EDGE, 14, CORAL_EDGE, 1), "disabled": Look.box(SLOT, 14, SLOT, 1),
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
	if done or R.won(st):
		next_deal()
	elif stuck():
		undo()


# ── flow ────────────────────────────────────────────────────────────────────
## Starts deal n fresh. daily is the day index for a daily deal, or -1 for a numbered deal.
func new_deal(n: int, daily: int = -1) -> void:
	sheets.close_sheets()
	if not done and moves > 0 and not recorded:
		games_played += 1
	deal_no = clampi(n, 1, 999999)
	daily_day = daily
	if daily < 0:
		home_deal = deal_no
		home_game = {}
	start_st = R.deal(deal_no)
	st = R.copy(start_st)
	moves = 0
	undo_stack.clear()
	sel = {}
	hint_move = {}
	_clear_hint_line()
	why_text = ""
	why_move = {}
	why_none = false
	note = ""
	done = false
	recorded = false
	last_seal = 0
	_settle_home()
	persist()
	render()


## Today's day index from the device's local calendar date.
func today() -> int:
	if today_override >= 0:
		return today_override
	var d := Time.get_date_dict_from_system()
	return Daily.day_index(int(d["year"]), int(d["month"]), int(d["day"]))


func daily_cleared_today() -> bool:
	return daily_cleared.has(today())


## Opens today's daily deal. The numbered deal in progress is kept and comes back after.
func play_daily() -> void:
	var t := today()
	if daily_day == t:
		sheets.close_sheets()
		return
	if daily_day < 0:
		home_game = snapshot()
		home_deal = deal_no
		recorded = true  # the numbered deal is parked, not abandoned
	new_deal(Daily.deal_for(t), t)
	recorded = false


## Next deal: after a daily deal, back to the parked numbered deal if it is unfinished,
## otherwise the numbered deal after it.
func next_deal() -> void:
	if daily_day < 0:
		new_deal(deal_no + 1)
		return
	if not done and moves > 0:
		games_played += 1
	var g := home_game
	home_game = {}
	if not g.is_empty() and _restore(g) and not done:
		daily_day = -1
		recorded = false
		sheets.close_sheets()
		persist()
		render()
		return
	recorded = true
	new_deal(home_deal + 1)


func previous_deal() -> void:
	new_deal(maxi(1, (home_deal if daily_day >= 0 else deal_no) - 1))


func restart_deal() -> void:
	sheets.close_sheets()
	st = R.copy(start_st)
	moves = 0
	undo_stack.clear()
	sel = {}
	hint_move = {}
	_clear_hint_line()
	note = ""
	done = false
	last_seal = 0
	_settle_home()
	persist()
	render()


func _settle_home() -> void:
	st = _settled(st)


## The same position with safe cards sent home (pure; used by hints to predict the table).
func _settled(s: Dictionary) -> Dictionary:
	return R.settle_all(s) if auto_home else s


func stuck() -> bool:
	return not R.won(st) and R.legal_moves(st).is_empty()


func locate(c: int) -> Dictionary:
	for k in R.CELLS:
		if st["cells"][k] == c:
			return {"where": "cell", "i": k, "idx": 0}
	for i in R.COLS:
		var idx: int = (st["cols"][i] as Array).find(c)
		if idx >= 0:
			return {"where": "col", "i": i, "idx": idx}
	return {}


func selected_cards() -> Array:
	if sel.is_empty():
		return []
	if sel["from"] == "cell":
		return [st["cells"][sel["i"]]]
	var col: Array = st["cols"][sel["i"]]
	return col.slice(col.size() - int(sel["n"]))


## Every destination the current selection can legally reach, for the destination marks.
## {to: "cell"|"found"|"col", j}: "found" uses the suit index, and only the first empty cell
## is listed. A cell or foundation move is the single top card, as tap_slot plays it.
func targets() -> Array:
	var out: Array = []
	if not show_targets or done or sel.is_empty():
		return out
	var single := {"from": sel["from"], "i": sel["i"], "n": 1}
	var run := {"from": sel["from"], "i": sel["i"], "n": sel["n"]}
	var card: int = st["cells"][sel["i"]] if sel["from"] == "cell" else (st["cols"][sel["i"]] as Array)[-1]
	var f: Dictionary = single.duplicate()
	f["to"] = "found"
	f["j"] = 0
	if R.can_move(st, f):
		out.append({"to": "found", "j": R.suit(card)})
	for k in R.CELLS:
		if st["cells"][k] != -1:
			continue
		var c: Dictionary = single.duplicate()
		c["to"] = "cell"
		c["j"] = k
		if R.can_move(st, c):
			out.append({"to": "cell", "j": k})
		break  # every empty cell is alike: mark the first one only
	for j in R.COLS:
		var m: Dictionary = run.duplicate()
		m["to"] = "col"
		m["j"] = j
		if R.can_move(st, m):
			out.append({"to": "col", "j": j})
	return out


func _select(loc: Dictionary) -> bool:
	if loc["where"] == "cell":
		sel = {"from": "cell", "i": loc["i"], "n": 1}
		return true
	var col: Array = st["cols"][loc["i"]]
	var n: int = col.size() - int(loc["idx"])
	if n > R.run_len(col):
		return false
	sel = {"from": "col", "i": loc["i"], "n": n}
	return true


func tap_card(c: int) -> void:
	if done:
		return
	var loc := locate(c)
	if loc.is_empty():
		return
	hint_move = {}
	if sel.is_empty():
		if _select(loc):
			if coach_step == 0:
				coach_step = 1
			note = ""
			Feedback.play("tap", self)
		else:
			note = "Only an ordered run moves."
			motion.shake(face(c))
			Feedback.play("error", self)
		render()
		return
	if c in selected_cards() and c == selected_cards()[0]:
		sel = {}
		note = ""
		render()
		return
	if loc["where"] == "col":
		_try({"from": sel["from"], "i": sel["i"], "to": "col", "j": loc["i"], "n": sel["n"]}, c)
	else:
		sel = {}
		if _select(loc):
			Feedback.play("tap", self)
		render()


func tap_slot(kind: String, j: int) -> void:
	if done or sel.is_empty():
		return
	hint_move = {}
	_try({"from": sel["from"], "i": sel["i"], "to": kind, "j": j, "n": sel["n"] if kind != "found" and kind != "cell" else 1}, -1)


func _why_not(m: Dictionary) -> String:
	var cards := selected_cards()
	if m["to"] == "cell":
		return "Free cells hold one card." if int(sel["n"]) > 1 else "That free cell is full."
	if m["to"] == "found":
		return "Aces first, then up in order." if int(sel["n"]) == 1 else "Send one card at a time."
	if m["to"] == "col" and not cards.is_empty():
		var dest: Array = st["cols"][m["j"]]
		if dest.is_empty() or R.can_stack(cards[0], dest[dest.size() - 1]):
			return "Not enough free cells for that run."
	return "One lower, other colour."


func _try(m: Dictionary, shake_card: int) -> void:
	if not R.can_move(st, m):
		note = _why_not(m)
		Feedback.play("error", self)
		if shake_card >= 0:
			motion.shake(face(shake_card))
		render()
		return
	_push_undo()
	st = R.apply(st, m)
	moves += 1
	sel = {}
	note = ""
	if coach_step < COACH.size():
		coach_step = maxi(coach_step, 2 if m["to"] != "found" else 3)
	_settle_home()
	Feedback.play("place", self)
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
		if daily_day >= 0:
			daily_cleared = Daily.mark(daily_cleared, daily_day)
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
	sel = {}
	hint_move = {}
	_clear_hint_line()
	note = ""
	last_seal = 0
	Feedback.play("tap", self)
	persist()
	render()


# ── hint ────────────────────────────────────────────────────────────────────
## Hints the first move of a sure way out (the solver's line). When there is none, it falls
## back to the best one-move guess and says so. The line is reused while the player follows it.
func hint() -> void:
	if done:
		return
	sel = {}
	if R.legal_moves(st).is_empty():
		_clear_hint_line()
		hint_move = {}
		hint_sure = true
		why_text = I18n.t(NO_MOVES_WHY)
		why_none = true
		why_move = {}
		note = "No moves left."
		render()
		return
	var best := HintSearch.cached_move(self)
	if best.is_empty():
		best = HintSearch.solved_move(self)
	if not best.is_empty():
		hint_sure = true
		hint_move = best
		why_text = _why(best)
		why_move = best
		why_none = false
		note = ""
		Feedback.play("tap", self)
		render()
		return
	hint_sure = false
	hint_move = HintSearch.greedy(self)
	why_move = hint_move
	why_none = hint_move.is_empty()
	if hint_move.is_empty():
		why_text = I18n.t(NO_MOVES_WHY)
		note = "No moves left."
	else:
		why_text = _hint_why(hint_move, false)
		note = ""
		Feedback.play("tap", self)
	render()


func _clear_hint_line() -> void:
	hint_line = []
	hint_line_key = ""


func card_name(c: int) -> String:
	var rn: String = I18n.t(R.RANK_WORD[R.rank(c)]) if R.RANK_WORD.has(R.rank(c)) else str(R.rank(c) + 1)
	return I18n.t("%s of %s") % [rn, I18n.t(SUIT_WORD[R.suit(c)])]


## A hint's sentence: the move's reason, with a note when no sure way out is known.
func _hint_why(m: Dictionary, sure: bool) -> String:
	return _why(m) if sure else I18n.t("%s No sure way out found from here; Undo may help.") % _why(m)


func _why(m: Dictionary) -> String:
	var card: int = st["cells"][m["i"]] if m["from"] == "cell" else (st["cols"][m["i"]] as Array)[(st["cols"][m["i"]] as Array).size() - int(m["n"])]
	match m["to"]:
		"found":
			return I18n.t("The %s can go home: it is next in its suit.") % card_name(card)
		"cell":
			return I18n.t("No better move. Park the %s in a free cell.") % card_name(card)
		_:
			var dest: Array = st["cols"][m["j"]]
			if dest.is_empty():
				return I18n.t("The %s fills the empty column, which frees more room.") % card_name(card)
			return I18n.t("The %s fits on the %s: one lower, other colour.") % [card_name(card), card_name(dest[dest.size() - 1])]


# ── render ──────────────────────────────────────────────────────────────────
func status_text() -> String:
	if done:
		return I18n.t("Deal won.")
	if note != "":
		return I18n.t(note)
	if stuck():
		return I18n.t("No moves left. Try Undo.")
	if coach_step < COACH.size():
		return I18n.t(COACH[coach_step])
	if not hint_move.is_empty():
		return I18n.t("Try the lit move.")
	return ""


func render() -> void:
	if not is_inside_tree() or board == null or board.root == null or status == null:
		return
	title_sub.text = I18n.t("Daily deal · %d moves") % moves if daily_day >= 0 else I18n.t("Deal %d · %d moves") % [deal_no, moves]
	status.text = status_text()
	undo_btn.disabled = not can_undo()
	hint_btn.disabled = done
	key_btn.visible = done or stuck()
	key_btn.text = I18n.t("Next deal") if done else I18n.t("Undo")
	_fit_actions()
	key_btn.accessibility_name = key_btn.text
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
	var f := TargetCard.new()
	f.setup(R.RANKS[R.rank(c)], R.SUITS[R.suit(c)], look)
	f.pressed.connect(tap_card.bind(c))
	board.root.add_child(f)
	faces[c] = f
	return f


# ── QA hooks (tools/qa_shot.gd, store capture) ──────────────────────────────
func qa_mode(mode: String) -> void:
	# "win@el" captures a mode in one language (locale review shots).
	var parts := mode.split("@")
	if parts.size() > 1:
		mode = parts[0]
		set_language(parts[1])
		relocalize()
	instant = true
	coach_step = COACH.size()
	match mode:
		"launch", "mid":
			new_deal(5 if mode == "launch" else 9)
			if mode == "mid":
				_qa_play(14)
			hint()
		"stuck":
			new_deal(11982)
		"win", "seal":
			if mode == "seal":  # the win that earns the tenth-deal seal
				games_played = 9
				games_won = 9
			new_deal(3)
			_qa_play(1000)
		"fit":  # a column card held, with its destination marks showing
			new_deal(9)
			_qa_play(10)
			var best_n := 0
			var pick: Dictionary = {}
			for i in R.COLS:
				var col: Array = st["cols"][i]
				if col.is_empty():
					continue
				sel = {"from": "col", "i": i, "n": 1}
				if targets().size() > best_n:
					best_n = targets().size()
					pick = sel
			sel = pick
		"daily", "dailywin", "menu":
			today_override = 16  # 2026-12-17
			daily_cleared = [11, 12, 14]
			new_deal(9)
			_qa_play(6)
			if mode != "menu":
				play_daily()
			if mode == "dailywin":
				_qa_play(1000)
			elif mode == "menu":
				sheets.open_menu()
		"help":
			new_deal(9)
			_qa_play(8)
			hint()
			sheets.open_help()
	instant = false
	render()


## Plays the first n moves of a solver line (tests and store captures use it).
func _qa_play(n: int) -> void:
	var path := R.solve(st, 40000)  # from the current position, after safe cards went home
	for k in mini(n, path.size()):
		_push_undo()
		st = R.apply(st, path[k])
		moves += 1
		if R.won(st):
			_finish()
			break
	sel = {}
	hint_move = {}
	_clear_hint_line()
