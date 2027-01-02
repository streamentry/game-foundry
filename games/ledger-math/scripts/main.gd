extends Control
## Ledger: Math Crossword. Game flow, persistence and QA hooks.
## Rules: rules.gd. Puzzle sheet: grid.gd. Sheets: sheets.gd. Tokens and copy: palette.gd.
## Identity: cream ruled ledger, navy ink, green rules, a rubber BALANCED stamp.
## See ../DESIGN.md.

const R = preload("res://scripts/rules.gd")
const P = preload("res://scripts/palette.gd")
const GridView = preload("res://scripts/grid.gd")
const SheetsView = preload("res://scripts/sheets.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const Display = preload("res://scripts/kit/display.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Store = preload("res://scripts/store.gd")
const Layout = preload("res://scripts/layout.gd")
const Chrome = preload("res://scripts/chrome.gd")
const QaHooks = preload("res://scripts/qa_hooks.gd")
const Hints = preload("res://scripts/hints.gd")
const Book = preload("res://scripts/book.gd")
const Flow = preload("res://scripts/flow.gd")
const Juice = preload("res://scripts/juice.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")

const KEEP_BOARDS := 12
const UNDO_MAX := 200
const SUMMARY_DELAY_S := 0.9
const AUDIT_LEAD_S := 0.24
const AUDIT_STEP_S := 0.09
## Rises with every store build; the store's review request is made at most once per release.
const RELEASE := 12
## A balanced page has to rest this long, untouched, before the review request.
const REVIEW_REST_SECONDS := 2.5

# ── persisted state ─────────────────────────────────────────────────────────
var first_day := ""
var ledger: Array = [0, 0, 0]
var boards: Dictionary = {}
var current: Dictionary = {}
var practice_seed := 1
var last_practice: Dictionary = {}
var coach_step := 0
var reduced_motion := false
var daily_done: Array = []

# ── not saved: the ribbon earned by the page that just balanced (-1 for none) ─
var ribbon_earned := -1
## Bumped when a page opens, so effects scheduled for an older page do nothing.
var fx_token := 0
## Set by QA screenshot modes: effects resolve at once so captures show the end state.
var qa_instant := false

# ── current page (its progress is saved inside boards) ──────────────────────
var puzzle: Dictionary = {}
var eqs: Array = []
var blank_at: Dictionary = {}
var assign: Array = []
var hinted: Array = []
var helped := false
var done := false
var selected := -1
var show_marks := false
var note := ""
var undo_stack: Array = []

# ── nodes ───────────────────────────────────────────────────────────────────
var motion := Motion.new()
var review := ReviewBridge.new()
var _review_rest := Timer.new()
var page: VBoxContainer
var scroll: ScrollContainer
var grid: Control
var tray_box: HFlowContainer
var tiles: Array = []
var strikes: Array = []
var chip: Button
var help_btn: Button
## The last hint's reason on this page, shown under "Why?" in the help sheet.
var last_why := ""
var date_label: Label
var status: Label
var coach_panel: PanelContainer
var coach_label: Label
var coach_count: Label
var undo_btn: Button
var check_btn: Button
var hint_btn: Button
var fx_layer: Control
var sheet_layer: Control
var sheets: SheetsView
var qa
var ui
var juice
var f_serif: Font
var f_serif_bold: Font
var f_ui: Font
var f_ui_bold: Font


func _ready() -> void:
	motion.owner = self
	qa = QaHooks.new(self)
	ui = Layout.new(self)
	_fonts()
	juice = Juice.new(self)
	_load()
	motion.reduced_motion = reduced_motion
	ui.build()
	SafeArea.attach(scroll)
	open_today()
	Display.watch(self)
	get_viewport().size_changed.connect(ui.fit)
	_render()
	review.load_state()
	_review_rest.one_shot = true
	_review_rest.wait_time = REVIEW_REST_SECONDS
	_review_rest.timeout.connect(_ask_for_review)
	add_child(_review_rest)


func _fonts() -> void:
	f_serif = load(P.FONT_SERIF)
	f_serif_bold = load(P.FONT_SERIF_BOLD)
	f_ui = Look.font(P.FONT_UI, 500)
	f_ui_bold = Look.font(P.FONT_UI, 600)


# ── persistence ─────────────────────────────────────────────────────────────
func _load() -> void:
	var s := read_data()
	first_day = today_str()
	if s.is_empty():
		coach_step = 0
		return
	var fd: Variant = s.get("first_day", "")
	if fd is String and fd.length() == 10:
		first_day = fd
	var lg: Variant = s.get("ledger", [])
	if lg is Array and lg.size() == 3:
		ledger = [_int(lg[0], 0, 100000, 0), _int(lg[1], 0, 100000, 0), _int(lg[2], 0, 100000, 0)]
	var saved_boards: Variant = s.get("boards", {})
	if saved_boards is Dictionary:
		for key in saved_boards:
			if key is String and key.length() <= 64 and saved_boards[key] is Dictionary:
				boards[key] = saved_boards[key]
	practice_seed = _int(s.get("practice_seed", 1), 1, 1000000000, 1)
	last_practice = _clean_page(s.get("last_practice", {}))
	var cur := _clean_page(s.get("current", {}))
	if not cur.is_empty():
		current = cur
	coach_step = _int(s.get("coach", 0), 0, P.COACH.size(), 0)
	reduced_motion = s.get("reduced_motion", false) == true
	daily_done = Book.clean_days(s.get("daily_done", []))


## Integer field from JSON (numbers load as floats). Anything else gives fallback.
func _int(v: Variant, lo: int, hi: int, fallback: int) -> int:
	return Store.int_field(v, lo, hi, fallback)


## A saved page reference {key, kind, difficulty, seed}, or {} when malformed.
func _clean_page(v: Variant) -> Dictionary:
	return Store.clean_page(v)


func persist() -> void:
	_persist()


func _persist() -> bool:
	if not current.is_empty() and not puzzle.is_empty():
		boards[current["key"]] = _board_dict()
	_prune_boards()
	return save_data({"first_day": first_day, "ledger": ledger, "boards": boards, "current": current,
		"practice_seed": practice_seed, "last_practice": last_practice, "coach": coach_step,
		"reduced_motion": reduced_motion, "daily_done": daily_done})


func _prune_boards() -> void:
	var keep: String = current.get("key", "")
	for key in boards.keys():
		if boards.size() <= KEEP_BOARDS:
			break
		if key != keep:
			boards.erase(key)


func save_data(v: Dictionary) -> bool:
	return Store.save_data(v)


## The saved state dictionary, or {} for a first run or an unreadable file.
func read_data() -> Dictionary:
	return Store.read_data()


func _board_dict() -> Dictionary:
	return {"assign": assign.duplicate(), "hinted": hinted.duplicate(), "helped": helped, "done": done}


## Loads a saved board for this puzzle, or a fresh one when the save is missing or invalid.
func _load_board(key: String) -> void:
	var blanks: int = puzzle["blanks"].size()
	var tray_n: int = puzzle["tray"].size()
	assign = []
	hinted = []
	for i in blanks:
		assign.append(-1)
		hinted.append(false)
	helped = false
	done = false
	var b: Variant = boards.get(key, null)
	if not b is Dictionary:
		return
	var a: Variant = b.get("assign", [])
	var h: Variant = b.get("hinted", [])
	if not (a is Array and h is Array and a.size() == blanks and h.size() == blanks):
		return
	var seen := {}
	var fixed: Array = []
	for i in blanks:
		var t := _int(a[i], -1, tray_n - 1, -2)
		if t == -2 or (t >= 0 and seen.has(t)):
			return
		if t >= 0:
			seen[t] = true
		fixed.append(t)
	assign = fixed
	for i in blanks:
		hinted[i] = h[i] == true and assign[i] >= 0
	helped = b.get("helped", false) == true
	done = b.get("done", false) == true and _solved()
	if not done:
		return


# ── pages ───────────────────────────────────────────────────────────────────
func today_str() -> String:
	var d := Time.get_date_dict_from_system()
	return "%04d-%02d-%02d" % [int(d["year"]), int(d["month"]), int(d["day"])]


func _today_seed() -> int:
	var d := Time.get_date_dict_from_system()
	return int(d["year"]) * 10000 + int(d["month"]) * 100 + int(d["day"])


## Today's page is Gentle on the day the game was first opened, Standard after that.
func daily_difficulty() -> int:
	return 0 if today_str() == first_day else 1


func is_daily_page() -> bool:
	return current.get("kind", "") == "daily"


func is_done() -> bool:
	return done


func puzzle_difficulty() -> int:
	return int(puzzle.get("difficulty", 1))


func resumable_practice() -> bool:
	if last_practice.is_empty() or last_practice.get("key", "") == current.get("key", ""):
		return false
	var b: Variant = boards.get(last_practice["key"], null)
	return not (b is Dictionary and b.get("done", false) == true)


func last_practice_difficulty() -> int:
	return int(last_practice.get("difficulty", 1))


func open_today() -> void:
	var d := daily_difficulty()
	_open("daily", d, _today_seed(), "daily:" + today_str())


func new_practice(d: int) -> void:
	var seed_value := practice_seed
	practice_seed += 1
	_open("practice", clampi(d, 0, 2), seed_value, "practice:%d:%d" % [clampi(d, 0, 2), seed_value])


func resume_practice() -> void:
	if resumable_practice():
		_open(last_practice.get("kind", "practice"), int(last_practice["difficulty"]),
			int(last_practice["seed"]), last_practice["key"])


func next_page() -> void:
	new_practice(puzzle_difficulty())
	Feedback.play("page", self)


func _open(kind: String, d: int, seed_value: int, key: String) -> void:
	if not current.is_empty() and not puzzle.is_empty():
		boards[current["key"]] = _board_dict()
	current = {"key": key, "kind": kind, "difficulty": d, "seed": seed_value}
	ribbon_earned = -1
	fx_token += 1
	puzzle = R.generate(d, seed_value)
	eqs = R.equations(puzzle)
	blank_at = {}
	var n: int = puzzle["n"]
	for b in puzzle["blanks"].size():
		var cell: Array = puzzle["blanks"][b]
		blank_at[cell[0] * n + cell[1]] = b
	_load_board(key)
	selected = -1
	show_marks = false
	note = ""
	last_why = ""
	undo_stack.clear()
	if kind == "practice" and not done:
		last_practice = {"key": key, "kind": "practice", "difficulty": d, "seed": seed_value}
	grid.build(puzzle)
	ui.build_tray()
	ui.fit()
	_persist()
	_render()


# ── game flow ───────────────────────────────────────────────────────────────
func tap_cell(r: int, c: int) -> void:
	if done:
		note = "This page balances. Next page starts a new one."
		_render()
		return
	var b := _blank_index(r, c)
	if b < 0:
		note = "That number is printed. Tap an empty square."
		_render()
		return
	if assign[b] >= 0:
		_remove(b)
	else:
		_select(b)


func tap_tile(i: int) -> void:
	if done or i < 0 or i >= puzzle["tray"].size():
		return
	if selected < 0:
		note = "Tap an empty square first."
		_render()
		return
	if assign.has(i):
		note = "That number is already written in. Tap it in the grid to take it back."
		_render()
		return
	_place(selected, i)


func _select(b: int) -> void:
	selected = b
	note = ""
	motion.press(_cell_control(b))
	if coach_step == 0:
		coach_step = 1
		_persist()
	_render()


func _place(b: int, i: int) -> void:
	var before := _states()
	_push_undo()
	assign[b] = i
	hinted[b] = false
	# Keep the pen moving: select the next empty square that shares a line with this
	# one and has the fewest gaps, so the player goes straight to the tray.
	selected = Flow.next_blank(puzzle, eqs, assign, b)
	show_marks = false
	note = ""
	if coach_step == 1:
		coach_step = 2
	Feedback.play("place", self)
	_after_edit(before)
	juice.fly_tile(i, b)


func _remove(b: int) -> void:
	var before := _states()
	var prev: int = assign[b]
	_push_undo()
	assign[b] = -1
	hinted[b] = false
	selected = b
	show_marks = false
	note = ""
	if coach_step == 2:
		coach_step = 3
	motion.press(_cell_control(b))
	if prev >= 0 and prev < tiles.size():
		motion.pop(tiles[prev])
	_after_edit(before)


func _after_edit(before: Array) -> void:
	var after := _states()
	var newly := 0
	for e in after.size():
		if before[e] != "ok" and after[e] == "ok":
			juice.sweep_line(e)
			newly += 1
	if newly > 0:
		juice.chime(after.count("ok"))
	if _filled() == assign.size():
		var res := R.check(puzzle, _placed())
		if res["solved"]:
			_balanced()
			return
		show_marks = true
		note = _wrong_note((res["wrong_equations"] as Array).size())
		motion.shake(grid, 4.0)
		Feedback.play("error", self)
	_persist()
	_render()


func check_page() -> void:
	if done:
		return
	show_marks = true
	var res := R.check(puzzle, _placed())
	var wrong: Array = res["wrong_equations"]
	if wrong.is_empty():
		note = "Every finished line balances so far." if _finished_lines() > 0 else "Finish a line, then check it."
	else:
		note = _wrong_note(wrong.size())
		motion.shake(grid, 4.0)
		Feedback.play("error", self)
	_render()


func hint_page() -> void:
	if done:
		return
	var step: Dictionary = Hints.next_step(puzzle, assign)
	if step.is_empty():
		note = "Every square is already right."
		_render()
		return
	var target: int = step["blank"]
	var before := _states()
	_push_undo()
	helped = true
	selected = -1
	note = step["reason"]
	last_why = step["reason"]
	if step["kind"] == "fix":
		assign[target] = -1
		hinted[target] = false
		motion.press(_cell_control(target))
		Feedback.play("tap", self)
	else:
		assign[target] = int(step["tile"])
		hinted[target] = true
		show_marks = false
		selected = -1
		motion.pop(_cell_control(target))
		Feedback.play("place", self)
	_after_edit(before)


func undo() -> void:
	if done or undo_stack.is_empty():
		return
	var s: Dictionary = undo_stack.pop_back()
	assign = s["assign"]
	hinted = s["hinted"]
	selected = -1
	show_marks = false
	note = ""
	Feedback.play("tap", self)
	_persist()
	_render()


func clear_page() -> void:
	if done:
		return
	if _filled() == 0:
		note = "The page is already clear."
		_render()
		return
	_push_undo()
	for b in assign.size():
		assign[b] = -1
		hinted[b] = false
	selected = -1
	show_marks = false
	note = "Page cleared. Undo brings it back."
	_persist()
	_render()


func set_reduced_motion(on: bool) -> void:
	reduced_motion = on
	motion.reduced_motion = on
	_persist()


func replay_tips() -> void:
	coach_step = 0
	_persist()
	_render()


func _got_it() -> void:
	coach_step = mini(coach_step + 1, P.COACH.size())
	_persist()
	_render()


func _balanced() -> void:
	done = true
	selected = -1
	show_marks = false
	note = ""
	var d := puzzle_difficulty()
	var before := Book.total(ledger)
	ledger[d] = int(ledger[d]) + 1
	ribbon_earned = Book.crossed(before, Book.total(ledger))
	if is_daily_page():
		daily_done = Book.add_day(daily_done, today_str())
	if last_practice.get("key", "") == current.get("key", ""):
		last_practice = {}
	var saved := _persist()
	_render()
	if saved:
		_round_finished()
	fx_token += 1
	var token := fx_token
	if not _animated():
		_stamp_moment(token)
		return
	# The audit: every line ticks in turn, each chime one step higher, then the stamp.
	for e in eqs.size():
		get_tree().create_timer(AUDIT_LEAD_S + e * AUDIT_STEP_S).timeout.connect(_audit_line.bind(token, e))
	var t_stamp := AUDIT_LEAD_S + eqs.size() * AUDIT_STEP_S + 0.06
	get_tree().create_timer(t_stamp).timeout.connect(_stamp_moment.bind(token))


func _animated() -> bool:
	return not reduced_motion and not qa_instant and DisplayServer.get_name() != "headless"


func _audit_line(token: int, e: int) -> void:
	if token != fx_token or not done or not is_inside_tree():
		return
	juice.sweep_line(e)
	juice.chime(e + 1)


## The signature moment: solve sound, ink confetti and the BALANCED stamp thumping down.
func _stamp_moment(token: int) -> void:
	if token != fx_token or not done or not is_inside_tree():
		return
	Feedback.play("solve", self)
	var layer_pos := global_position
	motion.celebrate(fx_layer, grid.get_global_rect().get_center() - layer_pos, [P.LEDGER, P.LAMP, P.RED_INK, P.NAVY])
	grid.show_stamp(not reduced_motion)
	if _animated():
		get_tree().create_timer(0.2).timeout.connect(_stamp_thump.bind(token))
	_arm_summary()


func _stamp_thump(token: int) -> void:
	if token == fx_token and done and is_inside_tree():
		motion.shake(grid, 3.0)


func _arm_summary() -> void:
	var delay := SUMMARY_DELAY_S
	if not _animated():
		delay = 0.0
	if delay <= 0.0:
		_show_summary()
		return
	get_tree().create_timer(delay).timeout.connect(_show_summary)


func _show_summary() -> void:
	if is_inside_tree() and done:
		sheets.open_summary(not reduced_motion)
		# The pause is counted from the card, not from the last number.
		if not _review_rest.is_stopped():
			_review_rest.start()


# ── review request ──────────────────────────────────────────────────────────
## Every balanced page counts. Only counts and days are kept, on the device.
func _round_finished() -> void:
	review.record_completion(review.completions() + 1)
	_review_rest.start()


## A tap or key means the player is busy; the request then waits for the next balanced page.
func _input(event: InputEvent) -> void:
	if event.is_pressed():
		_review_rest.stop()


## The store's own review prompt, only at a pause over a balanced page (foundry/review_gate.gd).
func _ask_for_review() -> void:
	if not done:
		return
	# The balanced page's own card may stay up; the Menu, help and page chooser may not.
	if sheet_layer.get_child_count() > 0 and sheet_layer.find_child("SummaryCard", true, false) == null:
		return
	review.maybe_request_review(RELEASE, true)


func book_month_days() -> Array:
	var today := Time.get_date_dict_from_system()
	return Book.month_days(daily_done, int(today["year"]), int(today["month"]))


func book_total() -> int:
	return Book.total(ledger)


func _open_help() -> void:
	sheets.open_help(not reduced_motion)


func _open_menu() -> void:
	sheets.open_menu()


func _open_pages() -> void:
	sheets.open_pages()


# ── state helpers ───────────────────────────────────────────────────────────
func _blank_index(r: int, c: int) -> int:
	var n: int = puzzle["n"]
	return int(blank_at.get(r * n + c, -1))


func _blank_cell(b: int) -> Vector2i:
	var cell: Array = puzzle["blanks"][b]
	return Vector2i(cell[0], cell[1])


func _cell_control(b: int) -> Control:
	var cell := _blank_cell(b)
	return grid.cell_control(cell.x, cell.y)


func _filled() -> int:
	var n := 0
	for a in assign:
		if a >= 0:
			n += 1
	return n


func _placed() -> Array:
	var n: int = puzzle["n"]
	var out: Array = []
	for r in n:
		var row: Array = []
		for c in n:
			row.append(int(puzzle["cells"][r][c]))
		out.append(row)
	for b in assign.size():
		if assign[b] >= 0:
			var cell := _blank_cell(b)
			out[cell.x][cell.y] = int(puzzle["tray"][assign[b]])
	return out


func _states() -> Array:
	var placed := _placed()
	var out: Array = []
	for eq in eqs:
		out.append(R.equation_state(puzzle, placed, eq))
	return out


func _finished_lines() -> int:
	var k := 0
	for st in _states():
		if st != "open":
			k += 1
	return k


func _solved() -> bool:
	return bool(R.check(puzzle, _placed())["solved"])


func _wrong_note(k: int) -> String:
	if k == 1:
		return "One line doesn't balance yet."
	return "%s lines don't balance yet." % P.COUNT_WORDS[mini(k, 10)]


func _push_undo() -> void:
	undo_stack.append({"assign": assign.duplicate(), "hinted": hinted.duplicate()})
	while undo_stack.size() > UNDO_MAX:
		undo_stack.pop_front()


func _tile_for_value(v: int) -> int:
	for t in puzzle["tray"].size():
		if int(puzzle["tray"][t]) == v and not assign.has(t):
			return t
	return -1


# ── layout ──────────────────────────────────────────────────────────────────
func btn(parent: Node, text: String, cb: Callable, kind: String = "plain", marked: bool = false, pt: int = 18) -> Button:
	return ui.btn(parent, text, cb, kind, marked, pt)


func _render() -> void:
	if grid == null or puzzle.is_empty():
		return
	var placed := _placed()
	var hinted_grid := _hinted_grid()
	var sel := Vector2i(-1, -1)
	if selected >= 0:
		sel = _blank_cell(selected)
	grid.render({"values": placed, "hinted": hinted_grid, "selected": sel,
		"states": _states(), "marks": show_marks or _filled() == assign.size()})
	ui.render_tray()
	var today := Time.get_date_dict_from_system()
	date_label.text = P.date_title(int(today["year"]), int(today["month"]), int(today["day"]))
	chip.text = "%s · %s" % [P.DIFFICULTY_NAMES[puzzle_difficulty()], "today's page" if is_daily_page() else "practice page"]
	status.text = _status_text()
	undo_btn.disabled = done or undo_stack.is_empty()
	check_btn.disabled = done
	hint_btn.disabled = done
	coach_panel.visible = coach_step < P.COACH.size() and not done
	if coach_panel.visible:
		coach_count.text = "Step %d of %d" % [coach_step + 1, P.COACH.size()]
		coach_label.text = P.COACH[coach_step]


func _hinted_grid() -> Array:
	var n: int = puzzle["n"]
	var out: Array = []
	for r in n:
		var row: Array = []
		row.resize(n)
		row.fill(false)
		out.append(row)
	for b in hinted.size():
		if hinted[b]:
			var cell := _blank_cell(b)
			out[cell.x][cell.y] = true
	return out


func _status_text() -> String:
	if done:
		return "This page balances."
	if note != "":
		return note
	if selected >= 0:
		return "Tap a number from the tray to write it in."
	if _filled() == 0:
		return "Tap an empty square to begin."
	return "Tap an empty square to keep going."


# ── QA hooks (tools/qa_shot.gd, tools/qa_capture.gd, tests) ────────────────
## Fresh deterministic state: a Standard practice page with this seed, coach done.
func qa_reset(seed_value: int) -> void:
	qa.reset(seed_value)


func qa_play_moves(n: int) -> void:
	qa.play_moves(n)


## Screenshot states for capture tools (no effect on play).
func qa_mode(mode: String) -> void:
	qa.mode(mode)


func _solution_at(cell: Vector2i) -> int:
	return int(puzzle["solution"][cell.x][cell.y])
