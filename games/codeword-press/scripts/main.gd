extends Control
## Codeword Press: presentation and flow. Rules live in rules.gd (frozen).
## Identity: night press. Charcoal slate, cream slips, copper type. See ../DESIGN.md.

const R = preload("res://scripts/rules.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Look = preload("res://scripts/kit/skin.gd")

# ── tokens (DESIGN.md §Visual system) ───────────────────────────────────────
const SLATE := Color("#1E242B")
const SLATE_RAISED := Color("#2A323B")
const SLIP := Color("#F3EBDD")
const INK := Color("#1E242B")
const COPPER := Color("#D08A4E")
const COPPER_SOFT := Color("#F0C9A2")
const CREAM_TEXT := Color("#EDE4D3")
const DIM_TEXT := Color("#AEB6BF")
const GIVEN := Color("#6B5B4A")
const BLOCK := Color("#0F1317")
const EDGE := Color("#3B4651")
const SHADOW := Color(0, 0, 0, 0.35)

const SAVE := "user://playtest_v1.json"
const COACH := [
	"Every number is one letter. Tap a numbered square.",
	"Choose a letter below. It fills every square with that number.",
	"The cipher key at the top tracks every code you've cracked.",
]
const KEY_ROWS := ["ABCDEFG", "HIJKLMN", "OPQRSTU", "VWXYZ"]
## Every cipher-key slot is this tall, with fixed label heights, so an empty slot and a
## decoded slot take the same space and the 26 slots read as one table.
const CIPHER_SLOT_H := 48.0
const CIPHER_NUM_H := 18.0
const CIPHER_LETTER_H := 24.0

# ── state ───────────────────────────────────────────────────────────────────
var index := 0
var a: Array = []
var selected := 0
var history: Array = []
var boards: Dictionary = {}
var solved: Array = []
var coach_step := 0
var reduced_motion := false
var note := ""

# ── nodes ───────────────────────────────────────────────────────────────────
var motion := Motion.new()
var page: VBoxContainer
var scroll: ScrollContainer
var margin: MarginContainer
var f_title: Font
var f_letter: Font
var f_ui: Font
var f_ui_bold: Font
var status_label: Label
var cipher_slots: Array = []
var board_frame: PanelContainer
var cells: Array = []
var cell_nums: Array = []
var coach_card: PanelContainer
var coach_label: Label
var coach_ok: Button
var chips: Array = []
var keys: Dictionary = {}
var key_dots: Dictionary = {}
var undo_btn: Button
var clear_btn: Button
var hint_btn: Button
var sheet_layer: Control
var fx_layer: Control
var cell_px := 58.0


func puzzle() -> Dictionary:
	return R.LEVELS[index]


func _ready() -> void:
	motion.owner = self
	_fonts()
	_load()
	motion.reduced_motion = reduced_motion
	_build()
	_open_press(false)
	Display.watch(self)
	get_viewport().size_changed.connect(_layout)
	_layout()


func _fonts() -> void:
	f_title = Look.font("res://fonts/Literata-Variable.ttf", 700, {"opsz": 36})
	f_letter = Look.font("res://fonts/Literata-Variable.ttf", 700, {"opsz": 48})
	f_ui = load("res://fonts/AtkinsonHyperlegible-Regular.ttf")
	f_ui_bold = load("res://fonts/AtkinsonHyperlegible-Bold.ttf")


# ── persistence ─────────────────────────────────────────────────────────────
func _load() -> void:
	var s := read_data()
	var n_levels := R.LEVELS.size()
	var i: Variant = s.get("level", 0)
	if (i is int or i is float) and i == int(i) and i >= 0 and i < n_levels:
		index = int(i)
	if s.get("boards") is Dictionary:
		for k in s["boards"]:
			if String(k).is_valid_int():
				var n := int(k)
				var arr: Variant = s["boards"][k]
				if n >= 0 and n < n_levels and arr is Array and R.valid(R.LEVELS[n], arr):
					boards[str(n)] = arr
	if s.get("a") is Array and R.valid(puzzle(), s["a"]):
		boards[str(index)] = s["a"]
	if s.get("solved") is Array:
		for n in s["solved"]:
			if (n is int or n is float) and n == int(n) and n >= 0 and n < n_levels and not int(n) in solved:
				solved.append(int(n))
	reduced_motion = s.get("reduced_motion", false) == true
	var c: Variant = s.get("coach", 0 if s.is_empty() else COACH.size())
	coach_step = clampi(int(c), 0, COACH.size()) if (c is int or c is float) else COACH.size()


func persist() -> void:
	boards[str(index)] = a.duplicate()
	if R.complete(puzzle(), a) and not solved.has(index):
		solved.append(index)
	save_data({"level": index, "a": a, "boards": boards, "solved": solved,
		"coach": coach_step, "reduced_motion": reduced_motion})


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
	bg.color = SLATE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	Look.texture_layer(self, Look.grain(Color.WHITE, 0.03, 128, 11))
	scroll = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	margin = MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 4)
	margin.add_theme_constant_override("margin_bottom", 8)
	scroll.add_child(margin)
	page = VBoxContainer.new()
	page.add_theme_constant_override("separation", 6)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(page)
	SafeArea.attach(scroll)
	_build_masthead()
	_build_cipher_key()
	_build_board()
	_build_bank()
	_build_keyboard()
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
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	page.add_child(row)
	var title := Look.label(row, "Codeword Press", f_title, 28, CREAM_TEXT)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_text_button(row, "Menu", _open_menu)
	status_label = Look.label(page, "", f_ui_bold, 16, DIM_TEXT)


func _build_cipher_key() -> void:
	var g := GridContainer.new()
	g.columns = 13
	g.add_theme_constant_override("h_separation", 3)
	g.add_theme_constant_override("v_separation", 4)
	page.add_child(g)
	for n in range(1, 27):
		var slot := PanelContainer.new()
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot.custom_minimum_size = Vector2(0, CIPHER_SLOT_H)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		g.add_child(slot)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 0)
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(col)
		var num := Look.label(col, str(n), f_ui_bold, 16, CREAM_TEXT, HORIZONTAL_ALIGNMENT_CENTER, false)
		num.clip_text = true
		num.custom_minimum_size = Vector2(0, CIPHER_NUM_H)
		var letter := Look.label(col, "", f_letter, 18, INK, HORIZONTAL_ALIGNMENT_CENTER, false)
		letter.clip_text = true
		# Fixed height even when empty: a Label with no text otherwise collapses to nothing.
		letter.custom_minimum_size = Vector2(0, CIPHER_LETTER_H)
		cipher_slots.append([slot, num, letter])


func _build_board() -> void:
	var center := CenterContainer.new()
	page.add_child(center)
	board_frame = PanelContainer.new()
	board_frame.add_theme_stylebox_override("panel", Look.box(SLATE_RAISED, 10, EDGE, 1, SHADOW, 14, Vector2(0, 6), Vector4(8, 8, 8, 8)))
	center.add_child(board_frame)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 3)
	grid.add_theme_constant_override("v_separation", 3)
	board_frame.add_child(grid)
	for q in 25:
		var b := Button.new()
		b.clip_text = true
		b.add_theme_font_override("font", f_letter)
		b.pressed.connect(_cell_pressed.bind(q))
		grid.add_child(b)
		cells.append(b)
		var num := Label.new()
		num.add_theme_font_override("font", f_ui_bold)
		num.add_theme_font_size_override("font_size", 16)
		num.add_theme_color_override("font_color", INK)
		num.position = Vector2(4, 1)
		num.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(num)
		cell_nums.append(num)
	coach_card = PanelContainer.new()
	page.add_child(coach_card)
	var crow := HBoxContainer.new()
	crow.add_theme_constant_override("separation", 8)
	coach_card.add_child(crow)
	coach_label = Look.label(crow, "", f_ui, 17, CREAM_TEXT)
	coach_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	coach_ok = _text_button(crow, "Got it", _advance_coach)
	coach_ok.size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _build_bank() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	page.add_child(row)
	for i in 4:
		var chip := PanelContainer.new()
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.custom_minimum_size = Vector2(0, 40)
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(chip)
		var word := Look.label(chip, "", f_ui_bold, 16, INK, HORIZONTAL_ALIGNMENT_CENTER, false)
		word.clip_text = true
		word.custom_minimum_size.x = 0
		var strike := ColorRect.new()
		strike.color = DIM_TEXT
		strike.mouse_filter = Control.MOUSE_FILTER_IGNORE
		strike.anchor_left = 0.08
		strike.anchor_right = 0.92
		strike.anchor_top = 0.5
		strike.anchor_bottom = 0.5
		strike.offset_top = -1
		strike.offset_bottom = 1
		word.add_child(strike)
		chips.append([chip, word, strike])


func _build_keyboard() -> void:
	var g := GridContainer.new()
	g.columns = 7
	g.add_theme_constant_override("h_separation", 4)
	g.add_theme_constant_override("v_separation", 4)
	page.add_child(g)
	for text: String in KEY_ROWS:
		var pad: int = (7 - text.length()) / 2
		for i in pad:
			g.add_child(_spacer())
		for ch: String in text:
			g.add_child(_key(ch))
		for i in 7 - pad - text.length():
			g.add_child(_spacer())


func _spacer() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.custom_minimum_size = Vector2(0, 52)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _key(letter: String) -> Button:
	var b := Button.new()
	b.text = letter
	b.custom_minimum_size = Vector2(0, 52)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dress_key(b, false)
	var dot := Panel.new()
	dot.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	dot.offset_left = -14
	dot.offset_right = -8
	dot.offset_top = 6
	dot.offset_bottom = 12
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.add_theme_stylebox_override("panel", Look.box(COPPER_SOFT, 3, INK, 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4.ZERO))
	dot.visible = false
	b.add_child(dot)
	keys[letter] = b
	key_dots[letter] = dot
	b.pressed.connect(_key_pressed.bind(letter))
	return b


func _dress_key(b: Button, current: bool) -> void:
	var states: Dictionary
	if current:
		states = {"normal": Look.key(COPPER, 10, COPPER.darkened(0.3), 3),
			"hover": Look.key(COPPER_SOFT, 10, INK, 3),
			"pressed": Look.box(COPPER_SOFT, 10, INK, 2),
			"focus": Look.focus_ring(COPPER_SOFT, 10), "ink": INK, "ink_disabled": INK}
	else:
		states = {"normal": Look.key(SLATE_RAISED.lightened(0.05), 10, EDGE, 3),
			"hover": Look.key(SLATE_RAISED.lightened(0.14), 10, COPPER, 3),
			"pressed": Look.box(EDGE, 10, COPPER, 2),
			"disabled": Look.box(SLATE, 10, EDGE, 1),
			"focus": Look.focus_ring(COPPER_SOFT, 10), "ink": CREAM_TEXT, "ink_disabled": DIM_TEXT}
	Look.dress(b, states, f_ui_bold, 20)


func _build_actions() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	undo_btn = _action(row, "Undo", undo)
	clear_btn = _action(row, "Clear", erase)
	hint_btn = _action(row, "Hint", hint)
	_action(row, "Check", check)


func _action(parent: Node, text: String, cb: Callable, primary := false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 48)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var states: Dictionary
	if primary:
		states = {"normal": Look.key(COPPER, 12, COPPER.darkened(0.3), 3),
			"hover": Look.key(COPPER_SOFT, 12, INK, 3),
			"pressed": Look.box(COPPER_SOFT, 12, INK, 2),
			"focus": Look.focus_ring(COPPER_SOFT, 12), "ink": INK, "ink_disabled": INK}
	else:
		states = {"normal": Look.key(SLATE_RAISED.lightened(0.05), 12, EDGE, 3),
			"hover": Look.key(SLATE_RAISED.lightened(0.14), 12, COPPER, 3),
			"pressed": Look.box(EDGE, 12, COPPER, 2),
			"disabled": Look.box(SLATE, 12, EDGE.darkened(0.2), 1),
			"focus": Look.focus_ring(COPPER_SOFT, 12), "ink": CREAM_TEXT, "ink_disabled": DIM_TEXT}
	Look.dress(b, states, f_ui_bold, 17)
	b.pressed.connect(func() -> void:
		motion.press(b)
		cb.call())
	parent.add_child(b)
	return b


func _text_button(parent: Node, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(76, 48)
	var clear := Look.box(Color(0, 0, 0, 0), 10, Color(0, 0, 0, 0), 0)
	Look.dress(b, {"normal": clear,
		"hover": Look.box(SLATE_RAISED.lightened(0.1), 10, EDGE, 1),
		"pressed": Look.box(EDGE, 10, COPPER, 1),
		"disabled": clear, "focus": Look.focus_ring(COPPER_SOFT, 10),
		"ink": COPPER_SOFT, "ink_disabled": DIM_TEXT}, f_ui_bold, 17)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _layout() -> void:
	var vp := get_viewport_rect().size
	var side := maxf(18.0, (vp.x - 560.0) / 2.0)
	margin.add_theme_constant_override("margin_left", int(side))
	margin.add_theme_constant_override("margin_right", int(side))
	# Fixed chrome (title, cipher key, coach, word list, keyboard, actions) is about 640 px.
	var fit_w: float = (vp.x - side * 2.0 - 12.0) / 5.0
	var fit_h: float = (vp.y - 640.0) / 5.0
	cell_px = clampf(minf(fit_w, fit_h), 46.0, 84.0)
	for q in 25:
		var b: Button = cells[q]
		b.custom_minimum_size = Vector2(cell_px, cell_px)
		b.add_theme_font_size_override("font_size", int(cell_px * 0.56))


# ── puzzle flow ─────────────────────────────────────────────────────────────
func _open_press(animate: bool) -> void:
	var stored: Variant = boards.get(str(index), R.blank(puzzle()))
	a = (stored as Array).duplicate()
	history.clear()
	selected = first_code()
	if note == "":
		note = "Welcome back. Your letters are where you left them." if a != R.blank(puzzle()) else ""
	render()
	if animate:
		motion.slide_swap(board_frame, 1)
	elif is_inside_tree():
		motion.stagger_in(cells)


func first_code() -> int:
	var p := puzzle()
	for q in 25:
		var code: int = p["codes"][q]
		if code > 0 and not p["givens"].has(code) and a[code] == "":
			return code
	return 0


func level(i: int) -> void:
	persist()
	_close_sheets()
	index = posmod(i, R.LEVELS.size())
	note = ""
	_open_press(true)
	persist()
	Feedback.play("page", self)


func today_index() -> int:
	return R.daily_index(int(Time.get_unix_time_from_system() / 86400))


func next() -> void:
	for offset in range(1, R.LEVELS.size() + 1):
		var n := posmod(index + offset, R.LEVELS.size())
		if not solved.has(n):
			level(n)
			return
	level(index + 1)


func restart_press() -> void:
	history.append(a.duplicate())
	a = R.blank(puzzle())
	selected = first_code()
	note = "Fresh cipher. Undo brings your letters back."
	persist()
	render()
	motion.stagger_in(cells)


func _cell_pressed(q: int) -> void:
	motion.press(cells[q])
	Feedback.play("tap", self)
	choose(int(puzzle()["codes"][q]))


func choose(n: int) -> void:
	if n <= 0:
		return
	selected = n
	if coach_step == 0:
		coach_step = 1
	var p := puzzle()
	if p["givens"].has(n):
		note = "Code %d is a given letter. It stays put." % n
	elif a[n] != "":
		note = "Code %d reads %s. Choose another letter to move it." % [n, a[n]]
	else:
		note = "Code %d selected. Choose a letter below." % n
	_pulse_code(n)
	persist()
	render()


func _key_pressed(letter: String) -> void:
	motion.press(keys[letter])
	put(letter)


func put(c: String) -> void:
	var p := puzzle()
	if selected <= 0:
		note = "Tap a numbered square first."
		render()
		return
	if R.complete(p, a):
		note = "This press is printed. Choose Next press to keep going."
		render()
		return
	if p["givens"].has(selected):
		note = "Code %d is a given letter and stays put." % selected
		_shake_code(selected)
		Feedback.play("error", self)
		render()
		return
	if c == "" and a[selected] == "":
		note = "Code %d is already empty." % selected
		render()
		return
	if c != "" and a[selected] == c:
		note = "Code %d already reads %s." % [selected, c]
		render()
		return
	var other := a.find(c) if c != "" else -1
	if other > 0 and p["givens"].has(other):
		note = "%s is fixed on code %d, so it can't move." % [c, other]
		_shake_code(other)
		Feedback.play("error", self)
		render()
		return
	var next_a: Array = R.assign(p, a, selected, c)
	if next_a == a:
		note = "That letter can't go on code %d." % selected
		Feedback.play("error", self)
		render()
		return
	var filled := selected
	var was_empty: bool = a[selected] == ""
	var before := _found(p, a)
	history.append(a.duplicate())
	a = next_a
	Feedback.play("place", self)
	if other > 0:
		note = "%s moved from %d to %d." % [c, other, selected]
		_shake_code(other)
	elif c == "":
		note = "Code %d cleared." % selected
	else:
		note = "Code %d is now %s." % [selected, c]
	if R.complete(p, a):
		note = "Every code agrees. The press is printed."
		persist()
		_ripple(selected)
		render()
		_celebrate()
		return
	var after := _found(p, a)
	for k in after.size():
		if after[k] and not before[k]:
			var group: Array = []
			for pos in R.SLOTS[k]:
				group.append(cells[pos])
			motion.sweep(group, COPPER_SOFT)
			note = "%s is in the grid." % _slot_word(p, a, k).capitalize()
			Feedback.play("chime", self)
	if coach_step == 1 or coach_step == 2:
		coach_step += 1
	# Filling an empty code moves the selection to the next open code.
	var advance := was_empty and c != ""
	persist()
	_ripple(filled)
	if advance:
		var nxt: int = R.next_open(p, a, filled)
		if nxt > 0:
			selected = nxt
	render()


func erase() -> void:
	put("")


## Hardware keyboard: letters, Backspace/Delete, arrows and Tab move and fill like the on-screen controls.
func _unhandled_key_input(event: InputEvent) -> void:
	var ev := event as InputEventKey
	if ev == null or not ev.pressed or ev.echo:
		return
	if sheet_layer.get_child_count() > 0:
		return
	if (ev.ctrl_pressed or ev.meta_pressed) and not ev.alt_pressed and ev.keycode == KEY_Z:
		undo()
		get_viewport().set_input_as_handled()
		return
	if ev.ctrl_pressed or ev.meta_pressed or ev.alt_pressed:
		return
	var handled := true
	if ev.keycode >= KEY_A and ev.keycode <= KEY_Z:
		var letter := String.chr(ev.keycode)
		if keys.has(letter):
			_key_pressed(letter)
		else:
			handled = false
	elif ev.keycode == KEY_BACKSPACE or ev.keycode == KEY_DELETE:
		erase()
	elif ev.keycode == KEY_RIGHT or ev.keycode == KEY_DOWN or (ev.keycode == KEY_TAB and not ev.shift_pressed):
		_move_selection(1)
	elif ev.keycode == KEY_LEFT or ev.keycode == KEY_UP or (ev.keycode == KEY_TAB and ev.shift_pressed):
		_move_selection(-1)
	else:
		handled = false
	if handled:
		get_viewport().set_input_as_handled()


func _move_selection(dir: int) -> void:
	var nxt := R.step_code(puzzle(), selected, dir)
	if nxt > 0:
		choose(nxt)


## Gentle, free, unlimited hint: fills the lowest-effort code with its answer letter.
func hint() -> void:
	var h := R.hint(puzzle(), a)
	if h.is_empty():
		note = "This press is printed."
		render()
		return
	var code: int = h["code"]
	var letter: String = h["letter"]
	selected = code
	put(letter)
	if not R.complete(puzzle(), a):
		note = "Hint: code %d is %s." % [code, letter]
		render()


func undo() -> void:
	if not history.is_empty():
		var cur: Array = a
		a = history.pop_back()
		for n in range(1, 27):
			if cur[n] != a[n]:
				selected = n
				break
		note = "Undone."
		persist()
		render()


func check() -> void:
	var p := puzzle()
	var set_count := 0
	var wrong := 0
	for n in range(1, 27):
		if a[n] != "":
			set_count += 1
			if a[n] != p["answer"][n]:
				wrong += 1
	if set_count == 0:
		note = "No codes set yet. Choose a numbered square."
	elif wrong == 0:
		note = "All %d codes set so far agree with the press." % set_count
	else:
		note = "%d %s not match yet. Undo or clear to fix." % [wrong, "code does" if wrong == 1 else "codes do"]
	Feedback.play("tap", self)
	render()


func _advance_coach() -> void:
	if coach_step >= COACH.size():
		return
	coach_step += 1
	persist()
	render()
	if coach_card.visible:
		motion.pulse(coach_card, 0.03)


# ── word and code helpers ───────────────────────────────────────────────────
func _positions(code: int) -> Array:
	var out: Array = []
	var codes: Array = puzzle()["codes"]
	for q in 25:
		if codes[q] == code:
			out.append(q)
	return out


func _slot_word(p: Dictionary, arr: Array, k: int) -> String:
	var w := ""
	for pos in R.SLOTS[k]:
		var v: String = arr[p["codes"][pos]]
		if v == "":
			return ""
		w += v
	return w


func _found(p: Dictionary, arr: Array) -> Array:
	var out: Array = []
	for k in R.SLOTS.size():
		var w := _slot_word(p, arr, k)
		out.append(w != "" and p["bank"].has(w))
	return out


func _ripple(code: int) -> void:
	if motion.reduced_motion or not is_inside_tree():
		return
	var i := 0
	for q in _positions(code):
		var tw := create_tween()
		tw.tween_interval(i * 0.03)
		tw.tween_callback(motion.pop.bind(cells[q], 1.0))
		i += 1


func _pulse_code(code: int) -> void:
	if motion.reduced_motion or not is_inside_tree():
		return
	var i := 0
	for q in _positions(code):
		var tw := create_tween()
		tw.tween_interval(i * 0.02)
		tw.tween_callback(motion.pulse.bind(cells[q], 0.04))
		i += 1


func _shake_code(code: int) -> void:
	for q in _positions(code):
		motion.shake(cells[q], 4.0)


# ── render ──────────────────────────────────────────────────────────────────
func render() -> void:
	var p := puzzle()
	var codes: Array = p["codes"]
	var givens: Array = p["givens"]
	var done := R.complete(p, a)
	var code_set := {}
	for q in 25:
		if codes[q] > 0:
			code_set[codes[q]] = true

	if done:
		status_label.text = "PRESS %02d OF %d · PRINTED" % [index + 1, R.LEVELS.size()]
	elif selected > 0:
		status_label.text = "PRESS %02d OF %d · CODE %d · %s" % [index + 1, R.LEVELS.size(), selected,
			("LETTER " + a[selected]) if a[selected] != "" else "CHOOSE A LETTER"]
	else:
		status_label.text = "PRESS %02d OF %d · TAP A NUMBER" % [index + 1, R.LEVELS.size()]

	# Cipher key: 26 slots in two rows of 13.
	for n in range(1, 27):
		var parts: Array = cipher_slots[n - 1]
		var slot: PanelContainer = parts[0]
		var num: Label = parts[1]
		var letter: Label = parts[2]
		var given: bool = givens.has(n)
		var val: String = a[n]
		var pad: Vector4 = Vector4(2, 2, 2, 2)
		if not code_set.has(n):
			# Not part of this press: same outlined well, no fill, dim number.
			slot.add_theme_stylebox_override("panel", Look.box(Color(0, 0, 0, 0), 5, EDGE, 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad))
			num.add_theme_color_override("font_color", DIM_TEXT)
			letter.text = ""
			slot.accessibility_name = "Code %d, not used in this press" % n
		elif val != "":
			slot.add_theme_stylebox_override("panel", Look.box(SLIP, 5, SLIP, 0, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad))
			num.add_theme_color_override("font_color", INK)
			letter.text = val
			letter.add_theme_color_override("font_color", GIVEN if given else INK)
			slot.accessibility_name = "Code %d, letter %s%s" % [n, val, ", given" if given else ""]
		else:
			slot.add_theme_stylebox_override("panel", Look.box(SLATE_RAISED, 5, EDGE, 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad))
			num.add_theme_color_override("font_color", CREAM_TEXT)
			letter.text = ""
			slot.accessibility_name = "Code %d, not cracked yet" % n

	# Grid.
	var block := Look.box(BLOCK, 3, BLOCK, 0, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4.ZERO)
	for q in 25:
		var b: Button = cells[q]
		var lbl: Label = cell_nums[q]
		var code: int = codes[q]
		if code <= 0:
			b.text = ""
			b.disabled = true
			lbl.visible = false
			Look.dress(b, {"normal": block, "disabled": block, "hover": block, "pressed": block, "focus": block})
			b.accessibility_name = "Black square"
			continue
		var letter: String = a[code]
		var given: bool = givens.has(code)
		var on: bool = code == selected
		var fill := COPPER if on else SLIP
		var ink := INK if (on or not given) else GIVEN
		var sb := Look.box(fill, 3, INK if given else fill, 2 if given else 0, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4.ZERO)
		var hover := Look.box(fill.lightened(0.06), 3, COPPER, 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4.ZERO)
		var pressed := Look.box(COPPER_SOFT, 3, INK, 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4.ZERO)
		Look.dress(b, {"normal": sb, "hover": hover, "pressed": pressed, "disabled": sb,
			"focus": Look.focus_ring(COPPER_SOFT, 3), "ink": ink, "ink_disabled": ink}, f_letter)
		b.text = letter
		b.disabled = done
		lbl.text = str(code)
		lbl.visible = true
		var row_i := q / 5
		var col_i := q % 5
		b.accessibility_name = "Code %d, letter %s, %d of 5 in row %d%s%s" % [code,
			letter if letter != "" else "empty", col_i + 1, row_i + 1,
			", given" if given else "", ", selected" if on else ""]

	# Keyboard. Letters used on another code get a dot and say so in their name.
	for letter in keys.keys():
		var kb: Button = keys[letter]
		var where: int = a.find(letter)
		var elsewhere := where > 0 and where != selected
		var is_current := selected > 0 and where == selected
		_dress_key(kb, is_current)
		(key_dots[letter] as Control).visible = elsewhere
		kb.disabled = done
		var suffix := ""
		if elsewhere:
			suffix = ", used on code %d" % where
		elif is_current:
			suffix = ", current letter of code %d" % selected
		kb.accessibility_name = "Letter %s%s" % [letter, suffix]

	# Word list: a word ticks off when its five squares spell it in the grid.
	var words: Array = []
	for k in R.SLOTS.size():
		words.append(_slot_word(p, a, k))
	for i in chips.size():
		var parts: Array = chips[i]
		var panel: PanelContainer = parts[0]
		var word: Label = parts[1]
		var strike: ColorRect = parts[2]
		var w: String = p["bank"][i]
		var got: bool = words.has(w)
		word.text = w
		strike.visible = got
		word.add_theme_color_override("font_color", DIM_TEXT if got else INK)
		var chip_pad: Vector4 = Vector4(6, 6, 6, 6)
		panel.add_theme_stylebox_override("panel", Look.box(SLATE_RAISED, 8, EDGE, 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, chip_pad) if got
			else Look.box(SLIP, 8, SLIP, 0, Color(0, 0, 0, 0), 0, Vector2.ZERO, chip_pad))
		panel.accessibility_name = "%s, %s" % [w, "found in the grid" if got else "not found yet"]

	# Coach strip, or the latest note once coaching is done.
	var coaching := coach_step < COACH.size() and not done
	coach_label.text = COACH[coach_step] if coaching else (note if note != "" else "Tap a numbered square, then a letter.")
	coach_label.add_theme_color_override("font_color", CREAM_TEXT)
	coach_ok.visible = coaching
	coach_card.add_theme_stylebox_override("panel", Look.box(SLATE_RAISED, 12, COPPER if coaching else SLATE_RAISED, 1, SHADOW, 8, Vector2(0, 3), Vector4(14, 8, 10, 8)))
	coach_card.custom_minimum_size.y = 52

	undo_btn.disabled = history.is_empty()
	hint_btn.disabled = done
	var given_sel: bool = selected > 0 and givens.has(selected)
	clear_btn.disabled = selected <= 0 or a[selected] == "" or given_sel or done


# ── completion ceremony ─────────────────────────────────────────────────────
func _celebrate() -> void:
	var all: Array = []
	for q in 25:
		if puzzle()["codes"][q] > 0:
			all.append(cells[q])
	motion.sweep(all, Color(1.0, 0.85, 0.6))
	var center := board_frame.get_global_rect().get_center() if board_frame.is_inside_tree() else Vector2.ZERO
	motion.celebrate(fx_layer, center, [COPPER, COPPER_SOFT, SLIP, CREAM_TEXT])
	Feedback.play("solve", self)
	var t := get_tree().create_timer(0.0 if motion.reduced_motion else 0.75) if is_inside_tree() else null
	if t != null:
		t.timeout.connect(_show_printed)
	else:
		_show_printed()


func _show_printed() -> void:
	if not R.complete(puzzle(), a):
		return
	var card := _sheet(false)
	var stamp := PanelContainer.new()
	var sb := Look.box(Color(0, 0, 0, 0), 8, COPPER, 4, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(18, 6, 18, 6))
	sb.draw_center = false
	stamp.add_theme_stylebox_override("panel", sb)
	stamp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var st := Look.label(stamp, "PRINTED", f_title, 44, COPPER_SOFT, HORIZONTAL_ALIGNMENT_CENTER, false)
	st.accessibility_name = "Press printed"
	card.add_child(stamp)
	Look.label(card, "Press %02d is printed. Every code agrees." % (index + 1), f_ui_bold, 19, CREAM_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	Look.label(card, "%d of %d presses are in your archive." % [solved.size(), R.LEVELS.size()], f_ui, 17, DIM_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	card.add_child(row)
	_action(row, "Menu", _open_menu)
	var nx := _action(row, "Next press", next, true)
	nx.grab_focus.call_deferred()
	if not motion.reduced_motion:
		stamp.pivot_offset = Vector2(110, 34)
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
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			_close_sheets())
	sheet_layer.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.box(SLATE_RAISED, 18, EDGE, 1, SHADOW, 24, Vector2(0, 8), Vector4(20, 20, 20, 20)))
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


func _open_menu() -> void:
	var v := _sheet(true)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(0, minf(get_viewport_rect().size.y * 0.7, 600.0))
	v.add_child(sc)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 12)
	sc.add_child(inner)
	Look.label(inner, "Codeword Press", f_title, 26, CREAM_TEXT)
	Look.label(inner, "Every number is one letter, and every square with that number uses it. Tap a numbered square, then a letter. Each word in the list ticks off once it appears in the grid. The cipher key tracks every code. Check counts wrong codes without naming them. With a keyboard, type a letter to fill the selected code and Backspace to clear it.", f_ui, 17, CREAM_TEXT)
	var rm := CheckButton.new()
	rm.text = "Reduce motion"
	rm.name = "ReduceMotionToggle"
	rm.button_pressed = reduced_motion
	rm.add_theme_font_override("font", f_ui_bold)
	rm.add_theme_font_size_override("font_size", 17)
	rm.add_theme_color_override("font_color", CREAM_TEXT)
	rm.custom_minimum_size.y = 48
	Look.dress_switch(rm, COPPER, EDGE.lightened(0.2), SLIP)
	rm.toggled.connect(func(on: bool) -> void:
		reduced_motion = on
		motion.reduced_motion = on
		persist())
	inner.add_child(rm)
	Feedback.attach_toggles(self)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	inner.add_child(row)
	_action(row, "Restart press", func() -> void:
		_close_sheets()
		restart_press())
	_action(row, "Replay tips", func() -> void:
		coach_step = 0
		_close_sheets()
		persist()
		render())
	var t := today_index()
	var t_state := "printed" if solved.has(t) else "open"
	var today := _action(inner, "Today · Press %02d · %s" % [t + 1, t_state], level.bind(t), true)
	today.name = "TodayButton"
	today.accessibility_name = "Today's press, press %d, %s" % [t + 1, t_state]
	Look.label(inner, "PRESSES · PRINTED MARKED", f_ui_bold, 16, DIM_TEXT)
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	inner.add_child(g)
	for i in R.LEVELS.size():
		var filed: bool = solved.has(i)
		var b := Button.new()
		b.text = "%02d\n%s" % [i + 1, "printed" if filed else "open"]
		b.custom_minimum_size = Vector2(0, 60)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var fill := COPPER if filed else SLATE
		var ring := COPPER_SOFT if i == index else EDGE
		var ink := INK if filed else CREAM_TEXT
		Look.dress(b, {"normal": Look.key(fill, 10, ring, 2),
			"hover": Look.key(fill.lightened(0.1), 10, COPPER_SOFT, 2),
			"pressed": Look.box(COPPER_SOFT if filed else EDGE, 10, COPPER, 2),
			"focus": Look.focus_ring(COPPER_SOFT, 10), "ink": ink}, f_ui_bold, 16)
		b.accessibility_name = "Press %d, %s" % [i + 1, "printed" if filed else "not printed yet"]
		b.pressed.connect(level.bind(i))
		g.add_child(b)
	Look.label(inner, "No ads, no account. Plays offline. Sends anonymous usage statistics (you can switch this off).", f_ui, 16, DIM_TEXT)
	_action(v, "Close", _close_sheets)


# ── QA hooks (tools/qa_shot.gd, store capture) ──────────────────────────────
func qa_reset(_seed: int) -> void:
	boards.clear()
	solved.clear()
	history.clear()
	coach_step = COACH.size()
	index = 0
	note = ""
	_open_press(false)


func qa_play_moves(n: int) -> void:
	var p := puzzle()
	var codes: Array = []
	for q in 25:
		var code: int = p["codes"][q]
		if code > 0 and not codes.has(code):
			codes.append(code)
	codes.sort()
	var moves := 0
	for code in codes:
		if moves >= n:
			break
		if p["givens"].has(code) or a[code] != "":
			continue
		choose(code)
		put(p["answer"][code])
		moves += 1


## Screenshot states for capture tools (no effect on play).
func qa_mode(mode: String) -> void:
	match mode:
		"mid":
			qa_reset(0)
			qa_play_moves(3)
		"win", "solved":
			qa_reset(0)
			qa_play_moves(99)
		"menu":
			_open_menu()
