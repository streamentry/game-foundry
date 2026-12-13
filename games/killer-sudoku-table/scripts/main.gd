extends Control
## Killer Sudoku Table: flow, state and persistence. Rules live in rules.gd, the solver and
## hint logic in solver.gd / logic.gd, the board drawing in board.gd, sheets in sheets.gd.
## Identity: graph paper, graphite ink, a violet pen and a yellow highlighter. See ../DESIGN.md.

const R = preload("res://scripts/rules.gd")
const L = preload("res://scripts/logic.gd")
const J = preload("res://scripts/journey.gd")
const P = preload("res://scripts/palette.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Board = preload("res://scripts/board.gd")
const Sheets = preload("res://scripts/sheets.gd")
const ToolButton = preload("res://scripts/tool_button.gd")
const NumKey = preload("res://scripts/num_key.gd")

const SAVE := "user://killer_sudoku_v1.json"
const COACH := [
	"Tap a lit square to begin.",
	"Pick its number below.",
	"Groups add up to their corner number.",
]
const UNDO_CAP := 400

var board_no := 1
var p: Dictionary = {}
var vals: Array = []
var notes: Array = []
var sel := -1
var hint: Dictionary = {}
var why_text := ""
var note := ""
var notes_mode := false
var check_go := false
var show_errors := false
var reduced_motion := false
var coach_step := 0
var solved: Dictionary = {}
var progress: Dictionary = {}
var undo_stack: Array = []
var redo_stack: Array = []
var celebrated := false
var pending: Variant = null
var instant := false

var f_title: Font
var f_num: Font
var f_ui: Font
var f_ui_bold: Font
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
var tools_row: HBoxContainer
var pad: GridContainer
var solved_bar: HBoxContainer
var next_btn: Button
var boards_btn: Button
var undo_btn: Button
var redo_btn: Button
var notes_btn: Button
var hint_btn: Button
var erase_key: Button
var keys: Array = []
var _anchors := {}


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
	if pending is Dictionary and _restore(pending):
		pass
	else:
		start_board(board_no)
	pending = null
	_layout()


func _fonts() -> void:
	f_title = Look.font("res://fonts/Literata-Variable.ttf", 700, {"opsz": 36})
	f_num = Look.font("res://fonts/Literata-Variable.ttf", 700, {"opsz": 24}, {"lnum": 1, "tnum": 1})
	f_ui = Look.font("res://fonts/Manrope-Variable.ttf", 500)
	f_ui_bold = Look.font("res://fonts/Manrope-Variable.ttf", 800)


# ── persistence ─────────────────────────────────────────────────────────────
func _is_num(v: Variant) -> bool:
	return (v is int or v is float) and not is_nan(float(v)) and not is_inf(float(v))


func _int_or(v: Variant, lo: int, hi: int, fallback: int) -> int:
	return clampi(int(v), lo, hi) if _is_num(v) else fallback


func _clean_array(v: Variant, hi: int) -> Array:
	var out: Array = []
	if v is Array and v.size() == R.CELLS:
		for x in v:
			if not _is_num(x):
				return []
			out.append(clampi(int(x), 0, hi))
	return out


func _load() -> void:
	var s := read_data()
	board_no = _int_or(s.get("board_no"), 1, 99999, 1)
	reduced_motion = s.get("reduced_motion", false) == true
	check_go = s.get("check_go", false) == true
	notes_mode = s.get("notes_mode", false) == true
	var c: Variant = s.get("coach", 0 if s.is_empty() else COACH.size())
	coach_step = clampi(int(c), 0, COACH.size()) if _is_num(c) else COACH.size()
	solved = {}
	var done: Variant = s.get("solved", [])
	if done is Array:
		for n in done:
			if _is_num(n):
				solved[clampi(int(n), 1, 99999)] = true
	progress = {}
	var prog: Variant = s.get("progress", {})
	if prog is Dictionary:
		for k in prog:
			var e: Variant = prog[k]
			if str(k).is_valid_int() and e is Dictionary:
				var v := _clean_array(e.get("v"), 9)
				var nt := _clean_array(e.get("n"), 511)
				if not v.is_empty() and not nt.is_empty():
					progress[int(k)] = {"v": v, "n": nt}
	pending = s.get("game")


func snapshot() -> Dictionary:
	return {"undo": _pack(undo_stack), "redo": _pack(redo_stack)}


func _pack(stack: Array) -> Array:
	return stack.slice(maxi(0, stack.size() - UNDO_CAP))


func _unpack(v: Variant) -> Array:
	var out: Array = []
	if v is Array:
		for entry in v:
			var changes: Array = []
			if entry is Array:
				for t in entry:
					if t is Array and t.size() == 3 and _is_num(t[0]) and _is_num(t[1]) and _is_num(t[2]):
						changes.append([clampi(int(t[0]), 0, 80), clampi(int(t[1]), 0, 9), clampi(int(t[2]), 0, 511)])
			if not changes.is_empty():
				out.append(changes)
	return out


## Resumes the board that was open. The puzzle itself is rebuilt from its number.
func _restore(g: Dictionary) -> bool:
	if not _open(board_no):
		return false
	undo_stack = _unpack(g.get("undo"))
	redo_stack = _unpack(g.get("redo"))
	_after_open()
	return true


func persist() -> void:
	progress[board_no] = {"v": vals.duplicate(), "n": notes.duplicate()}
	var prog := {}
	for k in progress:
		if progress[k]["v"] != _zeros():
			prog[str(k)] = progress[k]
	var done: Array = solved.keys()
	save_data({"board_no": board_no, "reduced_motion": reduced_motion, "check_go": check_go, "notes_mode": notes_mode,
		"coach": coach_step, "solved": done, "progress": prog, "game": snapshot()})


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
	if f == null or f.get_length() > 900000:
		return {}
	var v: Variant = JSON.parse_string(f.get_as_text())
	if v is Dictionary and v.get("version") == 1 and v.get("state") is Dictionary:
		return v["state"]
	return {}


func _zeros() -> Array:
	var z: Array = []
	z.resize(R.CELLS)
	z.fill(0)
	return z


# ── build ───────────────────────────────────────────────────────────────────
func _ghost(text: String, a11y: String, w: float) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = a11y
	b.custom_minimum_size = Vector2(w, 50)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var pad_v := Vector4(8, 6, 8, 6)
	Look.dress(b, {"normal": Look.box(Color(0, 0, 0, 0), 24, P.INK_SOFT, 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad_v),
		"hover": Look.box(P.PAPER_DEEP, 24, P.INK, 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad_v),
		"pressed": Look.box(P.VIOLET, 24, P.VIOLET_DEEP, 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad_v),
		"disabled": Look.box(Color(0, 0, 0, 0), 24, P.LINE, 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad_v),
		"focus": Look.focus_ring(P.VIOLET_DEEP, 24), "ink": P.INK, "ink_disabled": P.INK_SOFT}, f_ui_bold, 18)
	b.add_theme_color_override("font_pressed_color", P.ON_VIOLET)
	b.add_theme_color_override("font_hover_pressed_color", P.ON_VIOLET)
	return b


func _tool(kind: String, text: String, a11y: String, toggle: bool = false) -> Button:
	var b: Button = ToolButton.new()
	b.kind = kind
	b.icon_font = f_num
	b.text = text
	b.accessibility_name = a11y
	b.toggle_mode = toggle
	b.custom_minimum_size = Vector2(60, 60)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pad_v := Vector4(2, 28, 2, 2)
	var normal := Look.key(P.PAPER_DEEP, 14, P.INK_SOFT, 3)
	var hover := Look.key(P.CELL, 14, P.INK, 3)
	for sb in [normal, hover]:
		(sb as StyleBoxFlat).content_margin_left = pad_v.x
		(sb as StyleBoxFlat).content_margin_right = pad_v.z
		(sb as StyleBoxFlat).content_margin_top = pad_v.y
		(sb as StyleBoxFlat).content_margin_bottom = pad_v.w
	var pressed := Look.box(P.VIOLET, 14, P.VIOLET_DEEP, 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad_v)
	Look.dress(b, {"normal": normal, "hover": hover, "pressed": pressed,
		"disabled": Look.box(P.PAPER, 14, P.LINE, 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad_v),
		"focus": Look.focus_ring(P.VIOLET_DEEP, 14), "ink": P.INK, "ink_disabled": P.INK_SOFT}, f_ui_bold, 16)
	b.add_theme_color_override("font_pressed_color", P.ON_VIOLET)
	b.add_theme_color_override("font_hover_pressed_color", P.ON_VIOLET)
	return b


func _num_key(text: String, a11y: String) -> Button:
	var b: Button = NumKey.new()
	b.text = text
	b.accessibility_name = a11y
	b.custom_minimum_size = Vector2(52, 52)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pad_v := Vector4(6, 4, 6, 4)
	var normal := Look.key(P.CELL, 12, P.INK_SOFT, 3)
	var hover := Look.key(P.HILITE_SOFT, 12, P.INK, 3)
	for sb in [normal, hover]:
		(sb as StyleBoxFlat).content_margin_left = pad_v.x
		(sb as StyleBoxFlat).content_margin_right = pad_v.z
	Look.dress(b, {"normal": normal, "hover": hover,
		"pressed": Look.box(P.VIOLET, 12, P.VIOLET_DEEP, 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad_v),
		"disabled": Look.box(P.PAPER, 12, P.LINE, 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad_v),
		"focus": Look.focus_ring(P.VIOLET_DEEP, 12), "ink": P.INK, "ink_disabled": P.INK_SOFT}, f_num, 26)
	b.add_theme_color_override("font_pressed_color", P.ON_VIOLET)
	b.add_theme_color_override("font_hover_pressed_color", P.ON_VIOLET)
	return b


func primary_button(text: String, a11y: String) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = a11y
	b.custom_minimum_size = Vector2(120, 56)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pad_v := Vector4(12, 6, 12, 6)
	var normal := Look.key(P.VIOLET, 14, P.VIOLET_DEEP, 4)
	normal.content_margin_left = pad_v.x
	normal.content_margin_right = pad_v.z
	Look.dress(b, {"normal": normal, "hover": Look.key(P.VIOLET.lightened(0.1), 14, P.VIOLET_DEEP, 4),
		"pressed": Look.box(P.VIOLET_DEEP, 14, P.VIOLET_DEEP, 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad_v),
		"focus": Look.focus_ring(P.INK, 14), "ink": P.ON_VIOLET}, f_ui_bold, 19)
	return b


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = P.PAPER
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	Look.texture_layer(self, Look.grain(P.INK, 0.07, 128, 53))
	scroll = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	margin = MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 10)
	scroll.add_child(margin)
	page = VBoxContainer.new()
	page.add_theme_constant_override("separation", 6)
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
	var title := Look.label(titles, "Killer Sudoku Table", f_title, 20, P.INK, HORIZONTAL_ALIGNMENT_LEFT, true)
	title.accessibility_name = "Killer Sudoku Table"
	title_sub = Look.label(titles, "", f_ui_bold, 16, P.INK_SOFT, HORIZONTAL_ALIGNMENT_LEFT, true)
	help_btn = _ghost("?", "Help", 50)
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
	var lift := Control.new()
	lift.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lift.size_flags_stretch_ratio = 0.35
	lift.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(lift)
	board = Board.new()
	board.host = self
	board.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	board.custom_minimum_size = Vector2(300, 300)
	board.cell_pressed.connect(select)
	board.move_requested.connect(_move_sel)
	page.add_child(board)
	status = Look.label(page, "", f_ui_bold, 18, P.INK, HORIZONTAL_ALIGNMENT_CENTER, true)
	status.custom_minimum_size.y = 28
	status.accessibility_name = "Status"
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.size_flags_stretch_ratio = 0.65
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(spacer)
	tools_row = HBoxContainer.new()
	tools_row.add_theme_constant_override("separation", 6)
	page.add_child(tools_row)
	undo_btn = _tool("undo", "Undo", "Undo")
	undo_btn.pressed.connect(func() -> void:
		motion.press(undo_btn)
		undo())
	tools_row.add_child(undo_btn)
	redo_btn = _tool("redo", "Redo", "Redo")
	redo_btn.pressed.connect(func() -> void:
		motion.press(redo_btn)
		redo())
	tools_row.add_child(redo_btn)
	notes_btn = _tool("pencil", "Notes", "Notes", true)
	notes_btn.toggled.connect(_on_notes_toggled)
	tools_row.add_child(notes_btn)
	hint_btn = _tool("bulb", "Hint", "Hint")
	hint_btn.pressed.connect(func() -> void:
		motion.press(hint_btn)
		give_hint())
	tools_row.add_child(hint_btn)
	pad = GridContainer.new()
	pad.columns = 5
	pad.add_theme_constant_override("h_separation", 6)
	pad.add_theme_constant_override("v_separation", 6)
	page.add_child(pad)
	for d in range(1, 10):
		var k := _num_key(str(d), "Number %d" % d)
		k.pressed.connect(func() -> void:
			motion.press(k)
			enter_digit(d))
		pad.add_child(k)
		keys.append(k)
	erase_key = _num_key("", "Erase")
	erase_key.pressed.connect(func() -> void:
		motion.press(erase_key)
		erase())
	erase_key.draw.connect(func() -> void:
		var Icons := preload("res://scripts/icons.gd")
		var u := minf(erase_key.size.x, erase_key.size.y) * 0.62
		Icons.draw(erase_key, "erase", Rect2((erase_key.size - Vector2(u, u)) / 2.0, Vector2(u, u)), f_num, P.INK if not erase_key.disabled else P.INK_SOFT, P.VIOLET))
	pad.add_child(erase_key)
	solved_bar = HBoxContainer.new()
	solved_bar.add_theme_constant_override("separation", 8)
	solved_bar.visible = false
	page.add_child(solved_bar)
	boards_btn = _ghost("Boards", "Boards", 110)
	boards_btn.custom_minimum_size.y = 56
	boards_btn.pressed.connect(func() -> void:
		motion.press(boards_btn)
		sheets.open_boards())
	solved_bar.add_child(boards_btn)
	next_btn = primary_button("Next board", "Next board")
	next_btn.pressed.connect(func() -> void:
		motion.press(next_btn)
		next_board())
	solved_bar.add_child(next_btn)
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


## Sizes the board to the room left by the header, status line, tools and number pad.
func _fit_again() -> void:
	_fit_page()


func _fit_page() -> void:
	if scroll == null or margin == null or board == null:
		return
	# Measure from this control, not the scroll: the scroll's own size can be held open by
	# the board's minimum width after the window shrinks.
	var room_w := size.x - scroll.offset_left + scroll.offset_right
	var room_h := size.y - scroll.offset_top + scroll.offset_bottom
	margin.custom_minimum_size.y = maxf(0.0, room_h)
	var avail_w := room_w - 16.0
	# Everything that is not the board, measured from the live layout.
	var rest := page.get_combined_minimum_size().y - board.custom_minimum_size.y + 16.0
	var avail_h := room_h - rest
	var side := clampf(minf(avail_w, avail_h), 270.0, 640.0)
	if absf(side - board.custom_minimum_size.x) > 0.5:
		board.custom_minimum_size = Vector2(side, side)
		_fit_again.call_deferred()
	board.queue_redraw()
	solved_bar.custom_minimum_size.y = 60.0 + 6.0 + 2.0 * 52.0 + 6.0


# ── board lifecycle ─────────────────────────────────────────────────────────
## Loads board n and any saved progress. False if the puzzle could not be built.
func _open(n: int) -> bool:
	var pz := J.puzzle(n)
	if pz.is_empty():
		return false
	board_no = n
	p = pz
	vals = _zeros()
	notes = _zeros()
	var saved: Variant = progress.get(n)
	if saved is Dictionary:
		var v: Array = saved["v"]
		var nt: Array = saved["n"]
		# Only keep progress that still agrees with the puzzle's cages (no digit outside 1..9).
		vals = v.duplicate()
		notes = nt.duplicate()
	return true


func _after_open() -> void:
	_anchors = {}
	for cells in R.cage_cells(p):
		_anchors[R.anchor(cells)] = true
	sel = -1
	hint = {}
	note = ""
	show_errors = false
	celebrated = R.is_solved(p, vals)
	sheets.close_sheets()
	_coach_target()
	persist()
	render()


func start_board(n: int) -> void:
	if not _open(n):
		_open(1)
	undo_stack.clear()
	redo_stack.clear()
	why_text = ""
	_after_open()


func next_board() -> void:
	progress[board_no] = {"v": vals.duplicate(), "n": notes.duplicate()}
	var n := board_no + 1
	# Skip ahead to the next board not yet solved, within the journey.
	var guard := 0
	while solved.has(n) and guard < 200:
		n += 1
		guard += 1
	goto_board(n)


func goto_board(n: int) -> void:
	progress[board_no] = {"v": vals.duplicate(), "n": notes.duplicate()}
	sheets.close_sheets()
	start_board(clampi(n, 1, 99999))


func restart_board() -> void:
	progress.erase(board_no)
	solved.erase(board_no)
	sheets.close_sheets()
	start_board(board_no)


func is_anchor(i: int) -> bool:
	return _anchors.has(i)


func wrong_cells() -> Array:
	if p.is_empty() or not (check_go or show_errors):
		return []
	return R.mistakes(p, vals)


func is_done() -> bool:
	return not p.is_empty() and R.is_solved(p, vals)


func filled() -> int:
	var n := 0
	for v in vals:
		if int(v) != 0:
			n += 1
	return n


# ── coach ───────────────────────────────────────────────────────────────────
## On a fresh first board the coach lights a lone-number square to start on.
func _coach_target() -> void:
	if coach_step != 0 or p.is_empty() or filled() > 0:
		return
	var lone := -1
	for cells in R.cage_cells(p):
		if (cells as Array).size() == 1:
			lone = cells[0]
			break
	if lone >= 0:
		hint = {"cell": lone, "marks": [], "kind": "coach", "text": ""}


# ── input ───────────────────────────────────────────────────────────────────
func select(i: int) -> void:
	if i < 0 or i >= R.CELLS or p.is_empty():
		return
	sel = i
	note = ""
	if hint.get("kind", "") == "coach":
		hint = {}
	if coach_step == 0:
		coach_step = 1
	Feedback.play("tap", self)
	render()


func _move_sel(dr: int, dc: int) -> void:
	var base := sel if sel >= 0 else 40
	select(clampi(base / 9 + dr, 0, 8) * 9 + clampi(base % 9 + dc, 0, 8))


func _refuse(message: String) -> void:
	note = message
	Feedback.play("error", self)
	render()


func _on_notes_toggled(on: bool) -> void:
	notes_mode = on
	note = ""
	Feedback.play("tap", self)
	persist()
	render()


func set_notes_mode(on: bool) -> void:
	notes_btn.set_pressed_no_signal(on)
	_on_notes_toggled(on)


func enter_digit(d: int) -> void:
	if is_done() or p.is_empty():
		return
	if sel < 0:
		_refuse("Tap a square first.")
		return
	if notes_mode:
		if int(vals[sel]) != 0:
			_refuse("Erase the number to add notes.")
			return
		_toggle_note(sel, d)
		return
	if int(vals[sel]) == d:
		erase()
		return
	_place(sel, d)


func _toggle_note(cell: int, d: int) -> void:
	var before := [[cell, int(vals[cell]), int(notes[cell])]]
	notes[cell] = int(notes[cell]) ^ (1 << (d - 1))
	_record(before)
	hint = {}
	note = ""
	show_errors = false
	Feedback.play("tap", self)
	persist()
	render()


func _place(cell: int, d: int) -> void:
	var before: Array = [[cell, int(vals[cell]), int(notes[cell])]]
	vals[cell] = d
	notes[cell] = 0
	var b := 1 << (d - 1)
	for q in R.peers()[cell]:
		if int(vals[q]) == 0 and (int(notes[q]) & b) != 0:
			before.append([q, int(vals[q]), int(notes[q])])
			notes[q] = int(notes[q]) & ~b
	for cells in R.cage_cells(p):
		if (cells as Array).has(cell):
			for q in cells:
				if q != cell and int(vals[q]) == 0 and (int(notes[q]) & b) != 0 and not before.any(func(t: Array) -> bool: return t[0] == q):
					before.append([q, int(vals[q]), int(notes[q])])
					notes[q] = int(notes[q]) & ~b
	_record(before)
	hint = {}
	note = ""
	show_errors = false
	if coach_step <= 1:
		coach_step = 2
	elif coach_step == 2:
		coach_step = COACH.size()
	var bad := int(p["solution"][cell]) != d
	if bad and check_go:
		note = "That number does not fit."
		Feedback.play("error", self)
	else:
		Feedback.play("place", self)
	board.pop(cell)
	_after_move()


func erase() -> void:
	if p.is_empty() or is_done():
		return
	if sel < 0:
		_refuse("Tap a square first.")
		return
	if int(vals[sel]) == 0 and int(notes[sel]) == 0:
		_refuse("Nothing to erase here.")
		return
	_record([[sel, int(vals[sel]), int(notes[sel])]])
	vals[sel] = 0
	notes[sel] = 0
	hint = {}
	note = ""
	show_errors = false
	Feedback.play("tap", self)
	_after_move()


func _record(before: Array) -> void:
	undo_stack.append(before)
	if undo_stack.size() > UNDO_CAP:
		undo_stack.pop_front()
	redo_stack.clear()


func _swap(from: Array, to: Array) -> void:
	var entry: Array = from.pop_back()
	var now: Array = []
	for t in entry:
		now.append([t[0], int(vals[t[0]]), int(notes[t[0]])])
		vals[t[0]] = t[1]
		notes[t[0]] = t[2]
	to.append(now)
	if not entry.is_empty():
		sel = entry[0][0]
	hint = {}
	note = ""
	show_errors = false
	Feedback.play("tap", self)
	persist()
	render()


func can_undo() -> bool:
	return not undo_stack.is_empty() and not is_done()


func can_redo() -> bool:
	return not redo_stack.is_empty() and not is_done()


func undo() -> void:
	if can_undo():
		_swap(undo_stack, redo_stack)


func redo() -> void:
	if can_redo():
		_swap(redo_stack, undo_stack)


func _after_move() -> void:
	if R.is_solved(p, vals):
		solved[board_no] = true
		sel = -1
		persist()
		render()
		_celebrate.call_deferred()
		return
	if R.is_full(vals):
		show_errors = true
		note = "Some numbers are wrong."
	persist()
	render()


func _celebrate() -> void:
	celebrated = true
	sheets.show_solved()


# ── hints ───────────────────────────────────────────────────────────────────
func give_hint() -> void:
	if p.is_empty() or is_done():
		return
	var kind: String = hint.get("kind", "")
	if kind != "" and kind != "coach" and kind != "wrong" and hint.has("digit"):
		# Second tap: fill it in.
		var c: int = hint["cell"]
		var d: int = hint["digit"]
		sel = c
		var was := notes_mode
		notes_mode = false
		notes_btn.set_pressed_no_signal(false)
		_place(c, d)
		notes_mode = was
		notes_btn.set_pressed_no_signal(was)
		return
	var bad := R.mistakes(p, vals)
	if not bad.is_empty():
		var cell: int = bad[0]
		hint = {"cell": cell, "marks": [], "kind": "wrong", "text": "This %d is wrong. Erase it and try again." % int(vals[cell])}
	else:
		hint = L.step(p, vals, 2)
		if hint.is_empty():
			hint = _fallback_hint()
	if hint.is_empty():
		return
	why_text = hint["text"]
	sel = hint["cell"]
	note = ""
	Feedback.play("tap", self)
	render()


## When no human deduction is found, name the square with the fewest candidates.
func _fallback_hint() -> Dictionary:
	var cand := L.candidates(p, vals)
	var best := -1
	var best_n := 10
	for i in R.CELLS:
		if int(vals[i]) == 0 and R.pop(cand[i]) < best_n:
			best_n = R.pop(cand[i])
			best = i
	if best < 0:
		return {}
	var d := int(p["solution"][best])
	return {"cell": best, "digit": d, "kind": "solution", "tier": 3, "marks": [],
		"text": "Every other number here breaks a rule somewhere, so this is %d." % d}


# ── render ──────────────────────────────────────────────────────────────────
func status_text() -> String:
	if is_done():
		return "Board solved."
	if note != "":
		return note
	var kind: String = hint.get("kind", "")
	if not wrong_cells().is_empty() and kind == "":
		return "A slashed number does not fit."
	if kind == "wrong":
		return "A number is wrong. Erase it."
	if kind == "coach":
		return COACH[0]
	if kind != "":
		return "Lit square is next. Hint again fills it."
	if coach_step < COACH.size():
		return COACH[coach_step]
	if notes_mode:
		return "Pencil on: numbers go in as notes."
	return "%d of 81 filled." % filled()


func render() -> void:
	if not is_inside_tree() or board == null or status == null or p.is_empty():
		return
	title_sub.text = J.label(board_no)
	status.text = status_text()
	var over := is_done()
	tools_row.visible = not over
	pad.visible = not over
	solved_bar.visible = over
	undo_btn.disabled = not can_undo()
	redo_btn.disabled = not can_redo()
	notes_btn.set_pressed_no_signal(notes_mode)
	(notes_btn as ToolButton).lit = notes_mode
	hint_btn.disabled = over
	_refresh_keys()
	board.accessibility_description = _describe_selection()
	board.queue_redraw()
	_fit_again.call_deferred()


func _refresh_keys() -> void:
	for d in range(1, 10):
		var k: Button = keys[d - 1]
		var done := R.count_digit(vals, d) >= 9
		k.disabled = done
		var m := ""
		if done:
			m = "done"
		elif sel >= 0 and int(vals[sel]) == d:
			m = "value"
		elif sel >= 0 and int(vals[sel]) == 0 and (int(notes[sel]) & (1 << (d - 1))) != 0:
			m = "note"
		(k as NumKey).mark = m
		(k as NumKey).mark_ink = P.INK
		k.accessibility_description = "All nine placed" if done else ""


func _describe_selection() -> String:
	if sel < 0:
		return "No square selected."
	var s := "Row %d, column %d. " % [sel / 9 + 1, sel % 9 + 1]
	s += "Number %d. " % int(vals[sel]) if int(vals[sel]) != 0 else "Empty. "
	return s + "Cage total %d." % int(p["sums"][int(p["cage"][sel])])


# ── QA hooks (tests, tools/qa_shot.gd, store capture) ───────────────────────
## Fills `count` cells (in a fixed shuffled order) with their solution digits.
func qa_fill(count: int, seed_no: int = 7) -> void:
	var order: Array = range(R.CELLS)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_no
	for j in range(80, 0, -1):
		var k := rng.randi_range(0, j)
		var t: int = order[j]
		order[j] = order[k]
		order[k] = t
	for n in mini(count, R.CELLS):
		vals[order[n]] = p["solution"][order[n]]
	notes = _zeros()
	undo_stack.clear()
	redo_stack.clear()


## Pencil marks for the empty squares around `cell`, from the real candidates.
func qa_notes(max_cells: int) -> void:
	var cand := L.candidates(p, vals)
	var n := 0
	for i in R.CELLS:
		if int(vals[i]) == 0 and R.pop(cand[i]) <= 4 and n < max_cells:
			notes[i] = int(cand[i])
			n += 1


func qa_mode(mode: String) -> void:
	instant = true
	coach_step = COACH.size()
	notes_mode = false
	check_go = false
	match mode:
		"launch":
			coach_step = 0
			progress.clear()
			solved.clear()
			start_board(1)
		"mid", "help", "menu", "journey", "wrong", "notes", "hint":
			progress.clear()
			start_board(14)
			qa_fill(34)
			qa_notes(14)
			sel = 30
			if mode in ["wrong", "notes", "hint"]:
				pass
			if mode == "wrong":
				check_go = true
				var empties: Array = []
				for i in R.CELLS:
					if int(vals[i]) == 0:
						empties.append(i)
				var cell: int = empties[3]
				vals[cell] = 1 + int(p["solution"][cell]) % 9
			if mode in ["help", "hint"]:
				give_hint()
			if mode == "help":
				sheets.open_help()
			elif mode == "menu":
				sheets.open_menu()
			elif mode == "journey":
				solved = {1: true, 2: true, 3: true, 4: true, 13: true}
				sheets.open_boards()
			elif mode == "notes":
				set_notes_mode(true)
		"large":
			Display.set_large_text(true)
			Display.apply(self)
			progress.clear()
			start_board(14)
			qa_fill(34)
			sel = 30
		"contrast":
			Display.set_high_contrast(true)
			Display.apply(self)
			progress.clear()
			start_board(14)
			qa_fill(34)
			qa_notes(14)
			sel = 30
		"win":
			progress.clear()
			start_board(9)
			qa_fill(R.CELLS - 1)
			var last := 0
			for i in R.CELLS:
				if int(vals[i]) == 0:
					last = i
			sel = last
			enter_digit(int(p["solution"][last]))
	instant = DisplayServer.get_name() == "headless"
	render()
