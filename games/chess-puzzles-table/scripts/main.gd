extends Control
## Chess Puzzles Table: flow, state and saving. The chess rules live in rules.gd, one puzzle in
## session.gd, the board drawing in board_view.gd and the sheets in sheets.gd.
## Identity: slate page, cream and slate squares, one ember accent. See ../DESIGN.md.

const R = preload("res://scripts/rules.gd")
const P = preload("res://scripts/puzzles.gd")
const Session = preload("res://scripts/session.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Look = preload("res://scripts/kit/skin.gd")
const BoardView = preload("res://scripts/board_view.gd")
const Strip = preload("res://scripts/strip.gd")
const Sheets = preload("res://scripts/sheets.gd")
const Daily = preload("res://scripts/daily.gd")
const Milestones = preload("res://scripts/milestones.gd")

const SLATE := Color("#27323D")
const SLATE_DEEP := Color("#1A222B")
const SLATE_MID := Color("#3A4856")
const SLATE_EDGE := Color("#8EA0B0")
const ON_SLATE := Color("#F1EADB")
const INK := Color("#1B232C")
const EMBER := Color("#E8663C")
const EMBER_EDGE := Color("#8F3A1C")
const GOLD := Color("#F2C14E")
const CREAM := Color("#FBF4E2")

const SAVE := "user://chess_puzzles_v1.json"
const COACH := [
	"Tap a piece of yours.",
	"Tap a dotted square to move.",
]
const REPLY_DELAY := 0.55

var index := 0
var sess := Session.new()
var solved: Dictionary = {}
var sel := -1
var note := ""
var why_text := ""
var milestone_line := ""
var coach_step := 0
var busy := false
var reduced_motion := false
var instant := false
var pending: Variant = null

var f_title: Font
var f_num: Font
var f_ui: Font
var f_ui_bold: Font
var motion := Motion.new()
var board: BoardView
var strip: Strip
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
var list_btn: Button
var key_btn: Button


func _ready() -> void:
	motion.owner = self
	instant = DisplayServer.get_name() == "headless"
	_fonts()
	_load()
	motion.reduced_motion = reduced_motion
	sheets = Sheets.new(self)
	_build()
	Display.watch(self)
	get_viewport().size_changed.connect(_layout)
	if not (pending is Dictionary and sess.restore(pending)):
		sess.start(P.get_puzzle(index))
	elif sess.puzzle["id"] != P.get_puzzle(index)["id"]:
		sess.start(P.get_puzzle(index))
	pending = null
	_layout()
	call_deferred("_layout")


func _fonts() -> void:
	f_title = Look.font("res://fonts/Literata-Variable.ttf", 700)
	f_num = Look.font("res://fonts/Literata-Variable.ttf", 700)
	f_ui = Look.font("res://fonts/Manrope-Variable.ttf", 500)
	f_ui_bold = Look.font("res://fonts/Manrope-Variable.ttf", 800)


# ── persistence ─────────────────────────────────────────────────────────────
func _is_num(v: Variant) -> bool:
	return (v is int or v is float) and not is_nan(float(v)) and not is_inf(float(v))


func _load() -> void:
	var s := read_data()
	index = clampi(int(s["index"]), 0, P.count() - 1) if _is_num(s.get("index")) else 0
	solved = {}
	var sv: Variant = s.get("solved")
	if sv is Array:
		for id in sv:
			if id is String and P.index_of(id) >= 0:
				solved[id] = true
	var c: Variant = s.get("coach", 0 if s.is_empty() else COACH.size())
	coach_step = clampi(int(c), 0, COACH.size()) if _is_num(c) else COACH.size()
	reduced_motion = s.get("reduced_motion", false) == true
	pending = s.get("session")


func persist() -> void:
	var ids: Array = solved.keys()
	ids.sort()
	save_data({"index": index, "solved": ids, "coach": coach_step, "reduced_motion": reduced_motion, "session": sess.to_dict()})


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
	if f == null or f.get_length() > 200000:
		return {}
	var v: Variant = JSON.parse_string(f.get_as_text())
	if v is Dictionary and v.get("version") == 1 and v.get("state") is Dictionary:
		return v["state"]
	return {}


func is_solved(i: int) -> bool:
	return solved.has(P.get_puzzle(i)["id"])


func solved_count() -> int:
	return solved.size()


# ── build ───────────────────────────────────────────────────────────────────
func _ghost(text: String, a11y: String, w: float) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = a11y
	b.custom_minimum_size = Vector2(w, 48)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var pad := Vector4(8, 6, 8, 6)
	var clear := Color(0, 0, 0, 0)
	Look.dress(b, {"normal": Look.box(clear, 24, SLATE_EDGE, 2, clear, 0, Vector2.ZERO, pad),
		"hover": Look.box(SLATE_MID, 24, ON_SLATE, 2, clear, 0, Vector2.ZERO, pad),
		"pressed": Look.box(EMBER, 24, EMBER_EDGE, 2, clear, 0, Vector2.ZERO, pad),
		"disabled": Look.box(clear, 24, SLATE_MID, 2, clear, 0, Vector2.ZERO, pad),
		"focus": Look.focus_ring(EMBER, 24), "ink": ON_SLATE, "ink_disabled": Color("#8696A5")}, f_ui_bold, 18)
	return b


func _key_button(text: String, a11y: String, w: float) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = a11y
	b.custom_minimum_size = Vector2(w, 52)
	var pad := Vector4(8, 6, 8, 6)
	var clear := Color(0, 0, 0, 0)
	var normal := Look.key(EMBER, 14, EMBER_EDGE, 4)
	var hover := Look.key(EMBER.lightened(0.08), 14, EMBER_EDGE, 4)
	for sb in [normal, hover]:
		(sb as StyleBoxFlat).content_margin_left = pad.x
		(sb as StyleBoxFlat).content_margin_right = pad.z
	Look.dress(b, {"normal": normal, "hover": hover, "pressed": Look.box(EMBER_EDGE, 14, EMBER_EDGE, 1, clear, 0, Vector2.ZERO, pad),
		"disabled": Look.box(SLATE_MID, 14, SLATE_MID, 1, clear, 0, Vector2.ZERO, pad),
		"focus": Look.focus_ring(ON_SLATE, 14), "ink": INK, "ink_disabled": Color("#8696A5")}, f_ui_bold, 18)
	return b


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = SLATE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	Look.texture_layer(self, Look.grain(SLATE_DEEP, 0.12, 128, 17))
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
	page.add_theme_constant_override("separation", 10)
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
	var title := Look.label(titles, "Chess Puzzles Table", f_title, 24, ON_SLATE, HORIZONTAL_ALIGNMENT_LEFT, true)
	title.accessibility_name = "Chess Puzzles Table"
	title_sub = Look.label(titles, "", f_ui, 16, ON_SLATE, HORIZONTAL_ALIGNMENT_LEFT, true)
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
	var top_gap := Control.new()
	top_gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	top_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(top_gap)
	strip = Strip.new()
	strip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	page.add_child(strip)
	board = BoardView.new()
	board.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	board.instant = instant
	board.reduced_motion = reduced_motion
	board.square_pressed.connect(tap_square)
	page.add_child(board)
	status = Look.label(page, "", f_ui_bold, 18, ON_SLATE, HORIZONTAL_ALIGNMENT_CENTER, true)
	status.custom_minimum_size.y = 30
	status.accessibility_name = "Status"
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(spacer)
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
	list_btn = _ghost("Puzzles", "Puzzle list", 96)
	list_btn.pressed.connect(func() -> void:
		motion.press(list_btn)
		sheets.open_list())
	actions.add_child(list_btn)
	key_btn = _key_button("Next", "Next puzzle", 84)
	key_btn.pressed.connect(func() -> void:
		motion.press(key_btn)
		_on_key())
	actions.add_child(key_btn)
	scroll.resized.connect(_layout)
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


## Squares are as large as the width allows (44 to 68 px), so the board never leaves the screen.
func _layout() -> void:
	if scroll == null or board == null:
		return
	var w := get_viewport_rect().size.x
	var sq := floorf(clampf((w - 16.0) / 8.0, 44.0, 68.0))
	board.set_square_size(sq)
	strip.custom_minimum_size = Vector2(sq * 8.0, 48)
	_fit_page()
	render()


func _fit_page() -> void:
	if scroll == null or margin == null:
		return
	margin.custom_minimum_size.y = maxf(0.0, scroll.size.y)


# ── flow ────────────────────────────────────────────────────────────────────
func open_puzzle(i: int) -> void:
	sheets.close_sheets()
	index = clampi(i, 0, P.count() - 1)
	sess.start(P.get_puzzle(index))
	sel = -1
	note = ""
	why_text = ""
	milestone_line = ""
	busy = false
	persist()
	render()


func next_index() -> int:
	for step in range(1, P.count() + 1):
		var i := (index + step) % P.count()
		if not is_solved(i):
			return i
	return (index + 1) % P.count()


func next_puzzle() -> void:
	open_puzzle(next_index())


func my_turn() -> bool:
	return not busy and sess.phase == "play"


func can_undo() -> bool:
	return not busy and sess.can_undo()


func _say(text: String, sound: String = "") -> void:
	note = text
	if sound != "":
		Feedback.play(sound, self)
	render()


func tap_square(sq: int) -> void:
	if busy or sheets.is_open():
		return
	match sess.phase:
		"solved":
			return
		"wrong":
			_say("Undo, or try again.", "error")
			return
		"reply":
			return
	var b: PackedInt32Array = sess.pos["b"]
	if sel >= 0 and sq in sess.destinations(sel):
		_move(sel, sq)
		return
	if b[sq] * sess.turn() > 0:
		sel = -1 if sq == sel else sq
		note = ""
		sess.hint_level = 0
		if sel >= 0:
			coach_step = maxi(coach_step, 1)
		Feedback.play("tap", self)
		render()
		return
	if sel >= 0:
		sel = -1
		_say("It cannot go there.", "error")
	else:
		_say("Tap one of your pieces.", "error")


func _move(from: int, to: int) -> void:
	var m := sess.move_for(from, to)
	if m < 0:
		return
	sel = -1
	note = ""
	var res := sess.play(m)
	coach_step = COACH.size()
	render()
	board.slide(from, to)
	match res["result"]:
		"correct":
			Feedback.play("place", self)
			busy = true
			render()
			if instant or reduced_motion or not is_inside_tree():
				_do_reply()
			else:
				get_tree().create_timer(REPLY_DELAY).timeout.connect(_do_reply)
		"wrong":
			Feedback.play("error", self)
		"solved":
			_solved()
	persist()


func _do_reply() -> void:
	if not is_inside_tree() or sess.phase != "reply":
		busy = false
		render()
		return
	sess.apply_reply()
	busy = false
	render()
	board.slide(sess.last_from, sess.last_to)
	Feedback.play("place", self)
	persist()


func _solved() -> void:
	var id: String = sess.puzzle["id"]
	var newly := not solved.has(id)
	solved[id] = true
	milestone_line = Milestones.record(id, P.count()) if newly else ""
	if index == Daily.index_for(Daily.today(), P.count()):
		Daily.record_solve(Daily.today())
	Feedback.play("solve", self)
	if not reduced_motion and is_inside_tree() and not instant:
		motion.celebrate(fx_layer, board.get_global_rect().get_center(), [EMBER, GOLD, CREAM])
	render()


func _on_key() -> void:
	match sess.phase:
		"wrong":
			undo()
		"solved":
			next_puzzle()


func undo() -> void:
	if busy or not sess.can_undo():
		return
	sess.undo()
	sel = -1
	note = ""
	milestone_line = ""
	Feedback.play("tap", self)
	persist()
	render()


func hint() -> void:
	if not my_turn():
		return
	sel = -1
	sess.hint()
	why_text = sess.why()
	note = ""
	Feedback.play("tap", self)
	render()


# ── render ──────────────────────────────────────────────────────────────────
func status_text() -> String:
	match sess.phase:
		"solved":
			return _solved_text()
		"wrong":
			return sess.note
	if busy:
		return "%s replies." % P.side_name(sess.turn())
	if note != "":
		return note
	if coach_step < COACH.size():
		return COACH[coach_step]
	if sess.hint_level == 1:
		return "Try the lit piece."
	if sess.hint_level >= 2:
		return "Move it to the lit square."
	if sess.step == 0:
		return "%s to move." % P.side_name(sess.turn())
	return "Now take the piece." if sess.puzzle["kind"] == "fork" else "Now deliver checkmate."


## The solved line: the result, the one-sentence idea (why), then a milestone if one was just reached.
func _solved_text() -> String:
	var line: String = sess.note
	if sess.puzzle["kind"] in ["mate1", "mate2", "fork"]:
		line += " " + P.why(sess.puzzle)
	if milestone_line != "":
		line += " " + milestone_line
	return line


func render() -> void:
	if not is_inside_tree() or board == null or status == null or sess.puzzle.is_empty():
		return
	var p := sess.puzzle
	title_sub.text = "Puzzle %d · %s" % [index + 1, P.goal(p)]
	status.text = status_text()
	board.pos = sess.pos
	board.flipped = sess.player() == R.BLACK
	board.selected = sel
	board.dests = sess.destinations(sel) if sel >= 0 else PackedInt32Array()
	board.hint_from = sess.hint_from()
	board.hint_to = sess.hint_to()
	board.last_from = sess.last_from
	board.last_to = sess.last_to
	var done: bool = sess.phase == "solved"
	var ks: PackedInt32Array = sess.pos["ks"]
	board.mate_sq = ks[0 if sess.turn() == R.WHITE else 1] if done and p["kind"] != "fork" else -1
	board.win_sq = sess.captured_sq if done and p["kind"] == "fork" else -1
	board.refresh()
	strip.set_state(sess.player() == R.WHITE, "fork" if p["kind"] == "fork" else "mate", sess.total_steps(), sess.total_steps() if done else sess.step)
	undo_btn.disabled = not can_undo()
	hint_btn.disabled = not my_turn()
	var show_key: bool = sess.phase == "wrong" or done
	key_btn.visible = show_key
	key_btn.text = "Retry" if sess.phase == "wrong" else "Next"
	key_btn.accessibility_name = "Try again" if sess.phase == "wrong" else "Next puzzle"


# ── QA hooks (tests, tools/qa_shot.gd, store capture) ───────────────────────
## Plays the puzzle's own answer through the real tap methods until it ends.
func qa_solve() -> void:
	var guard := 0
	while sess.phase == "play" and guard < 6:
		guard += 1
		var m := sess.expected_move()
		tap_square(R.from_of(m))
		tap_square(R.to_of(m))


## Plays the first answer move only, leaving the computer's reply done.
func qa_first_move() -> void:
	var m := sess.expected_move()
	tap_square(R.from_of(m))
	tap_square(R.to_of(m))


func qa_open(id: String) -> void:
	open_puzzle(P.index_of(id))


func qa_mode(mode: String) -> void:
	instant = true
	board.instant = true
	coach_step = COACH.size()
	match mode:
		"launch":
			open_puzzle(0)
		"mid":
			qa_open("m2-03")
			qa_first_move()
			sess.hint_level = 0
			hint()
		"select":
			qa_open("fk-05")
			var m := sess.expected_move()
			tap_square(R.from_of(m))
		"black":
			qa_open("fk-03")
			hint()
			hint()
		"wrong":
			qa_open("m1-04")
			var legal := sess.legal_moves()
			for mv in legal:
				if mv != sess.expected_move() and not R.is_checkmate(R.apply(sess.pos, mv)):
					tap_square(R.from_of(mv))
					tap_square(R.to_of(mv))
					break
		"solved":
			qa_open("m1-02")
			qa_solve()
		"fork":
			qa_open("fk-12")
			qa_solve()
		"list":
			qa_open("m2-03")
			qa_solve()
			sheets.open_list()
		"help":
			qa_open("fk-05")
			hint()
			sheets.open_help()
		"menu":
			sheets.open_menu()
	instant = DisplayServer.get_name() == "headless"
	board.instant = instant
	render()
