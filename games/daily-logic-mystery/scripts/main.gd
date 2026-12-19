extends Control
## Daily Logic Mystery — The Casebook. Presentation and flow; deduction rules live in
## rules.gd (frozen). Identity: a manila case file, typed notes, red pencil. See ../DESIGN.md.
## Structure follows games/daily-fill-in/scripts/main.gd.

const R = preload("res://scripts/rules.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Mark = preload("res://scripts/mark.gd")

# ── tokens (DESIGN.md §Visual system) ───────────────────────────────────────
const DESK := Color("#2A2633")
const MANILA := Color("#E6CF9F")
const MANILA_EDGE := Color("#B8995E")
const MANILA_LIT := Color("#F6E7BE")
const PAGE := Color("#FBF6EC")
const PAGE_DEEP := Color("#F1E8D8")
const INK := Color("#22263A")
const VIOLET := Color("#4B3A6B")
const RED_PENCIL := Color("#A3352B")
const WASH := Color("#EEE6F6")
const CONFIRMED := Color("#E2D7F0")
const MUTED := Color("#5E5A66")
const RULE := Color("#CBBFA8")
const SHADOW := Color(0.0, 0.0, 0.0, 0.32)
const CLEAR := Color(0, 0, 0, 0)
# Clue panel: one card is 44 pt plus a 6 pt gap. The panel shows about four cards and the
# next one peeks, so the scroll is visible. Three-person files (four clues) fit exactly.
const CLUE_ROW := 50.0
const CLUE_PEEK := 4.3
const CLUE_SINK := 0.18  # seconds for a struck clue to fade out, re-sort, and fade back in

const SAVE := "user://playtest_v1.json"
const NAME_COL := 72.0
const STATE_WORDS := ["open", "ruled out", "confirmed", "ruled out"]
const COACH := [
	"Tap a square once to rule it out, again to confirm it.",
	"Tap a clue to strike it off once you have used it.",
	"When every row has a confirmed square, the case closes itself.",
]

# ── state ───────────────────────────────────────────────────────────────────
var index := 0
var a: Array = R.blank()
var history: Array = []
var files: Dictionary = {}
var completed: Array = []
var guided: Array = []
var marked: Array = []
var marks_by_case: Dictionary = {}
var excluded: Array = []
var excluded_by_case: Dictionary = {}
var active_group := 0
var sel_p := -1
var sel_v := -1
var last_piece: Array = []
var just_closed := false
var coach_step := 0
var auto_cross := true
var reduced_motion := false
var qa_quiet := false
var note := ""

# ── nodes ───────────────────────────────────────────────────────────────────
var motion := Motion.new()
var page: VBoxContainer
var scroll: ScrollContainer
var f_serif: Font
var f_serif_bold: Font
var f_ui: Font
var f_ui_bold: Font
var f_head: Font
var tab_label: Label
var case_title: Label
var premise: Label
var coach_card: PanelContainer
var coach_label: Label
var coach_btn: Button
var premise_btn: Button
var premise_open := false
var clue_scroll: ScrollContainer
var tab_btns: Array = []
var tab_marks: Array = []
var tab_labels: Array = []
var board_frame: PanelContainer
var board: GridContainer
var heads: Array = []
var cells: Array = []
var cell_marks: Array = []
var clue_list: VBoxContainer
var clue_cards: Array = []
var clue_panels: Array = []
var clue_marks: Array = []
var clue_nums: Array = []
var clue_texts: Array = []
var sink_tween: Tween
var stamp_frame: PanelContainer
var stamp: Label
var closing_how: Label
var last_piece_label: Label
var milestone_label: Label
var summary: Label
var undo_btn: Button
var check_btn: Button
var hint_btn: Button
var sheet_layer: Control
var fx_layer: Control
var cell_px := 60.0

## Quiet lines shown once, on the CASE CLOSED sheet that files a new milestone count.
const MILESTONE_LINES := {
	6: "Six files closed. A quarter of the Casebook.",
	12: "Twelve files closed. Half the Casebook.",
	18: "Eighteen files closed. Three quarters of the Casebook.",
	24: "Every file in the Casebook is closed. Thank you for reading them all.",
}


func puzzle() -> Dictionary:
	return R.catalog()[index]


func _ready() -> void:
	motion.owner = self
	_fonts()
	_load()
	restore_case()
	motion.reduced_motion = reduced_motion
	_build()
	_open_case(false)
	Display.watch(self)
	get_viewport().size_changed.connect(_layout)
	_layout()


func _fonts() -> void:
	f_serif = load("res://fonts/IBMPlexSerif-Regular.ttf")
	f_serif_bold = load("res://fonts/IBMPlexSerif-Bold.ttf")
	f_ui = Look.font("res://fonts/Manrope-Variable.ttf", 600)
	f_ui_bold = Look.font("res://fonts/Manrope-Variable.ttf", 700)
	f_head = Look.font("res://fonts/Manrope-Variable.ttf", 700)
	(f_head as FontVariation).spacing_glyph = -1


# ── persistence ─────────────────────────────────────────────────────────────
func _load() -> void:
	var s := read_data()
	var n_levels := R.catalog().size()
	var i: Variant = s.get("level", -1)
	if (i is int or i is float) and i == int(i) and i >= 0 and i < n_levels:
		index = int(i)
	if s.get("files") is Dictionary:
		for k in s["files"]:
			if not String(k).is_valid_int():
				continue
			var j := int(k)
			if j >= 0 and j < n_levels:
				var board_a := _as_board(s["files"][k], R.catalog()[j]["people"].size())
				if not board_a.is_empty():
					files[str(j)] = board_a
	if not files.has(str(index)):
		var legacy := _as_board(s.get("a"), puzzle()["people"].size())
		if not legacy.is_empty():
			files[str(index)] = legacy
	for field in ["completed", "guided"]:
		if s.get(field) is Array:
			for j in s[field]:
				if (j is int or j is float) and j == int(j) and j >= 0 and j < n_levels:
					var dest: Array = completed if field == "completed" else guided
					if not int(j) in dest:
						dest.append(int(j))
	if s.get("marks") is Dictionary:
		for k in s["marks"]:
			if String(k).is_valid_int() and int(k) >= 0 and int(k) < n_levels and s["marks"][k] is Array:
				var limit: int = R.catalog()[int(k)]["text"].size()
				marks_by_case[str(int(k))] = _int_list(s["marks"][k], limit)
	if s.get("excluded") is Dictionary:
		for k in s["excluded"]:
			if String(k).is_valid_int() and int(k) >= 0 and int(k) < n_levels and s["excluded"][k] is Array:
				var n: int = R.catalog()[int(k)]["people"].size()
				excluded_by_case[str(int(k))] = _int_list(s["excluded"][k], 2 * n * n)
	auto_cross = s.get("auto_cross", true) != false
	reduced_motion = s.get("reduced_motion", false) == true
	var c: Variant = s.get("coach", 0 if s.is_empty() else COACH.size())
	coach_step = clampi(int(c), 0, COACH.size()) if (c is int or c is float) else COACH.size()


func _as_board(v: Variant, n: int) -> Array:
	if not v is Array or v.size() != 2:
		return []
	var out: Array = []
	for g in v:
		if not g is Array or g.size() != n:
			return []
		var row: Array = []
		for x in g:
			if not (x is int or x is float) or x != int(x):
				return []
			row.append(int(x))
		out.append(row)
	return out if R.valid(out, n) else []


func _int_list(v: Array, limit: int) -> Array:
	var clean: Array = []
	for x in v:
		if (x is int or x is float) and x == int(x) and x >= 0 and x < limit and not int(x) in clean:
			clean.append(int(x))
	return clean


func persist() -> void:
	files[str(index)] = a.duplicate(true)
	marks_by_case[str(index)] = marked.duplicate()
	excluded_by_case[str(index)] = excluded.duplicate()
	if R.complete(puzzle(), a) and not index in completed:
		completed.append(index)
		just_closed = true
	save_data({"level": index, "a": a, "files": files, "completed": completed, "guided": guided,
		"marks": marks_by_case, "excluded": excluded_by_case, "coach": coach_step,
		"auto_cross": auto_cross, "reduced_motion": reduced_motion})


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
	if f == null or f.get_length() > 65536:
		return {}
	var v: Variant = JSON.parse_string(f.get_as_text())
	if v is Dictionary and v.get("version") == 1 and v.get("state") is Dictionary:
		return v["state"]
	return {}


# ── layout ──────────────────────────────────────────────────────────────────
func _build() -> void:
	var bg := ColorRect.new()
	bg.color = DESK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	Look.texture_layer(self, Look.grain(Color.WHITE, 0.03, 128, 11))
	scroll = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 18)
	scroll.add_child(margin)
	page = VBoxContainer.new()
	page.add_theme_constant_override("separation", 10)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(page)
	SafeArea.attach(scroll)
	_build_masthead()
	_build_folder()
	fx_layer = _layer()
	sheet_layer = _layer()


func _layer() -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	return c


func _inset(c: Control, px: float) -> void:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.offset_left = px
	c.offset_top = px
	c.offset_right = -px
	c.offset_bottom = -px


func _build_masthead() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	var title := Look.label(row, "Daily Logic Mystery", f_serif_bold, 22, MANILA)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title.accessibility_name = "Daily Logic Mystery, The Casebook"
	_text_button(row, "Menu", _open_menu, MANILA)


func _build_folder() -> void:
	var folder := PanelContainer.new()
	folder.add_theme_stylebox_override("panel", Look.box(MANILA, 18, MANILA_EDGE, 1, SHADOW, 16, Vector2(0, 8), Vector4(4, 0, 4, 4)))
	page.add_child(folder)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	folder.add_child(col)
	var tab_row := HBoxContainer.new()
	col.add_child(tab_row)
	var tab := PanelContainer.new()
	var tab_sb := Look.box(MANILA, 12, MANILA_EDGE, 1, CLEAR, 0, Vector2.ZERO, Vector4(14, 6, 14, 6))
	tab_sb.corner_radius_bottom_left = 0
	tab_sb.corner_radius_bottom_right = 0
	tab_sb.border_width_bottom = 0
	tab.add_theme_stylebox_override("panel", tab_sb)
	tab.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	tab_row.add_child(tab)
	tab_label = Look.label(tab, "CASE FILE 01", f_ui_bold, 16, INK, HORIZONTAL_ALIGNMENT_LEFT, false)
	tab_label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var sheet := PanelContainer.new()
	sheet.add_theme_stylebox_override("panel", Look.box(PAGE, 14, MANILA_EDGE, 1, CLEAR, 0, Vector2.ZERO, Vector4(8, 8, 8, 8)))
	col.add_child(sheet)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 3)
	sheet.add_child(body)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	body.add_child(head)
	case_title = Look.label(head, "", f_serif_bold, 24, VIOLET)
	case_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	premise_btn = _text_button(head, "Case notes", _toggle_premise, VIOLET)
	premise_btn.custom_minimum_size = Vector2(0, 44)
	premise = Look.label(body, "", f_serif, 18, INK)
	premise.max_lines_visible = 2
	premise.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_build_clue_box(body)
	_build_tabs(body)
	_build_board_frame(body)
	_build_actions(body)
	_build_strip(body)


func _build_clue_box(parent: Node) -> void:
	Look.label(parent, "CLUES", f_ui_bold, 16, MUTED)
	clue_scroll = ScrollContainer.new()
	clue_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	clue_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(clue_scroll)
	clue_list = VBoxContainer.new()
	clue_list.add_theme_constant_override("separation", 6)
	clue_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clue_scroll.add_child(clue_list)
	clue_list.resized.connect(_fit_clue_panel)


## Coach strip and status share one slot at the foot of the folder: a coaching tip
## with "Got it" while coaching, otherwise the last action's note.
func _build_strip(parent: Node) -> void:
	coach_card = PanelContainer.new()
	coach_card.custom_minimum_size.y = 48
	parent.add_child(coach_card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	coach_card.add_child(row)
	coach_label = Look.label(row, "", f_ui, 16, INK)
	coach_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	coach_btn = _text_button(row, "Got it", _advance_coach, VIOLET)
	coach_btn.custom_minimum_size = Vector2(64, 44)


func _build_tabs(parent: Node) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	for g in 2:
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 48)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(select_group.bind(g))
		row.add_child(b)
		var content := HBoxContainer.new()
		content.add_theme_constant_override("separation", 8)
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(content)
		_inset(content, 10)
		var m := Mark.new()
		m.custom_minimum_size = Vector2(18, 18)
		m.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		content.add_child(m)
		var l := Look.label(content, "", f_ui_bold, 16, INK)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tab_btns.append(b)
		tab_marks.append(m)
		tab_labels.append(l)


func _build_board_frame(parent: Node) -> void:
	board_frame = PanelContainer.new()
	board_frame.add_theme_stylebox_override("panel", Look.box(INK, 6, INK, 0, SHADOW, 10, Vector2(0, 4), Vector4(2, 2, 2, 2)))
	parent.add_child(board_frame)
	board = GridContainer.new()
	board.add_theme_constant_override("h_separation", 2)
	board.add_theme_constant_override("v_separation", 2)
	board_frame.add_child(board)


func _build_actions(parent: Node) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	undo_btn = _action(row, "Undo", undo)
	check_btn = _action(row, "Check", check_case)
	hint_btn = _action(row, "Hint", hint)


func _text_button(parent: Node, text: String, cb: Callable, ink: Color = INK) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(76, 48)
	var clear := Look.box(CLEAR, 10, CLEAR, 0, CLEAR, 0, Vector2.ZERO, Vector4(12, 6, 12, 6))
	Look.dress(b, {"normal": clear, "disabled": clear,
		"hover": Look.box(Color(ink, 0.12), 10, CLEAR, 0, CLEAR, 0, Vector2.ZERO, Vector4(12, 6, 12, 6)),
		"pressed": Look.box(Color(ink, 0.22), 10, CLEAR, 0, CLEAR, 0, Vector2.ZERO, Vector4(12, 6, 12, 6)),
		"focus": Look.focus_ring(ink, 10), "ink": ink, "ink_disabled": MUTED}, f_ui_bold, 17)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _action(parent: Node, text: String, cb: Callable, primary := false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 52)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fill := INK if primary else PAGE
	var ink := PAGE if primary else INK
	Look.dress(b, {
		"normal": Look.key(fill, 12, INK if primary else RULE, 3),
		"hover": Look.key(VIOLET if primary else WASH, 12, VIOLET, 3),
		"pressed": Look.box(VIOLET if primary else MANILA, 12, MANILA_EDGE, 1, CLEAR, 0, Vector2.ZERO, Vector4(12, 8, 12, 8)),
		"disabled": Look.box(PAGE_DEEP, 12, RULE, 1),
		"focus": Look.focus_ring(VIOLET, 12),
		"ink": ink, "ink_disabled": MUTED}, f_ui_bold, 18)
	b.pressed.connect(func() -> void:
		motion.press(b)
		cb.call())
	parent.add_child(b)
	return b


func _head(parent: Node, text: String, min_w: float, left: bool = false) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Look.box(PAGE_DEEP, 0, CLEAR, 0, CLEAR, 0, Vector2.ZERO, Vector4(2, 4, 2, 4)))
	p.custom_minimum_size = Vector2(min_w, 44.0)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(p)
	var l := Look.label(p, text, f_head, 16, INK, HORIZONTAL_ALIGNMENT_LEFT if left else HORIZONTAL_ALIGNMENT_CENTER)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return p


func _layout() -> void:
	var w := get_viewport_rect().size.x
	var n: int = puzzle()["people"].size()
	# Page margins (36) + folder (8) + sheet (16) + board frame (4) + scrollbar slack (8) = 72 px of chrome.
	# Cells cap at 44 px (the touch floor) so a four-person file, with its clue panel and coach tip, fits 414x896 without page scroll.
	cell_px = clampf((minf(w, 560.0) - 72.0 - NAME_COL - 2.0 * n) / n, 40.0, 44.0)
	for k in cells.size():
		(cells[k] as Control).custom_minimum_size = Vector2(cell_px, cell_px)
	for h in heads:
		(h as Control).custom_minimum_size = Vector2(cell_px, 44.0)
	_fit_clue_panel()


## Fixed-height clue panel: the content's height (wrapped clues included) up to about four
## and a third rows. Short files shrink to fit; longer ones scroll inside the panel.
func _fit_clue_panel() -> void:
	clue_scroll.custom_minimum_size.y = minf(clue_list.get_combined_minimum_size().y, CLUE_PEEK * CLUE_ROW)


func _inset_xy(c: Control, x: float, y: float) -> void:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.offset_left = x
	c.offset_top = y
	c.offset_right = -x
	c.offset_bottom = -y


func _open_case(animate: bool) -> void:
	var c := puzzle()
	var n: int = c["people"].size()
	case_title.text = c["title"]
	premise.text = c["intro"]
	_set_premise_open(false)
	tab_label.text = "CASE FILE %02d" % (index + 1)
	_build_board(n)
	_build_clues()
	_layout()
	render()
	if animate:
		motion.slide_swap(board_frame, 1)
		motion.stagger_in(cells)
	if R.complete(c, a):
		_show_closed(true)


func _set_premise_open(open: bool) -> void:
	premise_open = open
	premise.max_lines_visible = -1 if open else 2
	premise_btn.text = "Hide notes" if open else "Case notes"


func _toggle_premise() -> void:
	_set_premise_open(not premise_open)


func _build_board(n: int) -> void:
	for c in board.get_children():
		board.remove_child(c)
		c.queue_free()
	heads.clear()
	cells.clear()
	cell_marks.clear()
	board.columns = n + 1
	_head(board, "Person", NAME_COL, true)
	for v in n:
		heads.append(_head(board, "", cell_px))
	var people: Array = puzzle()["people"]
	for p in n:
		_head(board, people[p], NAME_COL, true)
		for v in n:
			var b := Button.new()
			b.focus_mode = Control.FOCUS_ALL
			b.pressed.connect(tap_cell.bind(p, v))
			board.add_child(b)
			cells.append(b)
			var m := Mark.new()
			b.add_child(m)
			_inset(m, 10)
			cell_marks.append(m)


func _build_clues() -> void:
	_kill_sink()
	for c in clue_list.get_children():
		clue_list.remove_child(c)
		c.queue_free()
	clue_cards.clear()
	clue_panels.clear()
	clue_marks.clear()
	clue_nums.clear()
	clue_texts.clear()
	var texts: Array = puzzle()["text"]
	for i in texts.size():
		# The card grows with its text; the transparent button on top takes the tap.
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(0, 44)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		clue_list.add_child(card)
		var margin := MarginContainer.new()
		for side in ["left", "right"]:
			margin.add_theme_constant_override("margin_" + side, 12)
		for side in ["top", "bottom"]:
			margin.add_theme_constant_override("margin_" + side, 8)
		margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(margin)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		margin.add_child(row)
		var num := Look.label(row, str(i + 1), f_ui_bold, 18, VIOLET, HORIZONTAL_ALIGNMENT_CENTER, false)
		num.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		num.custom_minimum_size.x = 26
		var text := Look.label(row, texts[i], f_serif, 18, INK)
		text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var strike := Mark.new()
		strike.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(strike)
		var b := Button.new()
		b.focus_mode = Control.FOCUS_ALL
		b.pressed.connect(toggle_mark.bind(i))
		card.add_child(b)
		clue_panels.append(card)
		clue_cards.append(b)
		clue_marks.append(strike)
		clue_nums.append(num)
		clue_texts.append(text)

func restore_case() -> void:
	var n: int = puzzle()["people"].size()
	a = files.get(str(index), R.blank(n)).duplicate(true)
	marked = marks_by_case.get(str(index), []).duplicate()
	excluded = excluded_by_case.get(str(index), []).duplicate()
	if R.complete(puzzle(), a) and not index in completed:
		completed.append(index)
	active_group = 0
	sel_p = -1
	sel_v = -1
	history.clear()
	last_piece = []
	just_closed = false


func level(i: int) -> void:
	persist()
	_close_sheets()
	index = posmod(i, R.catalog().size())
	restore_case()
	note = "Case file opened. Every clue matters."
	_open_case(true)
	persist()


## The catalog index that Today's case opens (one per UTC day, cycling through the FILES).
func today_index() -> int:
	return R.CASES.size() + posmod(int(Time.get_unix_time_from_system() / 86400), R.FILES.size())


func daily() -> void:
	level(today_index())


func next_case() -> void:
	for k in range(1, R.catalog().size() + 1):
		var j := posmod(index + k, R.catalog().size())
		if not j in completed:
			level(j)
			return
	level(index + 1)


func snapshot() -> void:
	history.append({"a": a.duplicate(true), "excluded": excluded.duplicate(), "marked": marked.duplicate()})


func code(g: int, p: int, v: int) -> int:
	var n: int = puzzle()["people"].size()
	return g * n * n + p * n + v


## 0 open, 1 pencil ruled out, 2 confirmed, 3 ruled out by auto-cross (shown, not stored).
func _cell_state(g: int, p: int, v: int) -> int:
	if a[g][p] == v:
		return 2
	if code(g, p, v) in excluded:
		return 1
	if auto_cross and (a[g][p] != -1 or a[g].find(v) != -1):
		return 3
	return 0


func _confirmed(g: int) -> int:
	var count := 0
	for x in a[g]:
		if x != -1:
			count += 1
	return count


func _coach_done(step: int) -> void:
	if coach_step == step:
		coach_step += 1


func _advance_coach() -> void:
	if coach_step < COACH.size():
		coach_step += 1
		persist()
		render()


func select_group(g: int) -> void:
	active_group = g
	render()


## Tap cycles open -> ruled out (pencil) -> confirmed -> open.
func tap_cell(p: int, v: int) -> void:
	var g := active_group
	var st := _cell_state(g, p, v)
	var n: int = puzzle()["people"].size()
	motion.press(cells[p * n + v])
	sel_p = p
	sel_v = v
	_coach_done(0)
	match st:
		0:
			toggle_exclusion(g, p, v)
		1, 3:
			choose(g, p, v)
		2:
			clear_choice(g, p)


func choose(g: int, p: int, v: int) -> void:
	if a[g][p] == v:
		return
	snapshot()
	var prior: int = a[g].find(v)
	var before := _confirmed(g)
	a = R.assign(a, g, p, v)
	last_piece = [g, p, v] if R.complete(puzzle(), a) else []
	excluded.erase(code(g, p, v))
	sel_p = p
	sel_v = v
	var n: int = puzzle()["people"].size()
	if R.complete(puzzle(), a):
		note = "Case closed. Every clue agrees."
	elif prior >= 0 and prior != p:
		note = "Moved %s from %s." % [puzzle()["x"][v] if g == 0 else puzzle()["y"][v], puzzle()["people"][prior]]
	else:
		note = "Confirmed. Check it against the clues it touches."
	_coach_done(2)
	persist()
	render()
	motion.pop(cell_marks[p * n + v], 1.0)
	if _confirmed(g) == n and before < n:
		motion.sweep([tab_btns[g]], Color(0.9, 0.85, 1.0))
		Feedback.play("chime", self)
	elif R.complete(puzzle(), a):
		Feedback.play("place", self)
	if R.complete(puzzle(), a):
		_celebrate()


func clear_choice(g: int, p: int) -> void:
	snapshot()
	last_piece = []
	a = a.duplicate(true)
	a[g][p] = -1
	note = "Cleared that choice. Its square is open again."
	persist()
	render()


func toggle_exclusion(g: int, p: int, v: int) -> void:
	if a[g][p] == v:
		note = "Clear the confirmed choice before ruling it out."
		render()
		return
	snapshot()
	var id := code(g, p, v)
	if id in excluded:
		excluded.erase(id)
		note = "Pencil note removed."
	else:
		excluded.append(id)
		note = "Ruled out in pencil. Notes never change the answer."
	persist()
	render()


func undo() -> void:
	if history.is_empty():
		return
	var state: Dictionary = history.pop_back()
	a = state["a"]
	excluded = state["excluded"]
	marked = state["marked"]
	last_piece = []
	note = "Undone."
	persist()
	render()


func toggle_mark(i: int) -> void:
	snapshot()
	if i in marked:
		marked.erase(i)
	else:
		marked.append(i)
	_coach_done(1)
	note = "Clue struck off. It stays readable below." if i in marked else "Clue back in play."
	persist()
	_kill_sink()
	if motion.reduced_motion:
		render()
		if i in marked:
			_wipe(clue_marks[i])
		return
	# Fade the clue out, re-sort it (used clues sink below the open ones), then fade it back in.
	sink_tween = create_tween()
	sink_tween.tween_property(clue_panels[i], "modulate:a", 0.0, CLUE_SINK)
	sink_tween.tween_callback(_finish_mark.bind(i))
	sink_tween.tween_property(clue_panels[i], "modulate:a", 1.0, CLUE_SINK)


func _finish_mark(i: int) -> void:
	render()
	if i in marked:
		_wipe(clue_marks[i])


## Stops a running clue fade and restores every clue card to full opacity.
func _kill_sink() -> void:
	if sink_tween != null and sink_tween.is_valid():
		sink_tween.kill()
	sink_tween = null
	for panel in clue_panels:
		(panel as Control).modulate.a = 1.0


func restart_case() -> void:
	snapshot()
	a = R.blank(puzzle()["people"].size())
	last_piece = []
	marked.clear()
	excluded.clear()
	sel_p = -1
	sel_v = -1
	note = "Fresh case file. Undo brings your marks back."
	persist()
	render()


func check_case() -> void:
	var c := puzzle()
	if R.complete(c, a):
		note = "Case closed. Every clue agrees."
	else:
		var wrong := 0
		var crossed := 0
		for g in 2:
			for p in a[g].size():
				if a[g][p] != -1 and a[g][p] != c["answer"][g][p]:
					wrong += 1
				# Each person has exactly one true value per group, so this counts stored crosses on true matches.
				if code(g, p, c["answer"][g][p]) in excluded:
					crossed += 1
		var parts := PackedStringArray()
		if wrong > 0:
			parts.append("1 confirmed square disagrees with the clues." if wrong == 1 else "%d confirmed squares disagree with the clues." % wrong)
		if crossed > 0:
			parts.append("1 pencil cross rules out a true match." if crossed == 1 else "%d pencil crosses rule out true matches." % crossed)
		if parts.is_empty():
			note = "Every mark fits so far."
		else:
			note = " ".join(parts) + " Reread the clues that touch them."
			motion.shake(board_frame, 3.0)
	render()


func hint() -> void:
	var h := R.deduction(puzzle(), a)
	var c := puzzle()
	if h["kind"] == "conflict":
		note = "No full solution fits your confirmed squares. Review or undo one."
	elif h["kind"] == "solved":
		note = "Every clue already agrees."
	elif h["kind"] in ["direct", "deduced"]:
		active_group = h["group"]
		sel_p = h["person"]
		sel_v = h["value"]
		var option: String = c["x"][h["value"]] if active_group == 0 else c["y"][h["value"]]
		var category: String = c["x_label"] if active_group == 0 else c["y_label"]
		if h["kind"] == "direct":
			note = "Clue %d directly links %s to %s." % [h["clue"] + 1, c["people"][h["person"]], option]
			motion.pulse(clue_panels[h["clue"]])
		else:
			var why := R.supporting_clues(c, a, h["group"], h["person"], h["value"])
			var who: String = c["people"][h["person"]]
			var topic := category.to_lower()
			if why.size() == 1:
				note = "Clue %d leaves only %s for %s's %s." % [why[0] + 1, option, who, topic]
			elif why.size() == 2:
				note = "Clues %d and %d together leave only %s for %s's %s." % [why[0] + 1, why[1] + 1, option, who, topic]
			elif why.size() == 3:
				note = "Clues %d, %d and %d together leave only %s for %s's %s." % [why[0] + 1, why[1] + 1, why[2] + 1, option, who, topic]
			else:
				note = "Together, the clues and your confirmed squares leave only %s for %s's %s." % [option, who, topic]
			if why.size() >= 1 and why.size() <= 3:
				for k in why:
					motion.pulse(clue_panels[k])
		if not index in guided:
			guided.append(index)
		persist()
	else:
		note = "Reread the clues that connect the two tables."
	render()


# ── render ──────────────────────────────────────────────────────────────────
func render() -> void:
	var c := puzzle()
	var n: int = c["people"].size()
	var g := active_group
	var opts: Array = c["x"] if g == 0 else c["y"]
	var done := R.complete(c, a)
	for v in n:
		(heads[v].get_child(0) as Label).text = opts[v]
	for p in n:
		for v in n:
			_style_cell(p, v, n, opts)
	var tab_names: Array = [c["x_label"], c["y_label"]]
	for t in 2:
		var have := _confirmed(t)
		var active: bool = t == g
		(tab_labels[t] as Label).text = "%s  %d of %d" % [tab_names[t], have, n]
		(tab_labels[t] as Label).add_theme_color_override("font_color", INK)
		(tab_marks[t] as Mark).set_kind(Mark.DOT_DONE if have == n else Mark.DOT_OPEN)
		Look.dress(tab_btns[t], {
			"normal": Look.box(WASH if active else PAGE, 12, VIOLET if active else RULE, 2 if active else 1, CLEAR, 0, Vector2.ZERO, Vector4.ZERO),
			"hover": Look.box(PAGE_DEEP, 12, VIOLET, 2, CLEAR, 0, Vector2.ZERO, Vector4.ZERO),
			"pressed": Look.box(MANILA, 12, MANILA_EDGE, 1, CLEAR, 0, Vector2.ZERO, Vector4.ZERO),
			"focus": Look.focus_ring(VIOLET, 12), "ink": INK})
	_render_clues(c)
	_render_strip(done)
	undo_btn.disabled = history.is_empty()
	hint_btn.disabled = done


func _render_strip(done: bool) -> void:
	var coaching := coach_step < COACH.size() and not done
	coach_btn.visible = coaching
	coach_label.text = COACH[coach_step] if coaching else note
	var sb := Look.box(WASH, 12, VIOLET, 1, CLEAR, 0, Vector2.ZERO, Vector4(14, 6, 8, 6)) if coaching \
		else Look.box(CLEAR, 12, CLEAR, 0, CLEAR, 0, Vector2.ZERO, Vector4(8, 4, 8, 4))
	coach_card.add_theme_stylebox_override("panel", sb)


func _style_cell(p: int, v: int, n: int, opts: Array) -> void:
	var k := p * n + v
	var st := _cell_state(active_group, p, v)
	var b: Button = cells[k]
	var m: Mark = cell_marks[k]
	var kinds := [Mark.BLANK, Mark.RULED, Mark.CONFIRMED, Mark.DERIVED]
	m.set_kind(kinds[st])
	m.set_ringed(last_piece.size() == 3 and last_piece[0] == active_group and last_piece[1] == p and last_piece[2] == v and st == 2)
	var lit :=(p == sel_p or v == sel_v) and st != 2
	var fill := CONFIRMED if st == 2 else (WASH if lit else PAGE)
	if p == sel_p and v == sel_v:
		fill = MANILA_LIT
	var plain := Look.box(fill, 0, CLEAR, 0, CLEAR, 0, Vector2.ZERO, Vector4.ZERO)
	Look.dress(b, {"normal": plain, "disabled": plain,
		"hover": Look.box(fill.darkened(0.05), 0, CLEAR, 0, CLEAR, 0, Vector2.ZERO, Vector4.ZERO),
		"pressed": Look.box(MANILA, 0, CLEAR, 0, CLEAR, 0, Vector2.ZERO, Vector4.ZERO),
		"focus": Look.focus_ring(VIOLET, 0)})
	b.accessibility_name = "%s and %s: %s" % [puzzle()["people"][p], opts[v], STATE_WORDS[st]]


func _render_clues(c: Dictionary) -> void:
	var texts: Array = c["text"]
	for i in clue_cards.size():
		var used: bool = i in marked
		var b: Button = clue_cards[i]
		var fill := PAGE_DEEP if used else PAGE
		(clue_panels[i] as PanelContainer).add_theme_stylebox_override("panel", Look.box(fill, 12, RULE, 1, CLEAR, 0, Vector2.ZERO, Vector4.ZERO))
		Look.dress(b, {
			"normal": Look.box(CLEAR, 12, CLEAR, 0, CLEAR, 0, Vector2.ZERO, Vector4.ZERO),
			"hover": Look.box(Color(VIOLET, 0.08), 12, CLEAR, 0, CLEAR, 0, Vector2.ZERO, Vector4.ZERO),
			"pressed": Look.box(Color(MANILA, 0.6), 12, CLEAR, 0, CLEAR, 0, Vector2.ZERO, Vector4.ZERO),
			"focus": Look.focus_ring(VIOLET, 12), "ink": INK})
		var m: Mark = clue_marks[i]
		m.set_kind(Mark.STRIKE if used else Mark.BLANK)
		if not used:
			m.set_progress(0.0)
		(clue_nums[i] as Label).add_theme_color_override("font_color", MUTED if used else VIOLET)
		(clue_texts[i] as Label).add_theme_color_override("font_color", MUTED if used else INK)
		b.accessibility_name = "Clue %d: %s%s" % [i + 1, texts[i], ", used" if used else ""]
	# Open clues first in their number order; struck clues sink to the end, still readable.
	var order: Array = []
	for i in clue_panels.size():
		if not i in marked:
			order.append(i)
	for i in clue_panels.size():
		if i in marked:
			order.append(i)
	for pos in order.size():
		clue_list.move_child(clue_panels[order[pos]], pos)


func _summary_text() -> String:
	var c := puzzle()
	var parts: Array[String] = []
	for p in c["people"].size():
		parts.append("%s: %s, %s" % [c["people"][p], c["x"][a[0][p]], c["y"][a[1][p]]])
	return "; ".join(parts) + "."


func _wipe(m: Mark) -> void:
	if motion.reduced_motion or not is_inside_tree():
		m.set_progress(1.0)
		return
	m.set_progress(0.0)
	create_tween().tween_method(m.set_progress, 0.0, 1.0, 0.18)


# ── completion ceremony ─────────────────────────────────────────────────────
func _celebrate() -> void:
	var instant: bool = motion.reduced_motion or qa_quiet or not is_inside_tree()
	if instant:
		_show_closed(true)
		return
	motion.sweep(cells, Color(1.0, 0.93, 0.7))
	var center := board_frame.get_global_rect().get_center()
	motion.celebrate(fx_layer, center, [MANILA, RED_PENCIL, PAGE, VIOLET])
	Feedback.play("solve", self)
	_show_closed(false)


## CASE CLOSED as a dimmed overlay sheet: stamp, typed summary, and the next-case button.
func _show_closed(instant: bool) -> void:
	milestone_label = null
	var card := _sheet(false)
	stamp_frame = PanelContainer.new()
	stamp_frame.add_theme_stylebox_override("panel", Look.box(Color(RED_PENCIL, 0.04), 8, RED_PENCIL, 3, CLEAR, 0, Vector2.ZERO, Vector4(16, 4, 16, 4)))
	stamp_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	card.add_child(stamp_frame)
	stamp = Look.label(stamp_frame, "CASE CLOSED", f_serif_bold, 34, RED_PENCIL, HORIZONTAL_ALIGNMENT_CENTER, false)
	stamp.accessibility_name = "Case closed"
	closing_how = Look.label(card, "Solved with guidance" if index in guided else "Solved on your own", f_ui_bold, 16, INK, HORIZONTAL_ALIGNMENT_CENTER)
	last_piece_label = null
	if last_piece.size() == 3:
		var lp_option: String = puzzle()["x"][last_piece[2]] if last_piece[0] == 0 else puzzle()["y"][last_piece[2]]
		var lp_text := "Last piece: %s — %s" % [puzzle()["people"][last_piece[1]], lp_option]
		last_piece_label = Look.label(card, lp_text, f_ui_bold, 16, RED_PENCIL, HORIZONTAL_ALIGNMENT_CENTER)
		last_piece_label.accessibility_name = lp_text
	if index == today_index():
		Look.label(card, "Today's case is closed. Tomorrow's file will be waiting in the Casebook.", f_ui, 16, INK, HORIZONTAL_ALIGNMENT_CENTER)
	if just_closed and MILESTONE_LINES.has(completed.size()):
		milestone_label = Look.label(card, MILESTONE_LINES[completed.size()], f_serif, 18, VIOLET, HORIZONTAL_ALIGNMENT_CENTER)
	just_closed = false
	var text := _summary_text()
	summary = Look.label(card, text, f_serif, 18, INK)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	card.add_child(row)
	_action(row, "Review", _close_sheets)
	var nx := _action(row, "Next case", next_case, true)
	(func() -> void:
		if is_instance_valid(nx) and nx.is_inside_tree():
			nx.grab_focus()).call_deferred()
	stamp_frame.rotation_degrees = -6.0
	if instant or motion.reduced_motion or not is_inside_tree():
		return
	stamp_frame.pivot_offset = stamp_frame.get_combined_minimum_size() * 0.5
	stamp_frame.scale = Vector2(1.8, 1.8)
	stamp_frame.modulate.a = 0.0
	summary.visible_ratio = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(stamp_frame, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.12)
	tw.tween_property(stamp_frame, "modulate:a", 1.0, 0.12).set_delay(0.12)
	tw.tween_property(summary, "visible_ratio", 1.0, maxf(0.2, text.length() / 40.0)).set_delay(0.5)


func _close_sheets() -> void:
	for c in sheet_layer.get_children():
		sheet_layer.remove_child(c)
		c.queue_free()
	milestone_label = null
	sheet_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _sheet(bottom: bool) -> VBoxContainer:
	_close_sheets()
	sheet_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(INK, 0.5)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			_close_sheets())
	sheet_layer.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.box(PAGE, 18, MANILA_EDGE, 1, SHADOW, 24, Vector2(0, 8), Vector4(18, 18, 18, 18)))
	if bottom:
		panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
		panel.offset_left = 10
		panel.offset_right = -10
		panel.offset_bottom = -10
	else:
		panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
		panel.grow_vertical = Control.GROW_DIRECTION_BOTH
		panel.custom_minimum_size = Vector2(minf(get_viewport_rect().size.x - 32, 420), 0)
	sheet_layer.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	if not motion.reduced_motion and is_inside_tree():
		panel.modulate.a = 0.0
		create_tween().tween_property(panel, "modulate:a", 1.0, 0.18)
	return v


func _sheet_body(v: VBoxContainer) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(0, minf(get_viewport_rect().size.y * 0.6, 560.0))
	v.add_child(sc)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 12)
	sc.add_child(inner)
	return inner


func _open_casebook() -> void:
	var v := _sheet(true)
	Look.label(v, "The Casebook", f_serif_bold, 28, VIOLET)
	Look.label(v, "%d of %d files closed" % [completed.size(), R.catalog().size()], f_ui_bold, 16, INK)
	var inner := _sheet_body(v)
	var today := today_index()
	_action(inner, "Today's case · %02d %s" % [today + 1, R.catalog()[today]["title"]], daily, true)
	var g := VBoxContainer.new()
	g.add_theme_constant_override("separation", 8)
	inner.add_child(g)
	for i in R.catalog().size():
		var title: String = R.catalog()[i]["title"]
		var done: bool = i in completed
		var is_today: bool = i == today
		var b := Button.new()
		b.text = "%02d   %s%s%s" % [i + 1, title, "   ·   Closed" if done else "", "   ·   Today" if is_today else ""]
		b.custom_minimum_size = Vector2(0, 52)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var ink := PAGE if done else INK
		Look.dress(b, {
			"normal": Look.key(INK if done else PAGE, 10, INK if done else RULE, 2),
			"hover": Look.key(VIOLET if done else WASH, 10, VIOLET, 2),
			"pressed": Look.box(VIOLET if done else MANILA, 10, MANILA_EDGE, 1),
			"focus": Look.focus_ring(VIOLET, 10), "ink": ink}, f_ui_bold, 16)
		b.accessibility_name = "Case %d, %s%s%s" % [i + 1, title, ", closed" if done else "", ", today's case" if is_today else ""]
		b.pressed.connect(level.bind(i))
		g.add_child(b)
	_action(v, "Close", _close_sheets)


func _open_menu() -> void:
	var v := _sheet(true)
	Look.label(v, "Menu", f_serif_bold, 28, VIOLET)
	var inner := _sheet_body(v)
	Look.label(inner, "Each person has one option from each table, and each option belongs to one person. Tap a square once to rule it out in pencil, and again to confirm it. With Auto-cross on, a confirmed square rules out the rest of its row and column. Tap a clue to strike it off once used. Hint explains one step; it never fills in the answer.", f_ui, 18, INK)
	var rm := CheckButton.new()
	rm.text = "Reduce motion"
	rm.name = "ReduceMotionToggle"
	rm.button_pressed = reduced_motion
	_switch_style(rm)
	rm.toggled.connect(func(on: bool) -> void:
		reduced_motion = on
		motion.reduced_motion = on
		persist())
	inner.add_child(rm)
	var ac := CheckButton.new()
	ac.text = "Auto-cross"
	ac.name = "AutoCrossToggle"
	ac.button_pressed = auto_cross
	_switch_style(ac)
	ac.toggled.connect(func(on: bool) -> void:
		auto_cross = on
		persist()
		render())
	inner.add_child(ac)
	Feedback.attach_toggles(self)
	_action(inner, "Casebook", _open_casebook)
	_action(inner, "Reset this case", func() -> void:
		_close_sheets()
		restart_case())
	_action(inner, "Replay tips", func() -> void:
		coach_step = 0
		_close_sheets()
		persist()
		render())
	Look.label(inner, "No ads, no account. Plays offline. Sends anonymous usage statistics (you can switch this off).", f_ui, 16, MUTED)
	_action(v, "Close", _close_sheets)


func _switch_style(cb: CheckButton) -> void:
	cb.add_theme_font_override("font", f_ui_bold)
	cb.add_theme_font_size_override("font_size", 18)
	cb.add_theme_color_override("font_color", INK)
	cb.custom_minimum_size.y = 48
	Look.dress_switch(cb, VIOLET, RULE.darkened(0.15), PAGE)


# ── QA hooks (tools/qa_shot.gd, store capture) ──────────────────────────────
func qa_reset(_seed: int) -> void:
	files.clear()
	completed.clear()
	guided.clear()
	marks_by_case.clear()
	excluded_by_case.clear()
	coach_step = COACH.size()
	index = 0
	restore_case()
	note = "Case file opened. Every clue matters."
	_open_case(false)


func qa_play_moves(n: int) -> void:
	var c := puzzle()
	for p in mini(n, c["people"].size()):
		choose(0, p, c["answer"][0][p])


## Screenshot states for capture tools (no effect on play).
func qa_mode(mode: String) -> void:
	match mode:
		"mid":
			qa_reset(0)
			qa_play_moves(1)
			toggle_exclusion(0, 1, 2)
			toggle_mark(0)
		"win", "solved":
			qa_reset(0)
			qa_quiet = true
			var n: int = puzzle()["people"].size()
			for g in 2:
				for p in n:
					choose(g, p, puzzle()["answer"][g][p])
			qa_quiet = false
		"menu":
			_open_menu()
		"casebook":
			_open_casebook()
