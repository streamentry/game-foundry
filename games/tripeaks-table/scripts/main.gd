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
const UNDO_DEPTH := 120
const HINT_NODES := 12000
const COACH := [
	"Tap an open card one higher or lower.",
	"Nothing fits? Tap the stock.",
	"Clear all three peaks.",
]
const SUIT_WORD := ["clubs", "diamonds", "hearts", "spades"]

var deal_no := 1
var st: Dictionary = {}
var start_st: Dictionary = {}
var moves := 0
var hint_move: Dictionary = {}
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
var fly_card := -1  # a card that just left the stock: the board flies it to the pile
var pending: Variant = null
var _hint_cache := {}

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
	motion.reduced_motion = reduced_motion
	board = Board.new(self)
	sheets = Sheets.new(self)
	_build()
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
	pending = s.get("game")


func snapshot() -> Dictionary:
	var hist: Array = []
	for h in undo_stack.slice(maxi(0, undo_stack.size() - 40)):
		hist.append(h)
	return {"deal": deal_no, "state": st, "moves": moves, "done": done, "undo": hist}


func _restore(g: Dictionary) -> bool:
	if not R.valid(g.get("state")) or not _is_num(g.get("deal")) or not _is_num(g.get("moves")):
		return false
	deal_no = _int_or(g["deal"], 1, 999999, 1)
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
	hint_move = {}
	why_text = ""
	note = ""
	return true


func persist() -> void:
	save_data({"deal_no": deal_no, "coach": coach_step, "reduced_motion": reduced_motion,
		"four_colour": four_colour, "games_played": games_played,
		"games_won": games_won, "best_moves": best_moves, "recorded": recorded, "game": snapshot()})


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
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", -2)
	row.add_child(titles)
	var title := Look.label(titles, "TriPeaks Table", f_title, 28, ON_FELT)
	title.accessibility_name = "TriPeaks Table"
	title_sub = Look.label(titles, "", f_ui, 16, ON_FELT.darkened(0.1))
	title_sub.clip_text = true
	help_btn = _ghost("?", "Help", 48)
	help_btn.add_theme_font_override("font", f_title)
	help_btn.add_theme_font_size_override("font_size", 24)
	help_btn.pressed.connect(func() -> void:
		motion.press(help_btn)
		sheets.open_help())
	row.add_child(help_btn)
	menu_btn = _ghost("Menu", "Open menu", 78)
	menu_btn.pressed.connect(func() -> void:
		motion.press(menu_btn)
		sheets.open_menu())
	row.add_child(menu_btn)
	board.root = Control.new()
	board.root.custom_minimum_size = Vector2(0, 360)
	board.root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(board.root)
	board.build_slots()
	board.root.resized.connect(board.snap_place)
	status = Look.label(page, "", f_ui_bold, 18, ON_FELT, HORIZONTAL_ALIGNMENT_CENTER)
	status.custom_minimum_size.y = 30
	status.accessibility_name = "Status"
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	page.add_child(actions)
	undo_btn = _ghost("Undo", "Undo", 84)
	undo_btn.pressed.connect(func() -> void:
		motion.press(undo_btn)
		undo())
	actions.add_child(undo_btn)
	hint_btn = _ghost("Hint", "Hint", 84)
	hint_btn.pressed.connect(func() -> void:
		motion.press(hint_btn)
		hint())
	actions.add_child(hint_btn)
	key_btn = Button.new()
	key_btn.custom_minimum_size = Vector2(0, 52)
	key_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Look.dress(key_btn, {"normal": Look.key(AMBER, 14, AMBER_EDGE, 4), "hover": Look.key(AMBER.lightened(0.08), 14, AMBER_EDGE, 4),
		"pressed": Look.box(AMBER_EDGE, 14, AMBER_EDGE, 1), "disabled": Look.box(SLOT, 14, SLOT, 1),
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
		new_deal(deal_no + 1)


# ── flow ────────────────────────────────────────────────────────────────────
func new_deal(n: int) -> void:
	sheets.close_sheets()
	if not done and moves > 0 and not recorded:
		games_played += 1
	deal_no = clampi(n, 1, 999999)
	start_st = R.deal(deal_no)
	_reset_to(start_st)
	recorded = false
	persist()
	render()


func restart_deal() -> void:
	sheets.close_sheets()
	_reset_to(start_st)
	persist()
	render()


func _reset_to(s: Dictionary) -> void:
	st = R.copy(s)
	moves = 0
	undo_stack.clear()
	hint_move = {}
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
	hint_move = {}
	if not R.exposed(st, i):
		note = "Clear the cards on top first."
		motion.shake(face(c))
		Feedback.play("error", self)
		render()
		return
	if not R.can_play(st, i):
		note = "It needs to be one higher or lower."
		motion.shake(face(c))
		Feedback.play("error", self)
		render()
		return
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
	hint_move = {}
	if not R.can_draw(st):
		note = "The stock is empty."
		Feedback.play("error", self)
		render()
		return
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
	hint_move = {}
	note = ""
	fly_card = -1
	Feedback.play("tap", self)
	persist()
	render()


# ── hint ────────────────────────────────────────────────────────────────────
## The hint: the first move of a line that clears the table when the search finds one,
## otherwise the open card that uncovers the most, otherwise the stock.
func hint() -> void:
	if done:
		return
	var m := _pick_hint()
	if m.is_empty():
		hint_move = {}
		why_text = "No plays are left. Undo, or start the deal again."
		note = "No plays left."
		render()
		return
	hint_move = m
	why_text = _why(m)
	note = ""
	Feedback.play("tap", self)
	render()


func _pick_hint() -> Dictionary:
	var k := R.key(st)
	if _hint_cache.has(k):
		return _hint_cache[k]
	var m: Dictionary = {}
	var path := R.solve(st, HINT_NODES)
	if not path.is_empty():
		m = path[0]
		m["wins"] = true
	else:
		var i := R.best_play(st)
		if i >= 0:
			m = {"t": "play", "i": i}
		elif R.can_draw(st):
			m = {"t": "draw"}
	if _hint_cache.size() > 200:
		_hint_cache.clear()
	_hint_cache[k] = m
	return m


func card_name(c: int) -> String:
	var rn: String = R.RANK_WORD[R.rank(c)] if R.RANK_WORD.has(R.rank(c)) else str(R.rank(c) + 1)
	return "%s of %s" % [rn, SUIT_WORD[R.suit(c)]]


func _why(m: Dictionary) -> String:
	if m["t"] == "draw":
		if R.best_play(st) >= 0:
			return "No play from here clears the table, so turn the stock first."
		return "Nothing open fits the pile card, so turn the next card from the stock."
	var i: int = m["i"]
	var card: int = st["tab"][i]
	var n := R.uncovers(st, i)
	var s := "The %s is next to the %s" % [card_name(card), card_name(R.top(st))]
	if n == 1:
		return s + " and turns one card face up."
	if n > 1:
		return s + " and turns %d cards face up." % n
	return s + " and keeps the pile going."


# ── render ──────────────────────────────────────────────────────────────────
func status_text() -> String:
	if done:
		return "Deal cleared."
	if note != "":
		return note
	if stuck():
		return "No plays left. Undo, or deal again."
	if not hint_move.is_empty():
		return "Try the stock." if hint_move["t"] == "draw" else "Try the lit card."
	if coach_step < COACH.size():
		return COACH[coach_step]
	return ""


func render() -> void:
	if not is_inside_tree() or board == null or board.root == null or status == null:
		return
	title_sub.text = "Deal %d · %d left · %d moves" % [deal_no, R.TAB - R.cleared(st), moves]
	status.text = status_text()
	undo_btn.disabled = not can_undo()
	hint_btn.disabled = done
	key_btn.visible = done or stuck()
	key_btn.text = "Next deal"
	key_btn.accessibility_name = key_btn.text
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


# ── QA hooks (tools/qa_shot.gd, store capture) ──────────────────────────────
func qa_mode(mode: String) -> void:
	instant = true
	coach_step = COACH.size()
	match mode:
		"launch", "mid":
			new_deal(5 if mode == "launch" else 9)
			if mode == "mid":
				_qa_play(R.solve(start_st, 60000), 17)
			hint()
		"stuck":
			new_deal(1)
			_qa_play(R.autoplay(start_st), 1000)
		"win":
			new_deal(3)
			_qa_play(R.solve(start_st, 60000), 1000)
		"help":
			new_deal(9)
			_qa_play(R.solve(start_st, 60000), 12)
			hint()
			sheets.open_help()
	instant = false
	render()


## Plays the first n moves of a line (tests and store captures use it).
func _qa_play(path: Array, n: int) -> void:
	for k in mini(n, path.size()):
		_push_undo()
		st = R.apply(st, path[k])
		moves += 1
		if R.won(st):
			_finish()
			break
	hint_move = {}
