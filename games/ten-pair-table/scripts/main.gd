extends Control
## Ten Pair Table: flow, state and persistence. Rules live in rules.gd, the grid in board.gd,
## tiles in tile.gd, sheets in sheets.gd. Identity: warm graphite page, saffron accent, sage
## tiles. See ../DESIGN.md.

const R = preload("res://scripts/rules.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Board = preload("res://scripts/board.gd")
const Sheets = preload("res://scripts/sheets.gd")
const Pips = preload("res://scripts/pips.gd")

const PAGE := Color("#2B2623")
const PAGE_DEEP := Color("#1E1A18")
const EDGE := Color("#5A4E46")
const ON_PAGE := Color("#F5EBDD")
const MUTED := Color("#D3C6B5")
const SAFFRON := Color("#F0B13A")
const SAFFRON_EDGE := Color("#8A5E10")
const SAGE := Color("#8DB39A")
const SAGE_EDGE := Color("#5E7F69")
const TILE_INK := Color("#1B261F")

const SAVE := "user://ten_pair_v1.json"
const MAX_SAVED_MOVES := 6000
const COACH := [
	"Tap a tile to pick it.",
	"Now tap an equal tile, or one adding to 10.",
	"Tiles must share a row, column or diagonal.",
]

var board_no := 1
var st: Dictionary = {}
var sel := -1
var hint_a := -1
var hint_b := -1
var why_text := ""
var note := ""
var coach_step := 0
var reduced_motion := false
var instant := false
var boards_cleared := 0
var pending: Variant = null

var f_title: Font
var f_digit: Font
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
var pips: Pips
var help_btn: Button
var menu_btn: Button
var undo_btn: Button
var hint_btn: Button
var add_btn: Button


func _ready() -> void:
	motion.owner = self
	instant = DisplayServer.get_name() == "headless"
	_fonts()
	_load()
	motion.reduced_motion = reduced_motion
	board = Board.new(self)
	sheets = Sheets.new(self)
	_build()
	Display.watch(self)
	get_viewport().size_changed.connect(_layout)
	if pending is Array and _restore(pending):
		pass
	else:
		start_board(board_no)
	pending = null
	_layout()
	if R.won(st):
		sheets.show_win.call_deferred()


func _fonts() -> void:
	f_title = Look.font("res://fonts/Lora-Variable.ttf", 700)
	f_digit = Look.font("res://fonts/AtkinsonHyperlegible-Bold.ttf", 700)
	f_ui = Look.font("res://fonts/AtkinsonHyperlegible-Regular.ttf", 400)
	f_ui_bold = Look.font("res://fonts/AtkinsonHyperlegible-Bold.ttf", 700)
	look = {"face": SAGE, "ink": TILE_INK, "edge": SAGE_EDGE, "select": SAFFRON, "ring": ON_PAGE, "font": f_digit}


# ── persistence ─────────────────────────────────────────────────────────────
func _is_num(v: Variant) -> bool:
	return (v is int or v is float) and not is_nan(float(v)) and not is_inf(float(v))


func _int_or(v: Variant, lo: int, hi: int, fallback: int) -> int:
	return clampi(int(v), lo, hi) if _is_num(v) else fallback


func _load() -> void:
	var s := read_data()
	board_no = _int_or(s.get("board_no"), 1, R.MAX_BOARD, 1)
	var c: Variant = s.get("coach", 0 if s.is_empty() else COACH.size())
	coach_step = clampi(int(c), 0, COACH.size()) if _is_num(c) else COACH.size()
	reduced_motion = s.get("reduced_motion", false) == true
	boards_cleared = _int_or(s.get("boards_cleared"), 0, 1000000, 0)
	pending = s.get("moves")


func _restore(moves: Variant) -> bool:
	if not (moves is Array) or (moves as Array).size() > MAX_SAVED_MOVES:
		return false
	var g := R.replay(board_no, moves)
	if g.is_empty():
		return false
	st = g
	_clear_marks()
	note = ""
	why_text = ""
	return true


func persist() -> void:
	save_data({"board_no": board_no, "coach": coach_step, "reduced_motion": reduced_motion,
		"boards_cleared": boards_cleared, "moves": st.get("moves", [])})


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
	var none := Color(0, 0, 0, 0)
	Look.dress(b, {"normal": Look.box(none, 24, ON_PAGE.darkened(0.25), 2, none, 0, Vector2.ZERO, pad),
		"hover": Look.box(EDGE, 24, ON_PAGE, 2, none, 0, Vector2.ZERO, pad),
		"pressed": Look.box(SAFFRON, 24, SAFFRON_EDGE, 2, none, 0, Vector2.ZERO, pad),
		"disabled": Look.box(none, 24, ON_PAGE.darkened(0.6), 2, none, 0, Vector2.ZERO, pad),
		"focus": Look.focus_ring(SAFFRON, 24), "ink": ON_PAGE, "ink_disabled": ON_PAGE.darkened(0.45)}, f_ui_bold, 18)
	return b


func _key_button(text: String, a11y: String, w: float) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = a11y
	b.custom_minimum_size = Vector2(w, 52)
	var pad := Vector4(8, 6, 8, 6)
	var none := Color(0, 0, 0, 0)
	var normal := Look.key(SAFFRON, 14, SAFFRON_EDGE, 4)
	var hover := Look.key(SAFFRON.lightened(0.08), 14, SAFFRON_EDGE, 4)
	for sb in [normal, hover]:
		(sb as StyleBoxFlat).content_margin_left = pad.x
		(sb as StyleBoxFlat).content_margin_right = pad.z
	Look.dress(b, {"normal": normal, "hover": hover, "pressed": Look.box(SAFFRON_EDGE, 14, SAFFRON_EDGE, 1, none, 0, Vector2.ZERO, pad),
		"disabled": Look.box(EDGE, 14, EDGE, 1, none, 0, Vector2.ZERO, pad),
		"focus": Look.focus_ring(ON_PAGE, 14), "ink": PAGE, "ink_disabled": MUTED}, f_ui_bold, 18)
	return b


func _padded(parent: Node) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 12)
	m.add_theme_constant_override("margin_right", 12)
	parent.add_child(m)
	return m


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = PAGE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	Look.texture_layer(self, Look.grain(PAGE_DEEP, 0.14, 128, 41))
	scroll = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	margin = MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 10)
	scroll.add_child(margin)
	page = VBoxContainer.new()
	page.add_theme_constant_override("separation", 8)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(page)
	SafeArea.attach(scroll)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_padded(page).add_child(row)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", -2)
	row.add_child(titles)
	var title := Look.label(titles, "Ten Pair", f_title, 28, ON_PAGE, HORIZONTAL_ALIGNMENT_LEFT, true)
	title.accessibility_name = "Ten Pair"
	title_sub = Look.label(titles, "", f_ui, 16, MUTED, HORIZONTAL_ALIGNMENT_LEFT, true)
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
	board.root.name = "GridWell"
	board.root.custom_minimum_size = Vector2(0, 120)
	board.root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(board.root)
	board.build()
	board.root.resized.connect(func() -> void:
		board.snap = true
		render())
	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 8)
	_padded(page).add_child(srow)
	status = Look.label(srow, "", f_ui_bold, 18, ON_PAGE, HORIZONTAL_ALIGNMENT_LEFT, true)
	status.custom_minimum_size.y = 48
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status.accessibility_name = "Status"
	pips = Pips.new()
	pips.setup(R.ADDS_MAX, SAFFRON, MUTED, PAGE)
	pips.size_flags_horizontal = Control.SIZE_SHRINK_END
	pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	srow.add_child(pips)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	_padded(page).add_child(actions)
	undo_btn = _ghost("Undo", "Undo", 76)
	undo_btn.pressed.connect(func() -> void:
		motion.press(undo_btn)
		undo())
	actions.add_child(undo_btn)
	hint_btn = _ghost("Hint", "Hint", 76)
	hint_btn.pressed.connect(func() -> void:
		motion.press(hint_btn)
		hint())
	actions.add_child(hint_btn)
	add_btn = _key_button("Add rows", "Add rows", 120)
	add_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_btn.pressed.connect(func() -> void:
		motion.press(add_btn)
		add_rows())
	actions.add_child(add_btn)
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
	hint_a = -1
	hint_b = -1


# ── flow ────────────────────────────────────────────────────────────────────
func start_board(n: int) -> void:
	sheets.close_sheets()
	board_no = n if n >= 1 and n <= R.MAX_BOARD else 1
	st = R.deal(board_no)
	_clear_marks()
	why_text = ""
	note = ""
	if board != null:
		board.snap = true
	persist()
	render()


func next_board() -> void:
	start_board(board_no + 1)


func can_undo() -> bool:
	return not (st["moves"] as Array).is_empty()


func tap_tile(i: int) -> void:
	var cells: Array = st["cells"]
	if i < 0 or i >= cells.size() or cells[i] == 0 or R.won(st):
		return
	hint_a = -1
	hint_b = -1
	note = ""
	if sel == i:
		sel = -1
		Feedback.play("tap", self)
		render()
		return
	if sel < 0:
		sel = i
		coach_step = maxi(coach_step, 1)
		render()
		motion.pop(board.tile_at(i), 0.6)
		return
	if R.can_pair(cells, sel, i):
		_clear_pair(sel, i)
		return
	var from := sel
	sel = i
	note = "Not in a line." if R.matches(cells[from], cells[i]) else "Not equal, and not 10."
	render()
	motion.shake(board.tile_at(i))


func _clear_pair(a: int, b: int) -> void:
	board.vanish(a, b)
	st = R.take(st, a, b)
	_clear_marks()
	why_text = ""
	note = ""
	if coach_step == 1:
		coach_step = 2
	elif coach_step == 2:
		coach_step = COACH.size()
	Feedback.play("place", self)
	persist()
	render()
	if R.won(st):
		_win()


func _win() -> void:
	boards_cleared += 1
	persist()
	render()
	sheets.show_win.call_deferred()


func add_rows() -> void:
	if not R.can_add(st):
		return
	var nx := R.add_rows(st)
	if nx.is_empty():
		return
	st = nx
	_clear_marks()
	note = ""
	coach_step = COACH.size()
	Feedback.play("page", self)
	persist()
	render()
	board.scroll_to_end()


func undo() -> void:
	if not can_undo():
		return
	var prev := R.undo(st)
	if prev.is_empty():
		return
	st = prev
	_clear_marks()
	note = ""
	Feedback.play("tap", self)
	persist()
	render()


func hint() -> void:
	if R.won(st):
		return
	sel = -1
	note = ""
	var h := R.hint(st)
	if h.is_empty():
		hint_a = -1
		hint_b = -1
		why_text = "No pair is left. Add rows copies the tiles."
	else:
		hint_a = h["a"]
		hint_b = h["b"]
		why_text = h["why"]
		board.show_tile(hint_a)
	Feedback.play("tap", self)
	render()


# ── render ──────────────────────────────────────────────────────────────────
func status_text() -> String:
	if R.won(st):
		return "Board cleared."
	if note != "":
		return note
	if coach_step < COACH.size():
		return COACH[coach_step]
	if hint_a >= 0:
		return "Try the dashed tiles."
	if R.stuck(st):
		if R.adds_left(st) > 0:
			return "No pairs. Add rows."
		if R.can_add(st):
			return "No pairs. One free add."
		return "No pairs left. Undo a step."
	if sel >= 0:
		return "Pick a match."
	return "%d tiles left." % R.remaining(st)


func render() -> void:
	if not is_inside_tree() or board == null or board.root == null or status == null or st.is_empty():
		return
	title_sub.text = "Board %d" % board_no
	status.text = status_text()
	undo_btn.disabled = not can_undo()
	hint_btn.disabled = R.won(st)
	add_btn.disabled = not R.can_add(st)
	var free_add: bool = R.adds_left(st) <= 0 and R.can_add(st)
	add_btn.text = "Free add" if free_add else "Add rows"
	add_btn.accessibility_name = "Add rows (spare)" if free_add else "Add rows"
	pips.set_state(R.adds_left(st), not st["spare"])
	board.place_all(not instant and not reduced_motion)


# ── QA hooks (tests, tools/qa_shot.gd, store capture) ───────────────────────
## A fresh deterministic board, coach done.
func qa_reset(n: int) -> void:
	instant = true
	coach_step = COACH.size()
	start_board(n)


## Plays the greedy "top" solution for the current board through the game's own methods,
## stopping after `n` steps, or at the first Add when `stop_at_add` is set.
func qa_play_solution(n: int, stop_at_add: bool = false) -> int:
	var sol: Dictionary = R.solve(R.deal(board_no)["cells"], R.WITNESS_ADDS, "top")
	var done := 0
	for m in sol["moves"]:
		if done >= n:
			break
		if m[0] == R.ADD:
			if stop_at_add:
				break
			add_rows()
		else:
			tap_tile(m[0])
			tap_tile(m[1])
		done += 1
	return done


func qa_mode(mode: String) -> void:
	instant = true
	coach_step = COACH.size()
	match mode:
		"launch":
			coach_step = 0
			start_board(1)
		"mid", "help":
			qa_reset(7)
			qa_play_solution(9)
			hint()
			if mode == "help":
				sheets.open_help()
		"stuck":
			qa_reset(7)
			qa_play_solution(500, true)
		"win":
			qa_reset(7)
			qa_play_solution(500)
		"menu":
			qa_reset(5)
			sheets.open_menu()
	instant = DisplayServer.get_name() == "headless"
	render()
