extends Control
## Dominoes Table: flow, state and persistence. Rules live in rules.gd, the computer in
## ai.gd, the tiles in board.gd and domino_tile.gd, the sheets in sheets.gd. Identity: slate
## green table, ivory tiles, ochre accent. See ../DESIGN.md.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Board = preload("res://scripts/board.gd")
const Sheets = preload("res://scripts/sheets.gd")
const Tile = preload("res://scripts/domino_tile.gd")
const I18n = preload("res://scripts/i18n.gd")

const TABLE := Color("#1F3A33")
const TABLE_DEEP := Color("#14261F")
const SLOT := Color("#2B4B42")
const SLOT_EDGE := Color("#8FB3A5")
const ON_TABLE := Color("#F4EBD3")
const IVORY := Color("#F6EDD6")
const THICK := Color("#BDB08C")
const INK := Color("#1B1F1D")
const GOLD := Color("#C9892B")
const GOLD_EDGE := Color("#6B4410")
const GOLD_TEXT := Color("#E3AA4C")
const TILE_BACK := Color("#10201B")

const SAVE := "user://dominoes_v1.json"
const COACH := [
	"Tap any tile to lead.",
	"Match a number at either end.",
	"No match? Draw from the boneyard.",
]
const AI_DELAY := 0.8
const OPP_LEVELS := ["relaxed", "sharp"]

var round_no := 1
var mode := "draw"
var scores: Array = [0, 0]
var st: Dictionary = {}
var sel := -1
var hint_tile := -1
var hint_kind := ""
var last_t := -1
var why_text := ""
var note := ""
var warn := ""
var coach_step := 0
var undo_stack: Array = []
const UNDO_LIMIT := 60
var busy := false
var reduced_motion := false
var instant := false
var games_played := 0
var games_won := 0
var rounds_played := 0
var rounds_won := 0
var opp_level := "relaxed"
## "" follows the device language; otherwise a locale from I18n.LANGS.
var lang := ""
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
	_load()
	I18n.apply(lang)
	_fonts()
	motion.reduced_motion = reduced_motion
	board = Board.new(self)
	sheets = Sheets.new(self)
	_build()
	Display.watch(self)
	get_viewport().size_changed.connect(_layout)
	if pending is Dictionary and _restore(pending):
		pass
	else:
		start_round(round_no)
	pending = null
	_layout()
	if st["phase"] == "over":
		sheets.show_round_end.call_deferred()
	elif st["turn"] == 1:
		_ai_turn()


func _fonts() -> void:
	f_title = Look.font("res://fonts/SourceSerif4-Variable.ttf", 700, {"opsz": 36})
	f_num = Look.font("res://fonts/SourceSerif4-Variable.ttf", 700, {"opsz": 24}, {"lnum": 1, "tnum": 1})
	f_ui = Look.font("res://fonts/Lato-Regular.ttf", 400)
	f_ui_bold = Look.font("res://fonts/Lato-Bold.ttf", 700)
	if not I18n.attach_fallbacks([f_ui, f_ui_bold, f_title, f_num]):
		push_warning("No readable font for locale %s; showing English" % TranslationServer.get_locale())
		TranslationServer.set_locale("en")
	look = {
		"ivory": IVORY, "thick": THICK, "ink": INK, "back": TILE_BACK, "back_ink": GOLD, "gold": GOLD,
		"edge": Color(0, 0, 0, 0.35), "stud": Color("#8A5A12"), "on_table": ON_TABLE,
		"veil": Color(0.08, 0.13, 0.11, 0.32),
	}


# ── persistence ─────────────────────────────────────────────────────────────
func _is_num(v: Variant) -> bool:
	return (v is int or v is float) and not is_nan(float(v)) and not is_inf(float(v))


func _int_or(v: Variant, lo: int, hi: int, fallback: int) -> int:
	return clampi(int(v), lo, hi) if _is_num(v) else fallback


func _load() -> void:
	var s := read_data()
	round_no = _int_or(s.get("round_no"), 1, 999999, 1)
	var sc: Variant = s.get("scores")
	scores = [0, 0]
	if sc is Array and sc.size() == 2:
		scores = [_int_or(sc[0], 0, 999, 0), _int_or(sc[1], 0, 999, 0)]
	var c: Variant = s.get("coach", 0 if s.is_empty() else COACH.size())
	coach_step = clampi(int(c), 0, COACH.size()) if _is_num(c) else COACH.size()
	reduced_motion = s.get("reduced_motion", false) == true
	mode = str(s.get("mode", "draw")) if str(s.get("mode", "draw")) in R.MODES else "draw"
	games_played = _int_or(s.get("games_played"), 0, 1000000, 0)
	games_won = _int_or(s.get("games_won"), 0, games_played, 0)
	rounds_played = _int_or(s.get("rounds_played"), 0, 1000000, 0)
	rounds_won = _int_or(s.get("rounds_won"), 0, rounds_played, 0)
	opp_level = str(s.get("opp_level", "relaxed")) if str(s.get("opp_level", "relaxed")) in OPP_LEVELS else "relaxed"
	var l := str(s.get("lang", ""))
	lang = l if I18n.is_known(l) else ""
	pending = s.get("game")


func snapshot() -> Dictionary:
	return {"state": st, "undo": undo_stack}


func _restore(g: Dictionary) -> bool:
	if not R.valid(g.get("state")):
		return false
	st = R.normalised(g["state"])
	mode = st["mode"]
	round_no = int(st["number"]) if int(st["number"]) >= 1 else round_no
	undo_stack.clear()
	var hist: Variant = g.get("undo", [])
	if hist is Array:
		for h in hist:
			if R.valid(h):
				undo_stack.append(R.normalised(h))
	while undo_stack.size() > UNDO_LIMIT:
		undo_stack.pop_front()
	if st["turn"] != 0 or st["phase"] == "over":
		undo_stack.clear()
	_clear_marks()
	note = ""
	warn = ""
	why_text = ""
	return true


func persist() -> void:
	save_data({"round_no": round_no, "scores": scores, "coach": coach_step, "reduced_motion": reduced_motion,
		"mode": mode, "games_played": games_played, "games_won": games_won,
		"rounds_played": rounds_played, "rounds_won": rounds_won, "opp_level": opp_level, "lang": lang,
		"game": snapshot()})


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


# ── language ────────────────────────────────────────────────────────────────
## Switches the game's language ("" follows the device), saves it and rebuilds the screen
## in place; the round in progress is kept. Reopens the menu so the player sees the change.
func set_language(code: String) -> void:
	lang = code if I18n.is_known(code) else ""
	persist()
	I18n.apply(lang)
	note = ""
	warn = ""
	why_text = ""
	var gone: Array[Node] = []
	for c in get_children():
		if c.name != "FeedbackAudio":
			gone.append(c)
	# The kit binds viewport signals to controls (safe area); those connections outlive the
	# controls, so drop the ones bound to anything we are about to free.
	var resized := get_viewport().size_changed
	for conn in resized.get_connections():
		var cb: Callable = conn["callable"]
		for arg in cb.get_bound_arguments():
			if arg is Node and gone.any(func(n: Node) -> bool: return n == arg or n.is_ancestor_of(arg)):
				resized.disconnect(cb)
				break
	for c in gone:
		remove_child(c)
		c.queue_free()
	_fonts()
	board = Board.new(self)
	sheets = Sheets.new(self)
	_build()
	Display.apply(self)
	_layout()
	render()
	sheets.open_menu("language")


# ── build ───────────────────────────────────────────────────────────────────
func _ghost(text: String, a11y: String, w: float) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = a11y
	b.custom_minimum_size = Vector2(w, 48)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var pad := Vector4(8, 6, 8, 6)
	Look.dress(b, {"normal": Look.box(Color(0, 0, 0, 0), 24, ON_TABLE.darkened(0.25), 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad),
		"hover": Look.box(SLOT, 24, ON_TABLE, 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad),
		"pressed": Look.box(GOLD, 24, GOLD_EDGE, 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad),
		"disabled": Look.box(Color(0, 0, 0, 0), 24, ON_TABLE.darkened(0.6), 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad),
		"focus": Look.focus_ring(GOLD, 24), "ink": ON_TABLE, "ink_disabled": ON_TABLE.darkened(0.45)}, f_ui_bold, 18)
	return b


func _key_button(text: String, a11y: String, w: float) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = a11y
	b.custom_minimum_size = Vector2(w, 52)
	var pad := Vector4(8, 6, 8, 6)
	var normal := Look.key(GOLD, 14, GOLD_EDGE, 4)
	var hover := Look.key(GOLD.lightened(0.08), 14, GOLD_EDGE, 4)
	for sb in [normal, hover]:
		(sb as StyleBoxFlat).content_margin_left = pad.x
		(sb as StyleBoxFlat).content_margin_right = pad.z
	Look.dress(b, {"normal": normal, "hover": hover, "pressed": Look.box(GOLD_EDGE, 14, GOLD_EDGE, 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad),
		"disabled": Look.box(SLOT, 14, SLOT, 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad),
		"focus": Look.focus_ring(ON_TABLE, 14), "ink": INK, "ink_disabled": SLOT_EDGE}, f_ui_bold, 18)
	return b


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = TABLE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	Look.texture_layer(self, Look.grain(TABLE_DEEP, 0.12, 128, 41))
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
	var title := Look.label(titles, "Dominoes Table", f_title, 24, ON_TABLE, HORIZONTAL_ALIGNMENT_LEFT, true)
	title.accessibility_name = "Dominoes Table"  # the name stays in English, as on the store
	title_sub = Look.label(titles, "", f_ui, 16, ON_TABLE.darkened(0.06), HORIZONTAL_ALIGNMENT_LEFT, true)
	help_btn = _ghost("?", tr("Help"), 48)
	help_btn.add_theme_font_override("font", f_title)
	help_btn.add_theme_font_size_override("font_size", 24)
	help_btn.pressed.connect(func() -> void:
		motion.press(help_btn)
		sheets.open_help())
	row.add_child(help_btn)
	menu_btn = _ghost(tr("Menu"), tr("Open menu"), 76)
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
	status = Look.label(page, "", f_ui_bold, 18, ON_TABLE, HORIZONTAL_ALIGNMENT_CENTER, true)
	status.custom_minimum_size.y = 30
	status.accessibility_name = tr("Status")
	var actions := HFlowContainer.new()
	actions.add_theme_constant_override("h_separation", 8)
	actions.add_theme_constant_override("v_separation", 8)
	actions.alignment = FlowContainer.ALIGNMENT_CENTER
	page.add_child(actions)
	undo_btn = _ghost(tr("Undo"), tr("Undo"), 68)
	undo_btn.pressed.connect(func() -> void:
		motion.press(undo_btn)
		undo())
	actions.add_child(undo_btn)
	hint_btn = _ghost(tr("Hint"), tr("Hint"), 68)
	hint_btn.pressed.connect(func() -> void:
		motion.press(hint_btn)
		hint())
	actions.add_child(hint_btn)
	key_btn = _key_button(tr("Draw"), tr("Draw"), 116)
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
	sel = -1
	hint_tile = -1
	hint_kind = ""


# ── flow ────────────────────────────────────────────────────────────────────
func start_round(n: int) -> void:
	sheets.close_sheets()
	round_no = clampi(n, 1, 999999)
	st = R.deal(round_no, mode)
	undo_stack.clear()
	_clear_marks()
	why_text = ""
	note = ""
	warn = ""
	last_t = -1
	busy = false
	persist()
	render()
	if st["turn"] == 1 and is_inside_tree():
		_ai_turn()


func new_game() -> void:
	sheets.close_sheets()
	scores = [0, 0]
	start_round(round_no + 1)


func set_mode(m: String) -> void:
	if not m in R.MODES:
		return
	mode = m
	new_game()


func next_round() -> void:
	if R.match_winner(scores) >= 0:
		new_game()
	else:
		start_round(round_no + 1)


func my_turn() -> bool:
	return not busy and st["turn"] == 0 and st["phase"] == "play"


func can_draw_now() -> bool:
	return my_turn() and R.can_draw(st, 0)


func can_pass_now() -> bool:
	return my_turn() and R.can_pass(st, 0)


func can_undo() -> bool:
	return my_turn() and not undo_stack.is_empty()


func selected_places() -> Array:
	if sel >= 0 and my_turn() and sel in st["hands"][0]:
		return R.places(st, sel)
	return []


func _refuse(message: String, t: int = -1) -> void:
	warn = message
	Feedback.play("error", self)
	if t >= 0 and board.tiles.has(t):
		motion.shake(board.tile(t))
	render()


## Snapshot the turn before a play, pass or draw; the oldest snapshot goes once the cap is reached.
func _push_undo() -> void:
	undo_stack.append(R.copy(st))
	while undo_stack.size() > UNDO_LIMIT:
		undo_stack.pop_front()


func undo() -> void:
	if not can_undo():
		return
	st = undo_stack.pop_back()
	_clear_marks()
	last_t = -1
	note = ""
	warn = ""
	Feedback.play("tap", self)
	persist()
	render()


func tap_boneyard() -> void:
	if busy or st["phase"] == "over" or st["mode"] != "draw":
		return
	if not R.can_draw(st, 0):
		if st["turn"] != 0:
			_refuse(tr("Wait for your turn."))
		elif st["chain"].is_empty():
			_refuse(tr("Lead with one of your tiles."))
		else:
			_refuse(tr("You have a tile to play."))
		motion.shake(board.yard)
		return
	_push_undo()
	var before: Array = (st["hands"][0] as Array).duplicate()
	st = R.draw(st, 0)
	for t in st["hands"][0]:
		if not t in before:
			board.spawn[t] = board.yard_anchor
	_clear_marks()
	note = ""
	warn = ""
	coach_step = COACH.size()
	Feedback.play("place", self)
	persist()
	render()


func tap_tile(t: int) -> void:
	if busy or st["phase"] == "over" or not t in st["hands"][0]:
		return
	hint_tile = -1
	hint_kind = ""
	if st["turn"] != 0:
		_refuse(tr("Wait for your turn."), t)
		return
	var places := R.places(st, t)
	if places.is_empty():
		var e := R.ends(st)
		if R.can_draw(st, 0):
			_refuse(tr("Nothing fits. Draw a tile."), t)
		elif R.can_pass(st, 0):
			_refuse(tr("Nothing fits. Pass."), t)
		elif e["l"] == e["r"]:
			_refuse(tr("Needs a %d.") % e["l"], t)
		else:
			_refuse(tr("Needs a %d or a %d.") % [e["l"], e["r"]], t)
		sel = -1
		return
	if places.size() == 1:
		_play(t, places[0])
		return
	sel = -1 if sel == t else t
	warn = ""
	Feedback.play("tap", self)
	render()
	if sel >= 0:
		motion.pop(board.tile(t), 0.6)


func tap_end(side: String) -> void:
	if sel >= 0 and my_turn() and side in R.places(st, sel):
		_play(sel, side)


func _play(t: int, end: String) -> void:
	_push_undo()
	st = R.play(st, 0, t, end)
	last_t = t
	_clear_marks()
	note = ""
	warn = ""
	coach_step = mini(coach_step + 1, COACH.size())
	Feedback.play("place", self)
	if st["phase"] == "over":
		render()
		_end_round()
	else:
		persist()
		render()
		if board.tiles.has(t):
			motion.pop(board.tile(t), 0.5)
		_ai_turn()


func pass_turn() -> void:
	if not can_pass_now():
		return
	_push_undo()
	st = R.pass_turn(st, 0)
	_clear_marks()
	note = tr("You passed.")
	warn = ""
	Feedback.play("tap", self)
	if st["phase"] == "over":
		_end_round()
	else:
		persist()
		render()
		_ai_turn()


func _on_key() -> void:
	if st["phase"] == "over":
		next_round()
	elif can_draw_now():
		tap_boneyard()
	elif can_pass_now():
		pass_turn()


func _end_round() -> void:
	# A finished round is final: undo never crosses it, because its score is already added.
	undo_stack.clear()
	var res: Dictionary = st["result"]
	scores = R.add_score(scores, res)
	rounds_played += 1
	if int(res.get("winner", -1)) == 0:
		rounds_won += 1
	var mw := R.match_winner(scores)
	if mw >= 0:
		games_played += 1
		if mw == 0:
			games_won += 1
	busy = false
	persist()
	render()
	sheets.show_round_end.call_deferred()


# ── the computer ────────────────────────────────────────────────────────────
func _ai_turn() -> void:
	busy = true
	render()
	if instant or reduced_motion or not is_inside_tree():
		_ai_play()
	else:
		get_tree().create_timer(AI_DELAY).timeout.connect(_ai_play)


func _ai_play() -> void:
	if not is_inside_tree() or st["turn"] != 1 or st["phase"] != "play":
		busy = false
		render()
		return
	var drew := 0
	while R.can_draw(st, 1):
		st = R.draw(st, 1)
		drew += 1
	var p: Dictionary = AI.choose_sharp(st, 1) if opp_level == "sharp" else AI.choose(st, 1)
	if p.is_empty():
		st = R.pass_turn(st, 1)
		note = tr("Computer drew %d, then passed.") % drew if drew > 0 else tr("Computer passed.")
	else:
		var t: int = p["tile"]
		st = R.play(st, 1, t, p["end"])
		last_t = t
		board.spawn[t] = board.opp_anchor
		note = tr("Computer drew %d, played %s.") % [drew, R.name_of(t)] if drew > 0 else tr("Computer played %s.") % R.name_of(t)
	busy = false
	Feedback.play("place", self)
	if st["phase"] == "over":
		_end_round()
		return
	persist()
	render()


# ── hint ────────────────────────────────────────────────────────────────────
func hint() -> void:
	if not my_turn():
		return
	sel = -1
	var h := AI.hint(st, 0)
	hint_kind = h["kind"]
	hint_tile = h["tile"] if h["kind"] == "play" else -1
	why_text = h["why"]
	warn = ""
	Feedback.play("tap", self)
	render()


# ── render ──────────────────────────────────────────────────────────────────
func result_line() -> String:
	var res: Dictionary = st["result"]
	var winner: int = res.get("winner", -1)
	var pts: int = res.get("points", 0)
	match str(res.get("kind", "")):
		"domino":
			return tr("You went out. You score %d.") % pts if winner == 0 else tr("Computer went out. It scores %d.") % pts
		"block":
			return tr("Blocked. You win by %d.") % pts if winner == 0 else tr("Blocked. Computer wins by %d.") % pts
		"tie":
			return tr("Blocked. A tie, no score.")
	return tr("Round over.")


func status_text() -> String:
	if st["phase"] == "over":
		return result_line()
	if busy:
		return tr("Computer is thinking.")
	if warn != "":
		return warn
	if sel >= 0:
		return tr("Tap a lit end.")
	if can_draw_now():
		return tr("No match. Draw a tile.")
	if can_pass_now():
		return tr("No tile fits. Pass.")
	if coach_step < COACH.size():
		return tr(COACH[coach_step])
	if note != "":
		return note
	if hint_tile >= 0:
		return tr("Try the lit tile.")
	if st["chain"].is_empty():
		return tr("Your lead: tap any tile.")
	return tr("Your turn: play a raised tile.")


func mode_name() -> String:
	return tr("mode|Draw") if st["mode"] == "draw" else tr("mode|Block")


func render() -> void:
	if not is_inside_tree() or board == null or board.root == null or status == null or st.is_empty():
		return
	title_sub.text = tr("Round %d · %s · to %d") % [round_no, mode_name(), R.TARGET]
	status.text = status_text()
	undo_btn.disabled = not can_undo()
	hint_btn.disabled = not my_turn()
	var over: bool = st["phase"] == "over"
	var forced_draw := can_draw_now()
	var forced_pass := can_pass_now()
	key_btn.visible = over or forced_draw or forced_pass
	if over:
		key_btn.text = tr("New game") if R.match_winner(scores) >= 0 else tr("Next round")
	elif forced_draw:
		key_btn.text = tr("Draw")
	else:
		key_btn.text = tr("Pass")
	key_btn.accessibility_name = key_btn.text
	board.place_all()


# ── QA hooks (tests, tools/qa_shot.gd, store capture) ───────────────────────
## A fresh deterministic round, coach done, player to lead.
func qa_reset(seed_no: int) -> void:
	instant = true
	scores = [0, 0]
	coach_step = COACH.size()
	if seed_no > 999:
		# Store capture passes a date seed: keep the title to a believable round number.
		seed_no = seed_no % 40 + 1
	start_round(seed_no if seed_no % 2 == 1 else seed_no + 1)


## Plays n of your turns through the game's own methods (draw when forced, else the computer's choice).
## A run of several turns stops while you still hold two tiles, so a capture shows a table mid-round.
func qa_play_moves(n: int) -> void:
	for _i in n:
		if not my_turn():
			break
		if n > 1 and (st["hands"][0] as Array).size() <= 2:
			break
		while can_draw_now():
			tap_boneyard()
		if can_pass_now():
			pass_turn()
			continue
		var p := AI.choose(st, 0)
		if p.is_empty():
			break
		tap_tile(p["tile"])
		if sel >= 0:
			tap_end(p["end"])


## A crafted table. `links` are [left, right] pairs in chain order; hands are [a, b] pairs.
func _qa_table(links: Array, mine: Array, theirs: Array, game_mode: String) -> void:
	var chain: Array = []
	var used := {}
	for lk in links:
		var t := R.tile_id(lk[0], lk[1])
		chain.append({"t": t, "l": lk[0], "r": lk[1]})
		used[t] = true
	var hands: Array = [[], []]
	for pr in mine:
		hands[0].append(R.tile_id(pr[0], pr[1]))
	for pr in theirs:
		hands[1].append(R.tile_id(pr[0], pr[1]))
	for h in hands:
		for t in h:
			used[t] = true
	var yard: Array = []
	for t in 28:
		if not used.has(t):
			yard.append(t)
	mode = game_mode
	st = {"mode": game_mode, "number": round_no, "hands": hands, "boneyard": yard, "chain": chain,
		"turn": 0, "phase": "play", "passes": 0, "result": {}}
	undo_stack.clear()
	_clear_marks()
	last_t = chain.back()["t"] if not chain.is_empty() else -1
	render()


func qa_mode(m: String) -> void:
	instant = true
	coach_step = COACH.size()
	match m:
		"launch":
			start_round(1)
		"mid", "help":
			qa_reset(9)
			qa_play_moves(4)
			if my_turn() and st["phase"] == "play":
				hint()
			if m == "help":
				sheets.open_help()
		"lead":
			qa_reset(3)
		"block":
			qa_reset(3)
			_qa_table([[6, 6], [6, 0]], [[1, 2], [3, 3]], [[1, 1], [2, 4]], "block")
		"out":
			qa_reset(3)
			_qa_table([[3, 3], [3, 5], [5, 1], [1, 4]], [[4, 2]], [[6, 6], [5, 5], [2, 6], [0, 0]], "draw")
			tap_tile(R.tile_id(4, 2))
		"helpkey":
			qa_reset(9)
			qa_play_moves(4)
			sheets.open_help()
			var sc := sheets.help_root.get_parent() as ScrollContainer
			(func() -> void:
				await get_tree().process_frame
				await get_tree().process_frame
				sc.scroll_vertical = 100000).call_deferred()
		"menu":
			qa_reset(5)
			sheets.open_menu()
		"win":
			qa_reset(3)
			scores = [92, 60]
			_qa_table([[3, 3], [3, 5], [5, 1], [1, 4]], [[4, 2]], [[6, 6], [5, 5], [2, 6], [0, 0]], "draw")
			tap_tile(R.tile_id(4, 2))
	instant = DisplayServer.get_name() == "headless"
	render()
