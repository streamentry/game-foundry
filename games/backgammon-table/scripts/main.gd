extends Control
## Backgammon Table: flow, state and persistence. Rules live in rules.gd, the computer in
## ai.gd, the board in board.gd, the drawn pieces in pieces.gd, sheets in sheets.gd.
## Identity: walnut board, bone and ebony checkers, teal and rust points. See ../DESIGN.md.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Look = preload("res://scripts/kit/skin.gd")
const DieFace = preload("res://scripts/kit/die_face.gd")
const Board = preload("res://scripts/board.gd")
const Sheets = preload("res://scripts/sheets.gd")

const WALNUT := Color("#4A2E1F")
const WALNUT_DEEP := Color("#2B1A11")
const BAR_WOOD := Color("#5A3826")
const TRAY_WOOD := Color("#3D2619")
const ON_WALNUT := Color("#F3E9D6")
const BONE := Color("#EADFC8")
const BONE_EDGE := Color("#8E7B5C")
const EBONY := Color("#1D1109")
const RING := Color("#E9DCC3")
const TEAL := Color("#2F7F86")
const RUST := Color("#C25A32")
const GOLD := Color("#E3B04B")
const GOLD_EDGE := Color("#7C5A14")
const INK := Color("#2A1A12")
const SLOT_EDGE := Color("#C9A98E")

const SAVE := "user://backgammon_v1.json"
const COACH := [
	"Tap one of your checkers.",
	"Tap a lit point to move it.",
	"Use both dice. Head for home.",
]
const AI_FIRST_DELAY := 0.9
const AI_STEP_DELAY := 0.55
const COMMIT_DELAY := 0.9
const PASS_DELAY := 1.4
const MAX_WIDTH := 560.0

var game_no := 1
var scores: Array = [0, 0]
var st: Dictionary = {}
var sel_from := -1
var die_sel := 0
var hint_from := -1
var hint_dest := -1
var why_text := ""
var note := ""
var coach_step := 0
var undo_stack: Array = []
var busy := false
var reduced_motion := false
var level := 1
var auto_move := true
var gammon_double := false
var instant := false
var games_played := 0
var games_won := 0
var pending: Variant = null
var dest: Dictionary = {}
var movable: Dictionary = {}
var legal_cache: Array = []
var auto_block := false
var token := 0
var ai_plan: Array = []
var ai_hits := 0
var last_rolls := -1
var last_cpu_steps: Array = []   # the computer's last turn in board pips; not saved
const TRAIL_BAR := -1            # trail origin for a checker the computer entered from its bar

var f_title: Font
var f_num: Font
var f_ui: Font
var f_ui_bold: Font
var look: Dictionary = {}
var look_you: Dictionary = {}
var look_cpu: Dictionary = {}
var motion := Motion.new()
var board: Board
var sheets: Sheets
var scroll: ScrollContainer
var margin: MarginContainer
var page: VBoxContainer
var fx_layer: Control
var sheet_layer: Control
var title_sub: Label = null
var status: Label
var help_btn: Button
var menu_btn: Button
var undo_btn: Button
var hint_btn: Button
var dice_box: Control
var dice: Array = []
var _legal_key := ""


func _ready() -> void:
	motion.owner = self
	instant = DisplayServer.get_name() == "headless"
	AI.budget_ms = 40 if instant else 450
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
		start_game(game_no)
		pending = null
		_layout()
		return
	pending = null
	_layout()
	_resume_flow()


func _fonts() -> void:
	f_title = Look.font("res://fonts/Alegreya-Variable.ttf", 700)
	f_num = Look.font("res://fonts/Alegreya-Variable.ttf", 700, {}, {"lnum": 1, "tnum": 1})
	f_ui = Look.font("res://fonts/AtkinsonHyperlegible-Regular.ttf", 400)
	f_ui_bold = Look.font("res://fonts/AtkinsonHyperlegible-Bold.ttf", 700)
	look = {
		"bone": BONE, "bone_edge": BONE_EDGE, "ebony": EBONY, "ring": RING, "teal": TEAL, "rust": RUST,
		"gold": GOLD, "ink": INK, "bar": BAR_WOOD, "deep": WALNUT_DEEP, "tray": TRAY_WOOD, "tray_edge": Color(GOLD, 0.5), "on_deep": ON_WALNUT,
		"focus": Color("#FFF3C9"), "font": f_num, "help_ink": INK,
	}
	look_you = {"face": BONE, "pip": EBONY, "edge": BONE_EDGE, "held_ring": GOLD, "radius": 9}
	look_cpu = {"face": EBONY, "pip": BONE, "edge": RING, "held_ring": GOLD, "radius": 9}


# ── persistence ─────────────────────────────────────────────────────────────
func _is_num(v: Variant) -> bool:
	return (v is int or v is float) and not is_nan(float(v)) and not is_inf(float(v))


func _int_or(v: Variant, lo: int, hi: int, fallback: int) -> int:
	return clampi(int(v), lo, hi) if _is_num(v) else fallback


func _load() -> void:
	var s := read_data()
	game_no = _int_or(s.get("game_no"), 1, 999999, 1)
	var sc: Variant = s.get("scores")
	scores = [0, 0]
	if sc is Array and sc.size() == 2:
		scores = [_int_or(sc[0], 0, 99999, 0), _int_or(sc[1], 0, 99999, 0)]
	var c: Variant = s.get("coach", 0 if s.is_empty() else COACH.size())
	coach_step = clampi(int(c), 0, COACH.size()) if _is_num(c) else COACH.size()
	reduced_motion = s.get("reduced_motion", false) == true
	level = _int_or(s.get("level"), 0, 2, 1)
	auto_move = s.get("auto_move", true) != false
	gammon_double = s.get("gammon_double", false) == true
	games_played = _int_or(s.get("games_played"), 0, 1000000, 0)
	games_won = _int_or(s.get("games_won"), 0, games_played, 0)
	pending = s.get("game")


func snapshot() -> Dictionary:
	return {"state": st, "undo": undo_stack}


func _restore(g: Dictionary) -> bool:
	if not R.valid(g.get("state")):
		return false
	st = R.normalised(g["state"])
	game_no = int(st["number"]) if int(st["number"]) >= 1 else game_no
	undo_stack.clear()
	var hist: Variant = g.get("undo", [])
	if hist is Array:
		for h in hist:
			if R.valid(h):
				undo_stack.append(R.normalised(h))
	if st["turn"] != 0 or st["phase"] != "move":
		undo_stack.clear()
	_clear_marks()
	note = ""
	why_text = ""
	return true


func persist() -> void:
	save_data({"game_no": game_no, "scores": scores, "coach": coach_step, "reduced_motion": reduced_motion,
		"level": level, "auto_move": auto_move, "gammon_double": gammon_double,
		"games_played": games_played, "games_won": games_won, "game": snapshot()})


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
	b.custom_minimum_size = Vector2(w, 44)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var pad := Vector4(8, 4, 8, 4)
	var none := Color(0, 0, 0, 0)
	Look.dress(b, {"normal": Look.box(none, 22, ON_WALNUT.darkened(0.25), 2, none, 0, Vector2.ZERO, pad),
		"hover": Look.box(BAR_WOOD, 22, ON_WALNUT, 2, none, 0, Vector2.ZERO, pad),
		"pressed": Look.box(GOLD, 22, GOLD_EDGE, 2, none, 0, Vector2.ZERO, pad),
		"disabled": Look.box(none, 22, ON_WALNUT.darkened(0.6), 2, none, 0, Vector2.ZERO, pad),
		"focus": Look.focus_ring(GOLD, 22), "ink": ON_WALNUT, "ink_disabled": ON_WALNUT.darkened(0.45)}, f_ui_bold, 18)
	return b


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = WALNUT
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	Look.texture_layer(self, Look.grain(WALNUT_DEEP, 0.16, 128, 41))
	scroll = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	margin = MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 4)
	margin.add_theme_constant_override("margin_bottom", 4)
	scroll.add_child(margin)
	page = VBoxContainer.new()
	page.add_theme_constant_override("separation", 3)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(page)
	SafeArea.attach(scroll)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	var title := Look.label(row, "Backgammon Table", f_title, 24, ON_WALNUT, HORIZONTAL_ALIGNMENT_LEFT, true)
	title.accessibility_name = "Backgammon Table"
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	help_btn = _ghost("?", "Help", 44)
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
	board.root.custom_minimum_size = Vector2(0, 12.0 * Board.MIN_ROW)
	board.root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(board.root)
	board.build()
	board.root.resized.connect(board.place_all)
	status = Look.label(page, "", f_ui_bold, 18, ON_WALNUT, HORIZONTAL_ALIGNMENT_CENTER, true)
	status.custom_minimum_size.y = 24
	status.accessibility_name = "Status"
	var actions := HFlowContainer.new()
	actions.add_theme_constant_override("h_separation", 8)
	actions.add_theme_constant_override("v_separation", 6)
	actions.alignment = FlowContainer.ALIGNMENT_CENTER
	page.add_child(actions)
	dice_box = Control.new()
	dice_box.custom_minimum_size = Vector2(4 * 44 + 3 * 2, 48)
	dice_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	actions.add_child(dice_box)
	for i in 4:
		var d := DieFace.new()
		d.setup(1, look_you)
		d.name = "Die%d" % (i + 1)
		d.custom_minimum_size = Vector2(44, 44)
		d.size = Vector2(44, 44)
		d.position = Vector2(i * 46, 2)
		d.visible = false
		d.pressed.connect(tap_die.bind(i))
		dice_box.add_child(d)
		dice.append(d)
	undo_btn = _ghost("Undo", "Undo", 72)
	undo_btn.pressed.connect(func() -> void:
		motion.press(undo_btn)
		undo())
	actions.add_child(undo_btn)
	hint_btn = _ghost("Hint", "Hint", 72)
	hint_btn.pressed.connect(func() -> void:
		motion.press(hint_btn)
		hint())
	actions.add_child(hint_btn)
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
	var side := maxf(8.0, (scroll.size.x - MAX_WIDTH) / 2.0)
	margin.add_theme_constant_override("margin_left", int(side))
	margin.add_theme_constant_override("margin_right", int(side))
	var big: bool = scroll.size.x >= 400.0
	for d in dice:
		(d as Control).custom_minimum_size = Vector2(52, 52) if big else Vector2(44, 44)
		(d as Control).size = (d as Control).custom_minimum_size
		(d as Control).position = Vector2(dice.find(d) * (54 if big else 46), 0 if big else 2)
	dice_box.custom_minimum_size = Vector2(4 * 52 + 3 * 2, 52) if big else Vector2(4 * 44 + 3 * 2, 48)


func _clear_marks() -> void:
	sel_from = -1
	die_sel = 0
	hint_from = -1
	hint_dest = -1


func _later(seconds: float, cb: Callable) -> void:
	if instant or not is_inside_tree():
		cb.call()
	else:
		get_tree().create_timer(seconds).timeout.connect(cb)


# ── flow ────────────────────────────────────────────────────────────────────
func start_game(n: int) -> void:
	sheets.close_sheets()
	game_no = clampi(n, 1, 999999)
	token += 1
	st = R.new_game(game_no)
	undo_stack.clear()
	_clear_marks()
	last_cpu_steps = []
	why_text = ""
	note = ""
	busy = false
	auto_block = false
	persist()
	render()
	if st["turn"] == 0 and not instant:
		note = "You play first."
	_resume_flow()


func new_game() -> void:
	start_game(game_no + 1)


func _resume_flow() -> void:
	match str(st["phase"]):
		"over":
			sheets.show_game_end.call_deferred()
		"roll":
			_begin_turn()
		_:
			if st["turn"] == 1:
				_ai_turn()
			else:
				_human_check()


func my_turn() -> bool:
	return not busy and st["turn"] == 0 and st["phase"] == "move"


func can_undo() -> bool:
	return my_turn() and not undo_stack.is_empty()


func _begin_turn() -> void:
	st = R.roll(st)
	_clear_marks()
	persist()
	render()
	if st["turn"] == 1:
		_ai_turn()
	else:
		_human_check()


## After a roll or a step of yours: pass, move for you, or wait for a tap.
func _human_check() -> void:
	if st["phase"] != "move" or st["turn"] != 0:
		return
	_legal_key = ""
	_refresh_legal()
	if legal_cache.is_empty():
		var had_dice: bool = not (st["left"] as Array).is_empty()
		note = "No legal move. Turn passes." if had_dice else ""
		render()
		token += 1
		var t := token
		_later(PASS_DELAY if had_dice else COMMIT_DELAY, func() -> void:
			if t == token:
				_commit())
		return
	if auto_move and not auto_block and legal_cache.size() == 1:
		token += 1
		var t2 := token
		_later(0.55, func() -> void:
			if t2 == token and my_turn() and legal_cache.size() == 1:
				note = "Only one move, played for you."
				_do_step(legal_cache[0], false))
	elif int((st["b"][0] as Array)[R.BAR]) > 0 and sel_from < 0:
		sel_from = R.BAR
		coach_step = maxi(coach_step, 1)
	render()


## Ends the turn that is in progress and rolls for the other side.
func _commit(msg: String = "") -> void:
	if st["phase"] != "move":
		return
	st = R.end_turn(st)
	undo_stack.clear()
	_clear_marks()
	auto_block = false
	coach_step = COACH.size()
	note = msg
	_begin_turn()


func _push_undo() -> void:
	undo_stack.append(R.copy(st))


func undo() -> void:
	if not can_undo():
		return
	token += 1
	st = undo_stack.pop_back()
	_clear_marks()
	note = ""
	auto_block = true
	Feedback.play("tap", self)
	persist()
	_legal_key = ""
	render()
	_human_check()


func _refuse(message: String, cell_pip: int = -1) -> void:
	note = message
	Feedback.play("error", self)
	if cell_pip >= 0 and board != null:
		var c := board.cell_for(cell_pip)
		if c != null:
			motion.shake(c)
	render()


func _my_count(pip: int) -> int:
	return int((st["b"][0] as Array)[pip])


func _steps_from(pip: int) -> Array:
	var out: Array = []
	for s in legal_cache:
		if s["from"] == pip and (die_sel == 0 or s["die"] == die_sel):
			out.append(s)
	return out


func tap_die(i: int) -> void:
	if not my_turn() or i >= (st["left"] as Array).size():
		return
	last_cpu_steps = []
	var v: int = st["left"][i]
	hint_from = -1
	hint_dest = -1
	if die_sel == v:
		die_sel = 0
	else:
		var ok := false
		for s in legal_cache:
			ok = ok or s["die"] == v
		if not ok:
			_refuse("That die cannot be played.")
			return
		die_sel = v
		if sel_from >= 0 and _steps_from(sel_from).is_empty():
			sel_from = -1
	note = ""
	Feedback.play("tap", self)
	render()


func tap_point(pip: int) -> void:
	if busy or st["phase"] != "move":
		return
	if st["turn"] != 0:
		return
	last_cpu_steps = []
	hint_from = -1
	hint_dest = -1
	if sel_from >= 0 and dest.has(pip):
		_do_step(_pick_step(sel_from, pip), true)
		return
	if pip >= 1 and _my_count(pip) > 0:
		if sel_from == pip:
			sel_from = -1
		elif not _steps_from(pip).is_empty():
			sel_from = pip
			coach_step = maxi(coach_step, 1)
			Feedback.play("tap", self)
			note = ""
		else:
			var why := "That checker cannot move."
			if _my_count(R.BAR) > 0 and pip != R.BAR:
				why = "Enter from the bar first."
			elif die_sel > 0:
				why = "That checker cannot use this die."
			_refuse(why, pip)
			return
		render()
		if sel_from >= 0 and board.cell_for(sel_from) != null:
			motion.pop(board.cell_for(sel_from), 0.5)
		return
	if sel_from >= 0:
		_refuse("Not a legal move.", pip)


func _pick_step(from: int, to: int) -> Dictionary:
	var best: Dictionary = {}
	for s in legal_cache:
		if s["from"] == from and s["to"] == to and (die_sel == 0 or s["die"] == die_sel):
			if best.is_empty() or s["die"] < best["die"]:
				best = s
	return best


func _do_step(s: Dictionary, manual: bool) -> void:
	if s.is_empty() or not R.is_legal(st, s):
		return
	_push_undo()
	var start: Vector2 = board.from_point(int(s["from"]))
	st = R.apply_step(st, s)
	_clear_marks()
	if manual:
		auto_block = false
		note = ""
	coach_step = maxi(coach_step, 2)
	Feedback.play("chime" if s["hit"] else "place", self)
	persist()
	_legal_key = ""
	render()
	_fly(start, s, 0)
	if st["phase"] == "over":
		_end_game()
	else:
		_human_check()


func _fly(start: Vector2, s: Dictionary, side: int) -> void:
	if instant or reduced_motion or not is_inside_tree():
		return
	var to: int = int(s["to"])
	var c: Board.Cell = board.cell_for(to) if side == 0 else (board.off_cpu if to == 0 else board.cell_for(25 - to))
	board.fly(start, c, side, fx_layer, 0.22)
	if s["hit"] and c != null:
		motion.pop(c, 0.7)


func _end_game() -> void:
	var res: Dictionary = st["result"]
	var w: int = int(res["winner"])
	scores[w] = int(scores[w]) + R.points(str(res["kind"]), gammon_double)
	games_played += 1
	if w == 0:
		games_won += 1
	busy = false
	token += 1
	persist()
	render()
	sheets.show_game_end.call_deferred()


# ── the computer ────────────────────────────────────────────────────────────
func _ai_turn() -> void:
	busy = true
	ai_plan = []
	ai_hits = 0
	last_cpu_steps = []
	token += 1
	var t := token
	render()
	_later(AI_FIRST_DELAY, func() -> void:
		if t == token:
			_ai_begin())


func _ai_begin() -> void:
	if st["turn"] != 1 or st["phase"] != "move":
		busy = false
		render()
		return
	ai_plan = AI.choose(st, level)
	if ai_plan.is_empty():
		note = "Computer cannot move."
		render()
		var t := token
		_later(PASS_DELAY, func() -> void:
			if t == token:
				busy = false
				_commit("Computer cannot move."))
		return
	_ai_step()


func _ai_step() -> void:
	if st["turn"] != 1 or st["phase"] != "move":
		busy = false
		render()
		return
	if ai_plan.is_empty():
		busy = false
		_commit("Computer hit your checker." if ai_hits > 0 else "")
		return
	var s: Dictionary = ai_plan.pop_front()
	if not R.is_legal(st, s):
		var steps := R.legal(st)
		if steps.is_empty():
			ai_plan = []
			_ai_step()
			return
		s = steps[0]
	var start := _ai_start(s)
	st = R.apply_step(st, s)
	last_cpu_steps.append(_cpu_trail_step(s))
	if s["hit"]:
		ai_hits += 1
	Feedback.play("chime" if s["hit"] else "place", self)
	render()
	_fly(start, s, 1)
	if st["phase"] == "over":
		_end_game()
		return
	token += 1
	var t := token
	_later(AI_STEP_DELAY, func() -> void:
		if t == token:
			_ai_step())


## Canvas position of the computer's checker before it moves (its point p is your point 25 - p).
func _ai_start(s: Dictionary) -> Vector2:
	var f: int = int(s["from"])
	if f == R.BAR:
		return board.bar_cpu.top_global()
	return board.from_point(25 - f)


## One computer step in board pips for the trail: from is 1..24 or TRAIL_BAR for its bar,
## to is 1..24 or 0 when borne off. Computer point p is your point 25 - p.
func _cpu_trail_step(s: Dictionary) -> Dictionary:
	var f: int = int(s["from"])
	var t: int = int(s["to"])
	return {"from": TRAIL_BAR if f == R.BAR else 25 - f, "to": 0 if t == 0 else 25 - t}


## The computer's last turn is marked only once it hands the table back to you.
func cpu_trail_shown() -> bool:
	return not last_cpu_steps.is_empty() and not busy and st["turn"] == 0 and st["phase"] == "move"


# ── hint ────────────────────────────────────────────────────────────────────
func hint() -> void:
	if not my_turn() or legal_cache.is_empty():
		return
	var h := AI.hint(st)
	if h.is_empty():
		return
	last_cpu_steps = []
	sel_from = -1
	die_sel = 0
	hint_from = int(h["from"])
	hint_dest = int(h["to"])
	why_text = str(h["why"])
	note = ""
	Feedback.play("tap", self)
	render()


# ── render ──────────────────────────────────────────────────────────────────
func _refresh_legal() -> void:
	var k := R.key(st) if (st["turn"] == 0 and st["phase"] == "move") else "other"
	if k != _legal_key:
		_legal_key = k
		legal_cache = R.legal(st) if k != "other" else []
	dest = {}
	movable = {}
	if not my_turn():
		return
	for s in legal_cache:
		if die_sel == 0 or s["die"] == die_sel:
			movable[s["from"]] = true
			if sel_from >= 0 and s["from"] == sel_from:
				dest[s["to"]] = true
	if sel_from >= 0 and not movable.has(sel_from):
		sel_from = -1


func result_line() -> String:
	var res: Dictionary = st["result"]
	var you: bool = int(res["winner"]) == 0
	var kind: String = str(res["kind"])
	if kind == "single":
		return "You win the game." if you else "Computer wins the game."
	return "You win a %s." % kind if you else "Computer wins a %s." % kind


func status_text() -> String:
	if st["phase"] == "over":
		return result_line()
	if busy:
		return note if note != "" else "Computer is moving."
	if note != "":
		return note
	if st["turn"] != 0:
		return "Computer to play."
	if (st["left"] as Array).is_empty():
		return "Turn done."
	if coach_step < COACH.size() and hint_from < 0:
		return COACH[coach_step]
	if hint_from >= 0:
		return "Try the starred checker."
	if sel_from >= 0:
		return "Tap a lit point."
	if _my_count(R.BAR) > 0:
		return "Enter from the bar."
	return "Your move. Tap a checker."


func render() -> void:
	if not is_inside_tree() or board == null or board.root == null or status == null or st.is_empty():
		return
	_refresh_legal()
	status.text = status_text()
	undo_btn.disabled = not can_undo()
	hint_btn.disabled = not (my_turn() and not legal_cache.is_empty())
	_render_dice()
	board.place_all()


func _render_dice() -> void:
	var left: Array = st["left"] if st["phase"] == "move" else []
	var mine: bool = st["turn"] == 0
	var fresh: bool = int(st["rolls"]) != last_rolls
	for i in 4:
		var d: DieFace = dice[i]
		if i < left.size():
			d.visible = true
			d.look = look_you if mine else look_cpu
			d.reduced_motion = reduced_motion or instant
			var old: Variant = d.get_meta("tumble") if d.has_meta("tumble") else null
			if old is Tween and (old as Tween).is_valid():
				(old as Tween).kill()
				d.offset_transform_scale = Vector2.ONE
				d._spin = 0.0
			d.set_value(int(left[i]))
			d.held = mine and die_sel == int(left[i])
			d.disabled = not my_turn()
			d.accessibility_name = "Die showing %s%s%s" % [DieFace.NAMES[int(left[i])], ", chosen" if d.held else "",
				"" if mine else ", computer's"]
			d.tooltip_text = d.accessibility_name
			if fresh and not reduced_motion and not instant:
				d.set_meta("tumble", d.tumble(int(left[i]), 0.5, i * 0.06))
		else:
			d.visible = false
	if fresh:
		last_rolls = int(st["rolls"])


# ── QA hooks (tests, tools/qa_shot.gd, store capture) ───────────────────────
## A fresh deterministic game, coach done, no waiting.
func qa_reset(seed_no: int) -> void:
	instant = true
	AI.budget_ms = 40
	scores = [0, 0]
	coach_step = COACH.size()
	start_game(seed_no)


## Plays n of your turns through the game's own taps (best step per the hint each time).
func qa_play_turns(n: int) -> void:
	var played := 0
	var guard := 0
	while played < n and guard < 400 and st["phase"] != "over":
		guard += 1
		if not my_turn():
			break
		if legal_cache.is_empty():
			break
		var h := AI.hint(st)
		if h.is_empty():
			break
		var before := int(st["rolls"])
		tap_point(int(h["from"]))
		tap_point(int(h["to"]))
		if int(st["rolls"]) != before:
			played += 1


## Plays until someone wins, you using the hint at every step. Returns the number of turns.
func qa_play_game(max_turns: int = 600) -> int:
	var turns := 0
	while st["phase"] != "over" and turns < max_turns:
		var before := R.key(st)
		qa_play_turns(1)
		turns += 1
		if R.key(st) == before and my_turn():
			break
	return turns


func qa_mode(mode: String) -> void:
	instant = true
	AI.budget_ms = 40
	coach_step = COACH.size()
	match mode:
		"launch":
			coach_step = 0
			start_game(1)
		"mid", "help":
			qa_reset(11)
			qa_play_turns(5)
			if my_turn():
				var h := AI.hint(st)
				if not h.is_empty():
					tap_point(int(h["from"]))
			if mode == "help":
				hint()
				sheets.open_help()
		"menu":
			qa_reset(5)
			sheets.open_menu()
		"hint":
			qa_reset(11)
			qa_play_turns(5)
			hint()
		"bear":
			qa_reset(3)
			_qa_bear_off_table()
			render()
			tap_point(2)
		"win":
			qa_reset(3)
			_qa_bear_off_table()
			render()
			tap_point(2)
			tap_point(0)
			if my_turn() and st["phase"] != "over":
				tap_point(1)
				tap_point(0)
	instant = DisplayServer.get_name() == "headless"
	render()


## A bearing-off table: you have 13 off and checkers on points 2 and 1; the computer has 9 off.
func _qa_bear_off_table() -> void:
	var me: Array = []
	me.resize(26)
	me.fill(0)
	me[0] = 13
	me[2] = 1
	me[1] = 1
	var opp: Array = []
	opp.resize(26)
	opp.fill(0)
	opp[0] = 9
	opp[24] = 2
	opp[20] = 2
	opp[22] = 2
	st = {"b": [me, opp], "turn": 0, "phase": "move", "dice": [2, 1], "left": [2, 1], "seed": 3, "rolls": 9,
		"winner": -1, "result": {}, "number": game_no}
	undo_stack.clear()
	_clear_marks()
	_legal_key = ""
