extends Control
## TriPeaks Table: flow, state and persistence. Rules live in rules.gd, the peaks, stock
## and pile in board.gd, sheets in sheets.gd. Identity: forest felt, ivory cards, amber lamp.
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
const Advisor = preload("res://scripts/advisor.gd")
const Deals = preload("res://scripts/deals.gd")
const I18n = preload("res://scripts/i18n.gd")
const Explain = preload("res://scripts/explain.gd")
const QaHooks = preload("res://scripts/qa_hooks.gd")
const NamedCard = preload("res://scripts/named_card.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")

## Raise with every store release (the build number): the system review request is made at
## most once per release.
const RELEASE := 2
const REST_S := 2.5

const FELT := Color("#123B2B")
const FELT_DEEP := Color("#0B2A1E")
const SLOT := Color("#1B5240")
const SLOT_EDGE := Color("#8CC4A8")
const ON_FELT := Color("#EEF6EF")
const IVORY := Color("#FBF7EE")
const INK := Color("#1C2230")
const AMBER := Color("#F2B544")
const AMBER_EDGE := Color("#8A5E10")
const CARD_RED := Color("#B3261E")
const CARD_BLUE := Color("#1F5AA6")
const CARD_GREEN := Color("#2E6B3A")
const BACK := Color("#5B2A3F")
const BACK_INK := Color("#F0DDBB")

const SAVE := "user://tripeaks_v1.json"
## A whole deal is at most 51 moves (28 cards and 23 turns), so undo always reaches the start.
const UNDO_DEPTH := 60
const COACH := [
	"Tap an open card one higher or lower.",
	"Nothing fits? Tap the stock.",
	"Clear all three peaks.",
]
const NO_WAY_WHY := "Every line from here ends stuck, so no card is lit."

var deal_no := 1
var st: Dictionary = {}
var start_st: Dictionary = {}
var moves := 0
var hint_move: Dictionary = {}
var hint_wins := false  # the lit move is on a line that clears the table
var hint_asked := false  # the player asked for a hint; the answer may take a few frames
var why_text := ""
var note := ""
var coach_step := 0
var undo_stack: Array = []
var done := false
var reduced_motion := false
var four_colour := false
var instant := false
var games_played := 0
var games_won := 0
var best_moves := 0
var recorded := false
var round_counted := false  # this deal already counts as a finished round for the review pause
var daily_day := -1  # day number while a daily deal is on the table, else -1
var daily_cleared: Array = []  # day numbers of cleared daily deals
var home_deal := 1  # the numbered deal to return to after a daily deal
var home_game: Dictionary = {}  # its position, while a daily deal is on the table
var today_override := -1  # tests and captures set the day
var lang := ""  # the chosen language; "" follows the device
var fly_card := -1  # a card that just left the stock: the board flies it to the pile
var pending: Variant = null
var advisor := Advisor.new()
var review := ReviewBridge.new()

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
	# Every string is translated explicitly (I18n.t), so the scene must not translate it again.
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_load()
	review.load_state()
	I18n.apply(lang)
	_fonts()
	motion.reduced_motion = reduced_motion
	advisor.answered.connect(_on_answer)
	_construct()
	Display.watch(self)
	get_viewport().size_changed.connect(_layout)
	if pending is Dictionary and _restore(pending):
		if stuck():
			_look_back()
	else:
		new_deal(deal_no)
	pending = null
	_layout()


func _process(_delta: float) -> void:
	if advisor.busy:
		advisor.step()


func _construct() -> void:
	board = Board.new(self)
	sheets = Sheets.new(self)
	_build()


func _fonts() -> void:
	f_title = Look.font("res://fonts/Fraunces-Variable.ttf", 700, {}, {"lnum": 1})
	f_num = Look.font("res://fonts/Fraunces-Variable.ttf", 800, {}, {"lnum": 1, "tnum": 1})
	f_ui = Look.font("res://fonts/Nunito-Variable.ttf", 600)
	f_ui_bold = Look.font("res://fonts/Nunito-Variable.ttf", 800)
	if not I18n.attach_fallbacks([f_ui, f_ui_bold, f_title, f_num]):
		push_warning("No readable font for locale %s; showing English" % TranslationServer.get_locale())
		TranslationServer.set_locale("en")
	look = {
		"paper": IVORY, "ink": INK, "red": CARD_RED, "blue": CARD_BLUE, "green": CARD_GREEN,
		"back": BACK, "back_ink": BACK_INK, "edge": Color(0, 0, 0, 0.3), "select": AMBER,
		"font": f_num, "radius": 6, "four_color": four_colour,
	}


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
	four_colour = s.get("four_colour", false) == true
	look["four_color"] = four_colour
	games_played = _int_or(s.get("games_played"), 0, 1000000, 0)
	games_won = _int_or(s.get("games_won"), 0, games_played, 0)
	best_moves = _int_or(s.get("best_moves"), 0, 100000, 0)
	recorded = s.get("recorded", false) == true
	var days: Variant = s.get("daily_cleared", [])
	daily_cleared = []
	if days is Array:
		for d in days:
			if _is_num(d):
				daily_cleared = Deals.mark(daily_cleared, _int_or(d, 0, 1000000, 0))
	home_deal = _int_or(s.get("home_deal"), 1, 999999, deal_no)
	var hg: Variant = s.get("home_game", {})
	home_game = hg if hg is Dictionary else {}
	var l: Variant = s.get("lang", "")
	lang = l if l is String and I18n.is_known(l) else ""
	pending = s.get("game")


func snapshot() -> Dictionary:
	return {"deal": deal_no, "state": st, "moves": moves, "done": done, "undo": undo_stack.duplicate(), "daily": daily_day,
		"counted": round_counted}


func _restore(g: Dictionary) -> bool:
	if not R.valid(g.get("state")) or not _is_num(g.get("deal")) or not _is_num(g.get("moves")):
		return false
	var number := _int_or(g["deal"], 1, 999999, 1)
	var dealt := R.deal(number)
	if not R.same_deal(dealt, R.normalised(g["state"])):
		return false
	deal_no = number
	start_st = dealt
	st = R.normalised(g["state"])
	daily_day = _int_or(g.get("daily"), -1, 1000000, -1)
	if daily_day >= 0 and Deals.daily(daily_day) != deal_no:
		daily_day = -1
	moves = _int_or(g["moves"], 0, 1000000, 0)
	done = g.get("done", false) == true and R.won(st)
	round_counted = g.get("counted", false) == true
	undo_stack.clear()
	var hist: Variant = g.get("undo", [])
	if hist is Array:
		for h in hist:
			if h is Dictionary and R.valid(h.get("state")) and _is_num(h.get("moves")) and R.same_deal(start_st, R.normalised(h["state"])):
				undo_stack.append({"state": R.normalised(h["state"]), "moves": int(h["moves"])})
	_clear_advice()
	why_text = ""
	note = ""
	return true


func persist() -> void:
	save_data({"deal_no": deal_no, "coach": coach_step, "reduced_motion": reduced_motion,
		"four_colour": four_colour, "games_played": games_played,
		"games_won": games_won, "best_moves": best_moves, "recorded": recorded, "game": snapshot(),
		"daily_cleared": daily_cleared, "home_deal": home_deal, "home_game": home_game, "lang": lang})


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
	var j := JSON.new()
	if j.parse(f.get_as_text()) != OK:
		return {}
	var v: Variant = j.data
	if v is Dictionary and v.get("version") == 1 and v.get("state") is Dictionary:
		return v["state"]
	return {}


# ── language ────────────────────────────────────────────────────────────────
## Switches the game's language ("" follows the device), saves it and rebuilds the screen in
## place. The deal, the undo history and the settings stay as they are.
func set_language(code: String) -> void:
	lang = code if I18n.is_known(code) else ""
	persist()
	I18n.apply(lang)
	# Lines already on screen were written in the old language.
	_clear_advice()
	note = ""
	why_text = ""
	var gone: Array[Node] = []
	for c in get_children():
		if c.name != "FeedbackAudio":
			gone.append(c)
	# The kit binds viewport signals to controls it is given; drop the ones about to go.
	var resized := get_viewport().size_changed
	for conn in resized.get_connections():
		var cb: Callable = conn["callable"]
		for arg in cb.get_bound_arguments():
			if arg is Node and gone.any(func(n: Node) -> bool: return n == arg or n.is_ancestor_of(arg)):
				resized.disconnect(cb)
				break
	for n in gone:
		remove_child(n)
		n.queue_free()
	faces.clear()
	_fonts()
	_construct()
	Display.apply(self)
	if stuck():
		_look_back()
	_layout()


# ── build ───────────────────────────────────────────────────────────────────
func _ghost(text: String, a11y: String, w: float) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = a11y
	b.custom_minimum_size = Vector2(w, 48)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Look.dress(b, {"normal": Look.box(Color(0, 0, 0, 0), 24, ON_FELT.darkened(0.25), 2),
		"hover": Look.box(SLOT, 24, ON_FELT, 2), "pressed": Look.box(AMBER, 24, AMBER_EDGE, 2),
		"disabled": Look.box(Color(0, 0, 0, 0), 24, ON_FELT.darkened(0.6), 2),
		"focus": Look.focus_ring(AMBER, 24), "ink": ON_FELT, "ink_disabled": ON_FELT.darkened(0.45)}, f_ui_bold, 18)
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
	row.layout_direction = I18n.direction()
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", -2)
	row.add_child(titles)
	var title := Look.label(titles, I18n.t("TriPeaks Table"), f_title, 26, ON_FELT)
	title.accessibility_name = title.text
	title_sub = Look.label(titles, "", f_ui, 16, ON_FELT.darkened(0.1))
	title_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # a long language wraps, it is never cut
	help_btn = _ghost("?", I18n.t("Help"), 48)
	help_btn.add_theme_font_override("font", f_title)
	help_btn.add_theme_font_size_override("font_size", 24)
	help_btn.pressed.connect(func() -> void:
		motion.press(help_btn)
		sheets.open_help())
	row.add_child(help_btn)
	menu_btn = _ghost("", I18n.t("Open menu"), 48)
	menu_btn.add_child(Board.MenuLines.new())
	menu_btn.pressed.connect(func() -> void:
		motion.press(menu_btn)
		sheets.open_menu())
	row.add_child(menu_btn)
	board.root = Control.new()
	board.root.layout_direction = Control.LAYOUT_DIRECTION_LTR  # the table never mirrors
	board.root.custom_minimum_size = Vector2(0, 360)
	board.root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(board.root)
	board.build_slots()
	board.root.resized.connect(board.snap_place)
	status = Look.label(page, "", f_ui_bold, 18, ON_FELT, HORIZONTAL_ALIGNMENT_CENTER)
	status.custom_minimum_size.y = 30
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var actions := HFlowContainer.new()  # with long words Next deal takes a line of its own
	actions.layout_direction = I18n.direction()
	actions.custom_minimum_size.y = 60  # the row keeps its height when Next deal appears
	actions.add_theme_constant_override("h_separation", 8)
	actions.add_theme_constant_override("v_separation", 8)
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
	key_btn.custom_minimum_size = Vector2(140, 56)
	key_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	key_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # takes a second line, never a wider row
	_dress_key(true)
	key_btn.pressed.connect(func() -> void:
		motion.press(key_btn)
		_on_key())
	actions.add_child(key_btn)
	scroll.resized.connect(_fit_page)
	fx_layer = _layer()
	fx_layer.z_index = 90
	sheet_layer = _layer()
	sheet_layer.layout_direction = I18n.direction()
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
		next_deal()


# ── flow ────────────────────────────────────────────────────────────────────
## Deals number n. day is the day number of a daily deal, or -1 for a numbered one.
func new_deal(n: int, day: int = -1) -> void:
	sheets.close_sheets()
	if not done and moves > 0 and not recorded:
		games_played += 1
	deal_no = clampi(n, 1, 999999)
	daily_day = day
	if day < 0:
		home_deal = deal_no
		home_game = {}
	start_st = R.deal(deal_no)
	_reset_to(start_st)
	recorded = false
	round_counted = false
	persist()
	render()


## The next numbered deal. After a daily deal, the numbered deal left on the table comes back.
func next_deal() -> void:
	if daily_day < 0:
		new_deal(Deals.next_after(deal_no))
		return
	if not done and moves > 0 and not recorded:
		games_played += 1
	recorded = true  # the daily deal is counted; do not count it again below
	var g := home_game
	home_game = {}
	if not g.is_empty() and _restore(g) and not done:
		daily_day = -1
		home_deal = deal_no
		recorded = g.get("recorded", false) == true
		sheets.close_sheets()
		if stuck():
			_look_back()
		persist()
		render()
		return
	new_deal(Deals.next_after(home_deal))


func previous_deal() -> void:
	if has_previous():
		new_deal(Deals.previous_before(deal_no))


func has_previous() -> bool:
	return daily_day < 0 and Deals.previous_before(deal_no) < deal_no


func today() -> int:
	if today_override >= 0:
		return today_override
	var d := Time.get_date_dict_from_system()
	return maxi(0, Deals.day_index(int(d["year"]), int(d["month"]), int(d["day"])))


func daily_cleared_today() -> bool:
	return daily_cleared.has(today())


## Deals today's daily deal. The numbered deal on the table is kept and comes back after it.
func play_daily() -> void:
	var day := today()
	if daily_day == day and not done:
		sheets.close_sheets()
		return
	if daily_day < 0:
		home_deal = deal_no
		var parked := {} if done else snapshot()
		parked["recorded"] = recorded
		recorded = true  # set aside, not given up
		new_deal(Deals.daily(day), day)
		home_game = {} if parked.size() == 1 else parked
	else:
		new_deal(Deals.daily(day), day)
	recorded = daily_cleared.has(day)  # playing a cleared day again does not count twice
	persist()


func restart_deal() -> void:
	sheets.close_sheets()
	_reset_to(start_st)
	persist()
	render()


func _reset_to(s: Dictionary) -> void:
	st = R.copy(s)
	moves = 0
	undo_stack.clear()
	_clear_advice()
	why_text = ""
	note = ""
	done = false
	fly_card = -1


func stuck() -> bool:
	return R.stuck(st)


## Position of card c on the peaks, or -1 if it is not there.
func locate(c: int) -> int:
	return (st["tab"] as Array).find(c)


func tap_card(c: int) -> void:
	if done:
		return
	var i := locate(c)
	if i < 0:
		return
	if not R.exposed(st, i):
		note = I18n.t("Clear the cards on top first.")
		motion.shake(face(c))
		Feedback.play("error", self)
		render()
		return
	if not R.can_play(st, i):
		note = I18n.t("It needs to be one higher or lower.")
		motion.shake(face(c))
		Feedback.play("error", self)
		render()
		return
	_clear_advice()  # only now: a tap that does nothing must not take Go back away
	_push_undo()
	st = R.apply(st, {"t": "play", "i": i})
	moves += 1
	note = ""
	if coach_step == 0 or coach_step == 2:
		coach_step += 1
	Feedback.play("place", self)
	_after_move()


func tap_stock() -> void:
	if done:
		return
	if not R.can_draw(st):
		note = I18n.t("The stock is empty.")
		Feedback.play("error", self)
		render()
		return
	_clear_advice()
	_push_undo()
	st = R.apply(st, {"t": "draw"})
	moves += 1
	note = ""
	fly_card = R.top(st)
	if coach_step < 2:
		coach_step = 2
	Feedback.play("tap", self)
	_after_move()


func _after_move() -> void:
	if R.won(st):
		_finish()
	elif stuck():
		_look_back()
		_round_over()
	persist()
	render()


func _finish() -> void:
	done = true
	if not recorded:
		recorded = true
		games_played += 1
		games_won += 1
		if best_moves == 0 or moves < best_moves:
			best_moves = moves
		if daily_day >= 0:
			daily_cleared = Deals.mark(daily_cleared, daily_day)
	coach_step = COACH.size()
	persist()
	render.call_deferred()
	sheets.show_win.call_deferred()
	_round_over()


## A deal that was cleared or got stuck is a finished round, whatever the result. The pause
## after it is the one place where the system review request may appear; the bridge decides,
## and without the native plugin it does nothing.
func _round_over() -> void:
	if round_counted:
		return
	round_counted = true
	review.record_completion(maxi(games_played, review.completions() + 1))
	if not instant and is_inside_tree():
		get_tree().create_timer(REST_S).timeout.connect(at_rest)


func at_rest() -> void:
	review.maybe_request_review(RELEASE, (done or stuck()) and not advisor.busy)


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
	_clear_advice()
	note = ""
	fly_card = -1
	Feedback.play("tap", self)
	persist()
	render()


# ── hint ────────────────────────────────────────────────────────────────────
## Takes back every answer given about the last position.
func _clear_advice() -> void:
	advisor.clear()
	hint_move = {}
	hint_wins = false
	hint_asked = false


## Lights the first move of a line that clears the table. When no such line is left, it says so
## and offers the way back to the last position that could still be won.
func hint() -> void:
	if done:
		return
	_clear_advice()
	note = ""
	hint_asked = true
	Feedback.play("tap", self)
	advisor.ask(start_st, st, undo_stack, instant)
	render()


## The table is stuck: finds the last position that could still be won.
func _look_back() -> void:
	_clear_advice()
	advisor.ask(start_st, st, undo_stack, instant)


func _on_answer() -> void:
	if hint_asked:
		hint_asked = false
		if not advisor.lost:
			hint_wins = true
			_light(advisor.line[0])
		elif advisor.back_to >= 0:
			why_text = I18n.t(NO_WAY_WHY)
		else:
			_light_best_guess()
	render()


func _light(m: Dictionary) -> void:
	hint_move = m
	why_text = Explain.why(st, m, hint_wins)


## Only for a game saved by 1.0.0: its deal may have no winning line, or its shorter undo
## history may not reach back to one.
func _light_best_guess() -> void:
	var i := R.best_play(st)
	if i < 0 and not R.can_draw(st):
		why_text = I18n.t("No plays left. Undo, or deal again.")
		return
	_light({"t": "play", "i": i} if i >= 0 else {"t": "draw"})
	why_text += " " + I18n.t("No way to win is left from here.")


## How many moves Go back takes back, or 0 when there is nothing to go back to.
func back_moves() -> int:
	return 0 if done or advisor.busy or advisor.back_to < 0 else undo_stack.size() - advisor.back_to


## Returns to the last position that can still be won and lights the move that keeps it so.
func go_back() -> void:
	if back_moves() == 0:
		return
	var h: Dictionary = undo_stack[advisor.back_to]
	var next: Dictionary = advisor.line[0]
	undo_stack = undo_stack.slice(0, advisor.back_to)
	st = h["state"]
	moves = int(h["moves"])
	_clear_advice()
	fly_card = -1
	hint_wins = true
	_light(next)
	note = I18n.t("From here it can be won.")
	Feedback.play("place", self)
	persist()
	render()


func card_name(c: int) -> String:
	return Explain.card_name(c)


# ── render ──────────────────────────────────────────────────────────────────
func status_text() -> String:
	if done:
		return I18n.t("Deal cleared.")
	if note != "":
		return note
	if advisor.busy:
		return I18n.t("Looking for a way to win.")
	if stuck():
		return I18n.t("Stuck, but this deal can be won.") if back_moves() > 0 else I18n.t("No plays left. Undo, or deal again.")
	if back_moves() > 0:
		return I18n.t("No way to win is left from here.")
	if not hint_move.is_empty():
		return I18n.t("Try the stock.") if hint_move["t"] == "draw" else I18n.t("Try the lit card.")
	if coach_step < COACH.size():
		return I18n.t(COACH[coach_step])
	return ""


func render() -> void:
	if not is_inside_tree() or board == null or board.root == null or status == null:
		return
	var left := R.TAB - R.cleared(st)
	title_sub.text = I18n.t("Daily deal · %d left · %d moves") % [left, moves] if daily_day >= 0 \
		else I18n.t("Deal %d · %d left · %d moves") % [deal_no, left, moves]
	status.text = status_text()
	undo_btn.disabled = not can_undo()
	hint_btn.disabled = done
	key_btn.visible = done or stuck()
	key_btn.text = I18n.t("Next deal")
	key_btn.accessibility_name = key_btn.text
	_dress_key(back_moves() == 0)
	board.place_all()


## Next deal leads, unless Go back is on the table: then that is the button to notice.
func _dress_key(leads: bool) -> void:
	Look.dress(key_btn, {"normal": Look.key(AMBER, 14, AMBER_EDGE, 4), "hover": Look.key(AMBER.lightened(0.08), 14, AMBER_EDGE, 4),
		"pressed": Look.box(AMBER, 14, AMBER_EDGE, 1), "focus": Look.focus_ring(ON_FELT, 14), "ink": INK} if leads else {
		"normal": Look.box(SLOT, 14, SLOT_EDGE, 2), "hover": Look.box(SLOT.lightened(0.06), 14, ON_FELT, 2),
		"pressed": Look.box(FELT_DEEP, 14, SLOT_EDGE, 2), "focus": Look.focus_ring(AMBER, 14), "ink": ON_FELT}, f_ui_bold, 18)


func face(c: int) -> CardFace:
	if faces.has(c):
		return faces[c]
	var f := NamedCard.new()
	f.setup(R.RANKS[R.rank(c)], R.SUITS[R.suit(c)], look)
	f.card_text = card_name(c)
	f.pressed.connect(tap_card.bind(c))
	board.root.add_child(f)
	faces[c] = f
	return f


# ── QA hooks (tools/qa_shot.gd, store capture) ──────────────────────────────
func qa_mode(mode: String) -> void:
	QaHooks.run(self, mode)
