extends Control
## Daily Fill-In — The Crossword Room. Presentation + flow; rules live in rules.gd.
## Identity: letterpress newsprint, pencil-and-highlighter. See ../DESIGN.md.

const R = preload("res://scripts/rules.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Look = preload("res://scripts/kit/skin.gd")

# ── tokens (DESIGN.md §Color) ───────────────────────────────────────────────
const NEWSPRINT := Color("#F4EFE4")
const PAPER := Color("#FCFAF5")
const INK := Color("#1C2628")
const GRAPHITE := Color("#55595C")
const RULE := Color("#CFC5B3")
const HIGHLIGHT := Color("#F7DE93")
const HIGHLIGHT_EDGE := Color("#C99A2E")
const VERMILION := Color("#B23F2B")
const SHADOW := Color(0.11, 0.15, 0.16, 0.14)

const SAVE := "user://playtest_v1.json"
const PACK_START := 24
const DAILY_START := 70  # 24 warm-ups + 46 classic editions, then one daily edition per day
const MILESTONES := [10, 25, 50, 100, 200, 300]  # filed-puzzle counts that earn one quiet line on the FILED sheet
const EPOCH := {"year": 2026, "month": 12, "day": 1}  # first daily edition
const WEEKDAYS := ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
const MONTHS := ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
const COACH := [
	"Tap a word below to write it into the highlighted row.",
	"Crossing squares share one letter. Tap any square to choose its row or column.",
	"Stuck? Hint shows which words still fit — it never fills them in for you.",
]

# ── state ───────────────────────────────────────────────────────────────────
var index := 0
var selected := 0
var placed: Array = R.blank()
var undo_stack: Array = []
var solved: Array = []
var boards: Dictionary = {}
var assisted: Array = []
var fit_only := false
var coach_step := 0
var reduced_motion := false
var note := ""
var hint_stage := 0  # 0 = next hint points at a slot; 1 = next hint lists its words
var hint_board: Array = []  # [placed snapshot, slot] captured when step 1 was given
var just_filed := false  # true only from the solve that newly filed this puzzle, until its FILED sheet is shown
var today_offer := false  # launch-only: a back issue is open and today's paper is unsolved; cleared by any move or puzzle switch

# ── nodes ───────────────────────────────────────────────────────────────────
var motion := Motion.new()
var page: VBoxContainer
var scroll: ScrollContainer
var f_display: Font
var f_letter: Font
var f_chip: Font
var f_ui: Font
var f_ui_bold: Font
var dateline: Label
var count_label: Label
var board_frame: PanelContainer
var board_grid: GridContainer
var cells: Array = []
var numbers: Array = []
var slot_label: Label
var bank: GridContainer
var chips: Array = []
var strikes: Array = []
var coach_ok: Button
var coach_card: PanelContainer
var coach_label: Label
var hint_btn: Button
var clear_btn: Button
var undo_btn: Button
var fit_btn: Button
var sheet_layer: Control
var fx_layer: Control
var cell_px := 58.0


func puzzle() -> Dictionary:
	return R.catalog()[index]


func _ready() -> void:
	motion.owner = self
	_fonts()
	_load()
	motion.reduced_motion = reduced_motion
	_build()
	_open_puzzle(false)
	today_offer = should_offer_today()
	render()
	Display.watch(self)
	get_viewport().size_changed.connect(_layout)
	_layout()


func _fonts() -> void:
	f_display = Look.font("res://fonts/Fraunces-Variable.ttf", 760, {"opsz": 144, "SOFT": 30, "WONK": 1})
	f_letter = Look.font("res://fonts/Fraunces-Variable.ttf", 620, {"opsz": 72, "SOFT": 0})
	f_chip = Look.font("res://fonts/Fraunces-Variable.ttf", 560, {"opsz": 36, "SOFT": 20})
	(f_chip as FontVariation).spacing_glyph = 2
	f_ui = load("res://fonts/AtkinsonHyperlegible-Regular.ttf")
	f_ui_bold = load("res://fonts/AtkinsonHyperlegible-Bold.ttf")


# ── persistence ─────────────────────────────────────────────────────────────
func _load() -> void:
	var s := read_data()
	var n_levels := R.catalog().size()
	var i: Variant = s.get("level", -1)
	if (i is int or i is float) and i == int(i) and i >= 0 and i < n_levels:
		index = int(i)
	if s.get("boards") is Dictionary:
		for k in s["boards"]:
			if String(k).is_valid_int():
				var n := int(k)
				var a: Variant = s["boards"][k]
				if n >= 0 and n < n_levels and a is Array and not R.board(R.catalog()[n], a).is_empty():
					boards[str(n)] = _ints(a)
	if s.get("placed") is Array and not R.board(puzzle(), s["placed"]).is_empty() and not boards.has(str(index)):
		boards[str(index)] = _ints(s["placed"])
	for key in ["solved", "assisted"]:
		if s.get(key) is Array:
			for n in s[key]:
				if (n is int or n is float) and n == int(n) and n >= 0 and n < n_levels:
					var arr: Array = solved if key == "solved" else assisted
					if not int(n) in arr:
						arr.append(int(n))
	fit_only = s.get("fit_only", false) == true
	reduced_motion = s.get("reduced_motion", false) == true
	var c: Variant = s.get("coach", 0 if s.is_empty() else COACH.size())
	coach_step = clampi(int(c), 0, COACH.size()) if (c is int or c is float) else COACH.size()


## JSON numbers load as floats; board cells must be ints so `-1 in placed` and
## `i in placed` work (otherwise a half-filled board reads as complete).
static func _ints(a: Array) -> Array:
	var out: Array = []
	for x in a:
		out.append(int(x))
	return out


func persist() -> void:
	boards[str(index)] = placed.duplicate()
	if R.complete(puzzle(), placed) and not index in solved:
		solved.append(index)
		just_filed = true
	save_data({"level": index, "placed": placed, "boards": boards, "solved": solved,
		"assisted": assisted, "fit_only": fit_only, "coach": coach_step, "reduced_motion": reduced_motion})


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
	if f == null or f.get_length() > 131072:
		return {}
	var v: Variant = JSON.parse_string(f.get_as_text())
	if v is Dictionary and v.get("version") == 1 and v.get("state") is Dictionary:
		return v["state"]
	return {}


# ── layout ──────────────────────────────────────────────────────────────────
func _build() -> void:
	var bg := ColorRect.new()
	bg.color = NEWSPRINT
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	Look.texture_layer(self, Look.grain(INK, 0.045, 128, 11))
	scroll = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 18)
	scroll.add_child(margin)
	page = VBoxContainer.new()
	page.add_theme_constant_override("separation", 10)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(page)
	SafeArea.attach(scroll)
	_build_masthead()
	_build_board()
	_build_bank()
	_build_actions()
	fx_layer = _layer()
	sheet_layer = _layer()


func _layer() -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	return c


func _build_masthead() -> void:
	var title := Look.label(page, "Daily Fill-In", f_display, 36, INK, HORIZONTAL_ALIGNMENT_CENTER)
	title.accessibility_name = "Daily Fill-In, The Crossword Room"
	page.add_child(_double_rule())
	var ears := HBoxContainer.new()
	ears.add_theme_constant_override("separation", 4)
	page.add_child(ears)
	_text_button(ears, "Archive", _open_archive).custom_minimum_size.x = 0
	dateline = Look.label(ears, "", f_ui_bold, 16, GRAPHITE, HORIZONTAL_ALIGNMENT_CENTER)
	dateline.uppercase = true
	dateline.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_text_button(ears, "Menu", _open_menu).custom_minimum_size.x = 0


func _double_rule() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	for h in [3, 1]:
		var r := ColorRect.new()
		r.color = INK
		r.custom_minimum_size = Vector2(0, h)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(r)
	return v


func _build_board() -> void:
	var center := CenterContainer.new()
	page.add_child(center)
	board_frame = PanelContainer.new()
	board_frame.add_theme_stylebox_override("panel", Look.box(INK, 6, INK, 0, SHADOW, 14, Vector2(0, 6), Vector4(3, 3, 3, 3)))
	center.add_child(board_frame)
	board_grid = GridContainer.new()
	board_grid.columns = 5
	board_grid.add_theme_constant_override("h_separation", 2)
	board_grid.add_theme_constant_override("v_separation", 2)
	board_frame.add_child(board_grid)
	for p in 25:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_ALL
		b.add_theme_font_override("font", f_letter)
		b.pressed.connect(tap_cell.bind(p))
		board_grid.add_child(b)
		cells.append(b)
		var num := Label.new()
		num.add_theme_font_override("font", f_ui_bold)
		num.add_theme_color_override("font_color", GRAPHITE)
		num.position = Vector2(3, -1)
		num.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(num)
		numbers.append(num)
	slot_label = Look.label(page, "", f_ui_bold, 20, INK, HORIZONTAL_ALIGNMENT_CENTER)
	coach_card = PanelContainer.new()
	page.add_child(coach_card)
	var crow := HBoxContainer.new()
	coach_card.add_child(crow)
	coach_label = Look.label(crow, "", f_ui, 18, INK)
	coach_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	coach_ok = _text_button(crow, "Got it", _tip_button)
	coach_ok.size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _build_bank() -> void:
	var head := HBoxContainer.new()
	page.add_child(head)
	count_label = Look.label(head, "WORD LIST", f_ui_bold, 16, GRAPHITE)
	count_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fit_btn = _text_button(head, "Show fits only", toggle_fit)
	fit_btn.toggle_mode = true
	bank = GridContainer.new()
	bank.add_theme_constant_override("h_separation", 8)
	bank.add_theme_constant_override("v_separation", 8)
	page.add_child(bank)


func _build_actions() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	hint_btn = _action(row, "Hint", hint)
	clear_btn = _action(row, "Clear", erase)
	undo_btn = _action(row, "Undo", undo)


func _action(parent: Node, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 54)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Look.dress(b, {
		"normal": Look.key(PAPER, 12, RULE, 3), "hover": Look.key(Color.WHITE, 12, GRAPHITE, 3),
		"pressed": Look.box(HIGHLIGHT, 12, HIGHLIGHT_EDGE, 1), "disabled": Look.box(NEWSPRINT, 12, RULE, 1),
		"focus": Look.focus_ring(INK, 12), "ink": INK, "ink_disabled": GRAPHITE.lightened(0.25)}, f_ui_bold, 19)
	b.pressed.connect(func() -> void:
		motion.press(b)
		cb.call())
	parent.add_child(b)
	return b


func _text_button(parent: Node, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.flat = false
	b.custom_minimum_size = Vector2(76, 48)
	var clear := Look.box(Color(0, 0, 0, 0), 10, Color(0, 0, 0, 0), 0)
	Look.dress(b, {"normal": clear, "hover": Look.box(PAPER, 10, RULE, 1), "pressed": Look.box(HIGHLIGHT, 10, HIGHLIGHT_EDGE, 1),
		"disabled": clear, "focus": Look.focus_ring(INK, 10), "ink": INK, "ink_disabled": GRAPHITE}, f_ui_bold, 17)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _layout() -> void:
	var w := get_viewport_rect().size.x
	var h := get_viewport_rect().size.y
	var rows := 2 if placed.size() <= 6 else 3
	var chrome := 400.0 + rows * 66.0 + 60.0  # masthead, labels, tip, bank, actions, safe area
	cell_px = clampf(minf((minf(w, 560.0) - 50.0) / 5.0, (h - chrome) / 5.0), 46.0, 84.0)
	for b in cells:
		(b as Button).custom_minimum_size = Vector2(cell_px, cell_px)
		(b as Button).add_theme_font_size_override("font_size", int(cell_px * 0.56))
	for n in numbers:
		(n as Label).add_theme_font_size_override("font_size", 16)
	var chip_pt := int(clampf(w / 17.5, 19.0, 24.0))
	for c in chips:
		(c as Button).add_theme_font_size_override("font_size", chip_pt)
	_fit_bank()


## Use the preferred column count unless the widest word chip (at the current text
## size) would push the bank past the screen edge; then drop a column.
func _fit_bank() -> void:
	var w := get_viewport_rect().size.x
	var cols := 3 if placed.size() == 6 and w >= 360 else 2
	var widest := 0.0
	for c in chips:
		widest = maxf(widest, (c as Control).get_combined_minimum_size().x)
	var inset: Dictionary = SafeArea.insets(get_viewport())
	var avail: float = w - 36.0 - float(inset["left"]) - float(inset["right"])  # 18 px page margins each side
	var gap := float(bank.get_theme_constant("h_separation"))
	while cols > 1 and cols * widest + (cols - 1) * gap > avail:
		cols -= 1
	if bank.columns != cols:
		bank.columns = cols


# ── puzzle flow ─────────────────────────────────────────────────────────────
func _open_puzzle(animate: bool) -> void:
	placed = boards.get(str(index), R.blank(puzzle())).duplicate()
	hint_stage = 0
	just_filed = false
	undo_stack.clear()
	_pick_next_slot(-1)
	_build_chips()
	_layout()
	if note == "":
		note = "Welcome back. Your pencil marks are where you left them." if placed != R.blank(puzzle()) else "Every word belongs somewhere. Start where letters cross."
	render()
	if animate:
		motion.slide_swap(board_frame, 1)
		motion.stagger_in(chips)
	elif is_inside_tree():
		motion.stagger_in(cells)


func level(i: int) -> void:
	persist()
	_close_sheets()
	today_offer = false
	index = posmod(i, R.catalog().size())
	note = ""
	_open_puzzle(true)
	persist()


## Days since the first daily edition, by the player's local calendar (never negative).
func days_released() -> int:
	var d := Time.get_date_dict_from_system()
	var today := Time.get_unix_time_from_datetime_dict({"year": d["year"], "month": d["month"], "day": d["day"]})
	return maxi(0, int((today - Time.get_unix_time_from_datetime_dict(EPOCH)) / 86400))


func today_index() -> int:
	return DAILY_START + posmod(days_released(), R.DAILY.size())


## Released daily editions, newest first (the archive never shows future papers).
func released_daily() -> Array:
	var out: Array = []
	var n := mini(days_released(), R.DAILY.size() - 1)
	for k in range(n, -1, -1):
		out.append(DAILY_START + posmod(k, R.DAILY.size()))
	return out


func edition_date(i: int) -> String:
	if i < DAILY_START:
		return ""
	var k := i - DAILY_START
	var cycles := days_released() / R.DAILY.size()
	var day_offset := cycles * R.DAILY.size() + k
	if day_offset > days_released():
		day_offset -= R.DAILY.size()
	var t := Time.get_unix_time_from_datetime_dict(EPOCH) + day_offset * 86400
	var dd := Time.get_date_dict_from_unix_time(t)
	return "%s %d" % [MONTHS[dd["month"] - 1].substr(0, 3), dd["day"]]


func daily() -> void:
	level(today_index())


## True at launch when the coach is done, the board is a back issue, and today's paper is unsolved.
func should_offer_today() -> bool:
	return coach_step >= COACH.size() and index != today_index() and not today_index() in solved


## Next unsolved puzzle that is available today: today's paper, then back issues,
## then warm-ups and classics in order. Never opens a future daily paper.
func next() -> void:
	var order: Array = released_daily()
	order.append_array(range(0, DAILY_START))
	for n in order:
		if n != index and not n in solved:
			level(n)
			return
	level(today_index())


func restart_puzzle() -> void:
	today_offer = false
	undo_stack.append(placed.duplicate())
	placed = R.blank(puzzle())
	hint_stage = 0
	_pick_next_slot(-1)
	note = "Fresh page. Undo brings your words back."
	persist()
	render()
	motion.stagger_in(cells)


func select_slot(i: int) -> void:
	if i >= 0 and i < placed.size():
		selected = i
		render()


func tap_cell(p: int) -> void:
	var sl := R.slots(puzzle())
	var hits: Array = []
	for k in sl.size():
		if p in sl[k]:
			hits.append(k)
	if hits.is_empty():
		return
	var pick: int = hits[0]
	if selected in hits and hits.size() > 1:
		pick = hits[(hits.find(selected) + 1) % hits.size()]
	elif hits.size() > 1 and placed[pick] != -1 and placed[hits[1]] == -1:
		pick = hits[1]
	motion.press(cells[p])
	select_slot(pick)
	if coach_step == 1:
		_advance_coach()
	for q in sl[selected]:
		motion.pulse(cells[q], 0.04)


func put(i: int) -> void:
	var a := placed.duplicate()
	a[selected] = i
	var word: String = puzzle()["words"][i]
	if i in placed and placed[selected] != i:
		var where := placed.find(i)
		note = "%s is already in %s. Clear it there to move it." % [word, slot_name(where)]
		select_slot(where)
		return
	if R.board(puzzle(), a).is_empty():
		_show_clash(i)
		return
	if a == placed:
		return
	undo_stack.append(placed.duplicate())
	placed = a
	today_offer = false
	hint_stage = 0
	var filled := selected
	if R.complete(puzzle(), placed):
		note = "Every crossing agrees."
		persist()
		render()
		_ink_slot(filled)
		_celebrate()
		return
	note = "%s fits %s." % [word.capitalize(), slot_name(filled)]
	_pick_next_slot(filled)
	if coach_step == 0:
		_advance_coach()
	persist()
	render()
	_ink_slot(filled)


func erase() -> void:
	if placed[selected] != -1:
		undo_stack.append(placed.duplicate())
		placed[selected] = -1
		today_offer = false
		hint_stage = 0
		note = "Cleared %s." % slot_name(selected)
		persist()
		render()


func undo() -> void:
	if not undo_stack.is_empty():
		placed = undo_stack.pop_back()
		today_offer = false
		hint_stage = 0
		if placed[selected] != -1:
			_pick_next_slot(-1)
		note = "Undone."
		persist()
		render()


func hint() -> void:
	today_offer = false
	var h := R.hint(puzzle(), placed)
	if coach_step == 2:
		_advance_coach()
	var pulse := 0.07
	if h["kind"] == "solved":
		hint_stage = 0
		note = "This edition is complete."
	elif h["kind"] == "dead_end":
		hint_stage = 0
		note = "These words can't all stay. Undo or clear one, and the rest will open up."
		for c in cells:
			motion.pulse(c, 0.03)
	else:
		var slot: int = h["slot"]
		selected = slot
		if hint_stage == 1 and hint_board.size() == 2 and hint_board[0] == placed and hint_board[1] == slot:
			# Step 2: list the words that still fit the slot.
			hint_stage = 0
			var options: Array[String] = []
			for k in h["options"]:
				options.append(puzzle()["words"][k])
			if h["kind"] == "forced":
				note = "Look at %s: only one word fits its letters." % slot_name(slot)
			else:
				note = "%s: %d words still fit — %s. Compare the crossings." % [slot_name(slot), options.size(), ", ".join(options)]
		else:
			# Step 1: point at the most constrained slot without listing words.
			hint_stage = 1
			hint_board = [placed.duplicate(), slot]
			pulse = 0.05
			note = "Start with %s: it has the fewest words that fit. Press Hint again to see them." % slot_name(slot)
		if not index in assisted:
			assisted.append(index)
		persist()
	render()
	if h["kind"] in ["forced", "inspect"]:
		for q in R.slots(puzzle())[selected]:
			motion.pulse(cells[q], pulse)


func toggle_fit() -> void:
	fit_only = not fit_only
	persist()
	render()


func _pick_next_slot(after: int) -> void:
	var n := placed.size()
	for off in range(1, n + 1):
		var k := posmod(after + off, n)
		if placed[k] == -1:
			selected = k
			return
	selected = clampi(selected, 0, n - 1)


# ── naming ──────────────────────────────────────────────────────────────────
func _clue_numbers() -> Dictionary:
	var starts: Array = []
	for s in R.slots(puzzle()):
		if not s[0] in starts:
			starts.append(s[0])
	starts.sort()
	var out := {}
	for k in starts.size():
		out[starts[k]] = k + 1
	return out


func slot_name(i: int) -> String:
	var s: Array = R.slots(puzzle())[i]
	return "%d %s" % [_clue_numbers()[s[0]], "Across" if s[1] - s[0] == 1 else "Down"]


# ── render ──────────────────────────────────────────────────────────────────
func _build_chips() -> void:
	for c in bank.get_children():
		bank.remove_child(c)
		c.queue_free()
	chips.clear()
	strikes.clear()
	var words: Array = puzzle()["words"]
	for i in words.size():
		var b := Button.new()
		b.text = words[i]
		b.custom_minimum_size = Vector2(0, 58)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_override("font", f_chip)
		b.pressed.connect(func() -> void: _chip_pressed(i))
		bank.add_child(b)
		chips.append(b)
		b.minimum_size_changed.connect(_fit_bank, CONNECT_DEFERRED)
		var strike := ColorRect.new()
		strike.color = GRAPHITE
		strike.mouse_filter = Control.MOUSE_FILTER_IGNORE
		strike.set_anchors_preset(Control.PRESET_CENTER)
		strike.anchor_left = 0.2
		strike.anchor_right = 0.8
		strike.offset_left = 0
		strike.offset_right = 0
		strike.offset_top = 0
		strike.offset_bottom = 2
		strike.rotation_degrees = -2.5
		b.add_child(strike)
		strikes.append(strike)


func _chip_pressed(i: int) -> void:
	motion.press(chips[i])
	put(i)


func render() -> void:
	var d := puzzle()
	var sl := R.slots(d)
	var b := R.board(d, placed)
	var given := {}
	for g in R.given_cells(d):
		given[int(g[0])] = true
	var nums := _clue_numbers()
	var active: Array = sl[selected]
	var done := R.complete(d, placed)
	var kind := "Warm-up" if index < PACK_START else ("Classic edition" if index < DAILY_START else "Back issue · " + edition_date(index))
	var today_mark := "Today's paper" if index == today_index() else kind
	var d0 := Time.get_datetime_dict_from_system()
	var day_part := "%s %d" % [MONTHS[d0["month"] - 1], d0["day"]]
	var issue := today_mark if index >= DAILY_START else "%s No. %d" % [today_mark, index + 1]
	dateline.text = "%s\n%s" % [day_part, issue]
	count_label.text = "WORD LIST · %d OF %d" % [placed.size() - placed.count(-1), placed.size()]
	for p in 25:
		var cell: Button = cells[p]
		var open := false
		for s in sl:
			if p in s:
				open = true
				break
		var letter: String = b[p] if p < b.size() else ""
		cell.text = letter
		cell.disabled = not open
		numbers[p].text = str(nums[p]) if nums.has(p) else ""
		if not open:
			var block := Look.box(INK, 2, INK, 0, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4.ZERO)
			Look.dress(cell, {"normal": block, "disabled": block, "hover": block, "pressed": block, "focus": block})
			cell.accessibility_name = "Black square"
			continue
		var on := p in active
		var fill := HIGHLIGHT if on else PAPER
		var ink := GRAPHITE if given.has(p) else INK
		var lift := Vector4(0, cell_px * 0.16, 0, 0)
		var sb := Look.box(fill, 2, fill, 0, Color(0, 0, 0, 0), 0, Vector2.ZERO, lift)
		var sb_hover := Look.box(fill.darkened(0.03), 2, HIGHLIGHT_EDGE, 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, lift)
		Look.dress(cell, {"normal": sb, "hover": sb_hover, "pressed": sb_hover, "disabled": sb,
			"focus": Look.focus_ring(VERMILION, 2), "ink": ink, "ink_disabled": ink})
		cell.accessibility_name = "%s, %s%s" % [slot_name(_slot_of(p, sl)), ("given letter " if given.has(p) else "") + (letter if letter != "" else "empty"), ", selected" if on else ""]
	slot_label.text = "Complete" if done else "Now filling: %s · %d letters" % [slot_name(selected), active.size()]
	slot_label.add_theme_color_override("font_color", VERMILION if done else INK)
	var fits := R.fits(d, placed, selected)
	for i in chips.size():
		var chip: Button = chips[i]
		var used: bool = i in placed
		var here: bool = placed[selected] == i
		var fit := i in fits
		chip.visible = not (fit_only and not fit and not used)
		strikes[i].visible = used and not here
		var st: Dictionary
		if here:
			st = {"normal": Look.key(HIGHLIGHT, 12, HIGHLIGHT_EDGE, 3), "ink": INK}
		elif used:
			st = {"normal": Look.box(NEWSPRINT.darkened(0.035), 12, RULE, 1), "ink": GRAPHITE}
		else:
			st = {"normal": Look.key(PAPER, 12, RULE, 3), "ink": INK}
		st["hover"] = Look.key(Color.WHITE, 12, GRAPHITE, 3) if not used else st["normal"]
		st["pressed"] = Look.box(HIGHLIGHT, 12, HIGHLIGHT_EDGE, 1)
		st["focus"] = Look.focus_ring(VERMILION, 12)
		Look.dress(chip, st)
		chip.accessibility_name = puzzle()["words"][i] + (", placed in " + slot_name(placed.find(i)) if used else "")
		chip.disabled = done
	fit_btn.set_pressed_no_signal(fit_only)
	fit_btn.text = "Showing fits" if fit_only else "Show fits only"
	_render_tip(done)
	hint_btn.disabled = done
	clear_btn.disabled = placed[selected] < 0 or done
	undo_btn.disabled = undo_stack.is_empty()


func _slot_of(p: int, sl: Array) -> int:
	if p in sl[selected]:
		return selected
	for k in sl.size():
		if p in sl[k]:
			return k
	return 0


func _ink_slot(k: int) -> void:
	var group: Array = []
	for q in R.slots(puzzle())[k]:
		group.append(cells[q])
	for n in group.size():
		var c: Control = group[n]
		if motion.reduced_motion or not c.is_inside_tree():
			continue
		var tw := create_tween()
		tw.tween_interval(n * 0.045)
		tw.tween_callback(motion.pop.bind(c, 1.0))
	Feedback.play("chime", self)


func _show_clash(i: int) -> void:
	var word: String = puzzle()["words"][i]
	var b := R.board(puzzle(), placed)
	var sl: Array = R.slots(puzzle())[selected]
	var clash := ""
	for j in sl.size():
		var p: int = sl[j]
		if j < word.length() and b[p] != "" and b[p] != word[j]:
			clash = b[p]
			motion.shake(cells[p], 5.0)
			_flash(cells[p])
	motion.shake(chips[i], 7.0)
	note = "%s won't fit %s — a crossing square already reads %s." % [word.capitalize(), slot_name(selected), clash] if clash != "" else "%s is a different length." % word.capitalize()
	_render_tip(false)


func _flash(c: Button) -> void:
	var ring := Look.box(Color(0, 0, 0, 0), 2, VERMILION, 3)
	ring.draw_center = false
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", ring)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.add_child(p)
	var tw := create_tween()
	tw.tween_property(p, "modulate:a", 0.0, 0.9 if not motion.reduced_motion else 0.01).set_delay(0.5)
	tw.tween_callback(p.queue_free)


# ── coach / tip strip ───────────────────────────────────────────────────────
func _render_tip(done: bool) -> void:
	var coaching := coach_step < COACH.size() and not done
	var offering := not coaching and not done and today_offer
	var card_on := coaching or offering
	coach_ok.visible = card_on
	coach_ok.text = "Got it" if coaching else "Open it"
	coach_label.text = COACH[coach_step] if coaching else ("Today's paper is in. Your place here is saved." if offering else note)
	coach_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if card_on else HORIZONTAL_ALIGNMENT_CENTER
	coach_label.add_theme_color_override("font_color", INK if card_on else GRAPHITE)
	var sb := Look.box(PAPER, 10, HIGHLIGHT_EDGE, 2, SHADOW, 8, Vector2(0, 3), Vector4(14, 8, 8, 8)) if card_on \
		else Look.box(Color(0, 0, 0, 0), 10, Color(0, 0, 0, 0), 0, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(8, 4, 8, 4))
	coach_card.add_theme_stylebox_override("panel", sb)
	coach_card.custom_minimum_size.y = 52



func _advance_coach() -> void:
	if coach_step >= COACH.size():
		return
	coach_step += 1
	persist()
	render()
	if coach_card.visible:
		motion.pulse(coach_card, 0.03)


## The tip-strip button: "Got it" while coaching, "Open it" for the launch offer of today's paper.
func _tip_button() -> void:
	if coach_step < COACH.size():
		_advance_coach()
	elif today_offer:
		today_offer = false
		daily()


# ── completion ceremony ─────────────────────────────────────────────────────
func _celebrate() -> void:
	var all: Array = []
	for p in 25:
		if not (cells[p] as Button).disabled:
			all.append(cells[p])
	motion.sweep(all, Color(1.0, 0.93, 0.7))
	var center := board_frame.get_global_rect().get_center() if board_frame.is_inside_tree() else Vector2.ZERO
	motion.celebrate(fx_layer, center, [HIGHLIGHT, VERMILION, PAPER, RULE])
	var t := get_tree().create_timer(0.0 if motion.reduced_motion else 0.75) if is_inside_tree() else null
	if t != null:
		t.timeout.connect(_show_filed)
	else:
		_show_filed()


## Quiet milestone line for the FILED sheet; empty unless n is a milestone count.
static func milestone_text(n: int) -> String:
	if not n in MILESTONES:
		return ""
	return "Your %s puzzle in the archive." % ordinal(n)


static func ordinal(n: int) -> String:
	var tens := n % 100
	if tens >= 11 and tens <= 13:
		return "%dth" % n
	match n % 10:
		1:
			return "%dst" % n
		2:
			return "%dnd" % n
		3:
			return "%drd" % n
	return "%dth" % n


func _show_filed() -> void:
	if not R.complete(puzzle(), placed):
		return
	var ms := milestone_text(solved.size()) if just_filed else ""
	just_filed = false
	var card := _sheet(false)
	var stamp := PanelContainer.new()
	var sb := Look.box(Color(0, 0, 0, 0), 8, VERMILION, 4, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(18, 6, 18, 6))
	sb.draw_center = false
	stamp.add_theme_stylebox_override("panel", sb)
	stamp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var st := Look.label(stamp, "FILED", f_display, 46, VERMILION, HORIZONTAL_ALIGNMENT_CENTER, false)
	st.accessibility_name = "Edition filed"
	card.add_child(stamp)
	var how := "Solved with a hint" if index in assisted else "Solved on your own"
	var title := "Today's paper" if index == today_index() else ("Warm-up No. %d" % (index + 1) if index < PACK_START else ("Classic No. %d" % (index + 1) if index < DAILY_START else "Paper of " + edition_date(index)))
	Look.label(card, "%s · %s" % [title, how], f_ui_bold, 19, INK, HORIZONTAL_ALIGNMENT_CENTER)
	if ms != "":
		var rule := ColorRect.new()
		rule.name = "MilestoneRule"
		rule.color = VERMILION
		rule.custom_minimum_size = Vector2(120, 2)
		rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(rule)
		var line := Look.label(card, ms, f_ui_bold, 18, VERMILION, HORIZONTAL_ALIGNMENT_CENTER)
		line.name = "MilestoneLine"
	var count := solved.size()
	var tail := "Tomorrow's paper arrives at midnight." if index == today_index() else "%d puzzles filed in your archive." % count
	Look.label(card, tail, f_ui, 18, GRAPHITE, HORIZONTAL_ALIGNMENT_CENTER)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	card.add_child(row)
	_action(row, "Archive", _open_archive)
	var nx := _action(row, "Next puzzle", next)
	Look.dress(nx, {"normal": Look.key(INK, 12, Color("#0B1112"), 3), "hover": Look.key(INK.lightened(0.1), 12, Color("#0B1112"), 3), "ink": PAPER})
	nx.grab_focus.call_deferred()
	if not motion.reduced_motion:
		stamp.pivot_offset = Vector2(90, 34)
		stamp.scale = Vector2(1.9, 1.9)
		stamp.rotation_degrees = -14
		stamp.modulate.a = 0.0
		var tw := create_tween().set_parallel(true)
		tw.tween_property(stamp, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.12)
		tw.tween_property(stamp, "rotation_degrees", -7.0, 0.32).set_delay(0.12)
		tw.tween_property(stamp, "modulate:a", 1.0, 0.12).set_delay(0.12)
		tw.chain().tween_callback(Feedback.play.bind("place", self))
	else:
		stamp.rotation_degrees = -7


# ── sheets ──────────────────────────────────────────────────────────────────
func _close_sheets() -> void:
	for c in sheet_layer.get_children():
		sheet_layer.remove_child(c)
		c.queue_free()
	sheet_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _sheet(bottom: bool) -> VBoxContainer:
	_close_sheets()
	sheet_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(INK, 0.42)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			_close_sheets())
	sheet_layer.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.box(PAPER, 18, RULE, 1, Color(0, 0, 0, 0.25), 24, Vector2(0, 8), Vector4(20, 20, 20, 20)))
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
		var tw := create_tween()
		tw.tween_property(panel, "modulate:a", 1.0, 0.18)
	return v


func _open_archive() -> void:
	var v := _sheet(true)
	Look.label(v, "The Archive", f_display, 30, INK)
	Look.label(v, "%d filed · a new paper every day" % solved.size(), f_ui, 17, GRAPHITE)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, minf(get_viewport_rect().size.y * 0.55, 520))
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 10)
	sc.add_child(inner)
	var t := _action(inner, "Open today's paper", daily)
	Look.dress(t, {"normal": Look.key(INK, 12, Color("#0B1112"), 3), "ink": PAPER})
	var daily_ids := released_daily()
	for section in [["DAILY PAPERS · newest first", daily_ids], ["WARM-UPS · four words", range(0, PACK_START)], ["CLASSIC EDITIONS · six words", range(PACK_START, DAILY_START)]]:
		var filed_count := 0
		for n in section[1]:
			if n in solved:
				filed_count += 1
		Look.label(inner, "%s · %d of %d filed" % [section[0], filed_count, section[1].size()], f_ui_bold, 16, GRAPHITE)
		var g := GridContainer.new()
		g.columns = 4 if section[1] == daily_ids else 5
		g.add_theme_constant_override("h_separation", 6)
		g.add_theme_constant_override("v_separation", 6)
		inner.add_child(g)
		for i in section[1]:
			var b := Button.new()
			var filed: bool = i in solved
			b.text = edition_date(i) if i >= DAILY_START else str(i + 1)
			b.custom_minimum_size = Vector2(0, 52)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var fill := INK if filed else (HIGHLIGHT if i == index else PAPER)
			Look.dress(b, {"normal": Look.key(fill, 10, RULE if not filed else INK, 2), "hover": Look.key(HIGHLIGHT, 10, HIGHLIGHT_EDGE, 2),
				"focus": Look.focus_ring(VERMILION, 10), "ink": PAPER if filed else INK}, f_ui_bold, 18)
			var progress := not filed and in_progress(i)
			b.accessibility_name = "Puzzle %d%s" % [i + 1, ", filed" if filed else (", in progress" if progress else "")]
			if filed:
				b.add_child(_filed_mark())
			if progress:
				b.add_child(_progress_mark())
			b.pressed.connect(func() -> void: level(i))
			g.add_child(b)
	_action(v, "Close", _close_sheets)


## Saved work that differs from a blank page (not necessarily filed yet).
func in_progress(i: int) -> bool:
	return boards.has(str(i)) and boards[str(i)] != R.blank(R.catalog()[i])


## Tick in the top-right corner of a filed archive tile, drawn so it does not depend on a font glyph.
func _filed_mark() -> Control:
	var mark := Control.new()
	mark.name = "FiledMark"
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	mark.offset_left = -19
	mark.offset_right = -5
	mark.offset_top = 5
	mark.offset_bottom = 17
	mark.draw.connect(func() -> void:
		mark.draw_polyline(PackedVector2Array([Vector2(1, 6), Vector2(5, 10), Vector2(13, 1)]), HIGHLIGHT, 2.5, true))
	return mark


## Short pencil underline near the bottom of an in-progress archive tile.
func _progress_mark() -> ColorRect:
	var mark := ColorRect.new()
	mark.name = "ProgressMark"
	mark.color = GRAPHITE
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.anchor_left = 0.3
	mark.anchor_right = 0.7
	mark.anchor_top = 1.0
	mark.anchor_bottom = 1.0
	mark.offset_top = -9
	mark.offset_bottom = -7
	return mark


func _open_menu() -> void:
	var v := _sheet(true)
	Look.label(v, "The Crossword Room", f_display, 30, INK)
	Look.label(v, "Fit every word into the grid, once each. Where a row and a column cross, both words share that square's letter. Choose a row or column, then a word. Hint explains what still fits; it never fills a word in for you.", f_ui, 18, INK)
	var rm := CheckButton.new()
	rm.text = "Reduce motion"
	rm.name = "ReduceMotionToggle"
	rm.button_pressed = reduced_motion
	rm.add_theme_font_override("font", f_ui_bold)
	rm.add_theme_font_size_override("font_size", 18)
	rm.add_theme_color_override("font_color", INK)
	rm.custom_minimum_size.y = 48
	Look.dress_switch(rm, INK, RULE.darkened(0.15), PAPER)
	rm.toggled.connect(func(on: bool) -> void:
		reduced_motion = on
		motion.reduced_motion = on
		persist())
	v.add_child(rm)
	Feedback.attach_toggles(self)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	_action(row, "Restart puzzle", func() -> void:
		_close_sheets()
		restart_puzzle())
	_action(row, "Replay tips", func() -> void:
		coach_step = 0
		_close_sheets()
		persist()
		render())
	Look.label(v, "No ads, no account. Plays offline. Sends anonymous usage statistics (you can switch this off).", f_ui, 16, GRAPHITE)
	_action(v, "Close", _close_sheets)


# ── QA hooks (tools/qa_capture.gd, store capture) ───────────────────────────
func qa_reset(_seed: int) -> void:
	boards.clear()
	solved.clear()
	assisted.clear()
	coach_step = COACH.size()
	today_offer = false
	index = PACK_START
	note = ""
	_open_puzzle(false)


func qa_play_moves(n: int) -> void:
	var d := puzzle()
	for k in mini(n, placed.size() - 1):
		select_slot(k)
		put(d["words"].find(d["answer"][k]))


## Screenshot states for capture tools (no effect on play).
func qa_mode(mode: String) -> void:
	match mode:
		"mid":
			qa_reset(0)
			qa_play_moves(3)
		"solved":
			qa_reset(0)
			var d := puzzle()
			for k in placed.size():
				select_slot(k)
				put(d["words"].find(d["answer"][k]))
		"archive":
			_open_archive()
		"menu":
			_open_menu()
