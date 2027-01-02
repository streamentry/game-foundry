extends Control
## Acrostic Notes: a blush note card that fills in as clues are answered, and can be
## written on directly. Full acrostics: the first letters of the answers spell a title.
## Presentation and flow; rules live in rules.gd. Identity: see ../DESIGN.md.

const R = preload("res://scripts/rules.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Dock = preload("res://scripts/dock.gd")
const ClueList = preload("res://scripts/clue_list.gd")
const Help = preload("res://scripts/help_sheet.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")

# ── tokens (DESIGN.md §Visual system) ───────────────────────────────────────
const LINEN := Color("#F4ECE6")
const CARD := Color("#FFFAF6")
const PLUM := Color("#3F2342")
const BLUSH := Color("#EBC9C0")
const SAGE := Color("#5E7A5A")
const RULE := Color("#D9C6C2")
const MUTED := Color("#6E5A6C")
const SHADOW := Color(0.25, 0.13, 0.26, 0.16)

const SAVE := "user://playtest_v1.json"
## Rises with every store build; the store's review request is made at most once per release.
const RELEASE := 10
## A revealed note has to rest this long, untouched, before the review request.
const REVIEW_REST_SECONDS := 2.5
const COACH := [
	"Answer a clue to reveal letters in the note above.",
	"Type with the keyboard — letters travel up into the note.",
	"Guess a word in the note? Tap one of its letters and type it there.",
]

# ── state ───────────────────────────────────────────────────────────────────
var index := 0
var selected := 0
var cursor := 0                # letter of the selected clue that typing writes
var along_note := false        # typing runs on along the note instead of the clue
var written: Array = []         # [clue, letter] of the letter typed by the last keystroke
var a: Array = R.blank(R.PUZZLES[0])
var history: Array = []
var solved: Array = []
var coach_step := 0
var reduced_motion := false
var note := ""
var last_hint := ""
## This round of the open note is already counted, so undo and redo do not count it again.
var counted := false
var wrong: Dictionary = {}     # "item:letter" -> true after Check
var link: Array = []           # per phrase position: [item, letter] or []
var linked_order: Array = []   # linked phrase positions, in reading order
var word_of: Array = []        # per phrase position: 1-based word number

# ── nodes and fonts ─────────────────────────────────────────────────────────
var motion := Motion.new()
var review := ReviewBridge.new()
var _review_rest := Timer.new()
var quit_app: Callable          # replaced by tests, so no test really quits
var _back_frame := -9
var page: VBoxContainer
var scroll: ScrollContainer
var margin: MarginContainer
var title_sub: Label
var passage_card: PanelContainer
var passage_flow: HFlowContainer
var status_label: Label
var sprig_node: Control
var clue_list: VBoxContainer
var slot_nodes: Array = []
var slot_num: Array = []
var slot_letter: Array = []
var clues := ClueList.new()
var dock: PanelContainer
var fx_layer: Control
var sheet_layer: Control
var f_serif: Font
var f_serif_bold: Font
var f_ui: Font
var f_ui_bold: Font


func _ready() -> void:
	motion.owner = self
	_fonts()
	_load()
	motion.reduced_motion = reduced_motion
	_build()
	_open_puzzle(false)
	Display.watch(self)
	get_viewport().size_changed.connect(_layout)
	_layout()
	get_tree().quit_on_go_back = false  # Back closes a sheet first, see _notification
	quit_app = get_tree().quit
	review.load_state()
	_review_rest.one_shot = true
	_review_rest.wait_time = REVIEW_REST_SECONDS
	_review_rest.timeout.connect(_ask_for_review)
	add_child(_review_rest)


func puzzle() -> Dictionary:
	return R.PUZZLES[index]


## Android's Back closes the open sheet first, then saves and leaves. Android 16 reports a
## Back key twice within a frame (a swipe or the button on the screen only once).
func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_GO_BACK_REQUEST:
		return
	var again := Engine.get_process_frames() - _back_frame <= 1
	_back_frame = Engine.get_process_frames()
	if again or not is_node_ready():
		return
	if sheet_layer.get_child_count() > 0:
		_close_sheets()
	else:
		persist()
		quit_app.call()


## Hardware keyboard: letters type, Backspace deletes, arrows move between clues, Enter checks.
## Ignored while a sheet is open, when the note is solved, or with ctrl/meta/alt (shortcuts).
func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.ctrl_pressed or key.meta_pressed or key.alt_pressed:
		return
	if sheet_layer.get_child_count() > 0 or R.complete(puzzle(), a):
		return
	var code := key.keycode
	if code >= KEY_A and code <= KEY_Z:
		type_letter(char(code))
	elif code == KEY_BACKSPACE:
		type_letter("")
	elif code == KEY_LEFT or code == KEY_UP:
		step_clue(-1)
	elif code == KEY_RIGHT or code == KEY_DOWN:
		step_clue(1)
	elif code == KEY_ENTER or code == KEY_KP_ENTER:
		check_answers()
	else:
		return
	get_viewport().set_input_as_handled()


func _fonts() -> void:
	f_serif = Look.font("res://fonts/SourceSerif4-Variable.ttf", 400, {"opsz": 24})
	f_serif_bold = Look.font("res://fonts/SourceSerif4-Variable.ttf", 650, {"opsz": 36})
	f_ui = Look.font("res://fonts/Figtree-Variable.ttf", 500)
	f_ui_bold = Look.font("res://fonts/Figtree-Variable.ttf", 700)


# ── persistence ─────────────────────────────────────────────────────────────
func _load() -> void:
	var s := read_data()
	var i: Variant = s.get("level", -1)
	if (i is int or i is float) and i == int(i) and int(i) >= 0 and int(i) < R.PUZZLES.size():
		index = int(i)
		if s.get("a") is Array and R.valid(R.PUZZLES[index], s["a"]):
			a = R.padded(R.PUZZLES[index], s["a"])
		else:
			a = R.blank(puzzle())
	var solved_in: Variant = s.get("solved", [])
	if solved_in is Array:
		for n in solved_in:
			if (n is int or n is float) and n == int(n) and int(n) >= 0 and int(n) < R.PUZZLES.size():
				if not int(n) in solved:
					solved.append(int(n))
	reduced_motion = s.get("reduced_motion", false) == true
	counted = s.get("counted", false) == true
	var c: Variant = s.get("coach", 0 if s.is_empty() else COACH.size())
	coach_step = clampi(int(c), 0, COACH.size()) if (c is int or c is float) else COACH.size()


func persist() -> bool:
	if R.complete(puzzle(), a) and not index in solved:
		solved.append(index)
	return save_data({"level": index, "a": a, "solved": solved, "coach": coach_step, "reduced_motion": reduced_motion,
		"counted": counted})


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


# ── layout (built once; render() updates) ───────────────────────────────────
func _build() -> void:
	var bg := ColorRect.new()
	bg.color = LINEN
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	Look.texture_layer(self, Look.grain(PLUM, 0.04, 128, 5))
	scroll = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	margin = MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	margin.add_theme_constant_override("margin_top", 8)
	scroll.add_child(margin)
	page = VBoxContainer.new()
	page.add_theme_constant_override("separation", 10)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(page)
	SafeArea.attach(scroll)
	_build_masthead()
	_build_passage_card()
	var head := Look.label(page, "Clues", f_ui_bold, 16, MUTED)
	head.accessibility_name = "Clues"
	clue_list = VBoxContainer.new()
	clue_list.add_theme_constant_override("separation", 10)
	clue_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_child(clue_list)
	clues.setup(clue_list, motion, {"serif": f_serif, "serif_bold": f_serif_bold, "ui_bold": f_ui_bold}, pick)
	_build_dock()
	fx_layer = _layer()
	sheet_layer = _layer()


func _layer() -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	return c


func _build_masthead() -> void:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 8)
	page.add_child(r)
	var title := Look.label(r, "Acrostic Notes", f_serif_bold, 28, PLUM, HORIZONTAL_ALIGNMENT_LEFT, false)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title.accessibility_name = "Acrostic Notes"
	var help := _text_button(r, "?", _open_help)
	help.name = "HelpButton"
	help.custom_minimum_size = Vector2(48, 48)
	help.accessibility_name = "Help"
	help.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	help.add_theme_stylebox_override("normal", Look.box(CARD, 24, PLUM, 2))
	help.add_theme_stylebox_override("hover", Look.box(Color.WHITE, 24, PLUM, 2))
	help.add_theme_stylebox_override("pressed", Look.box(BLUSH, 24, PLUM, 2))
	_text_button(r, "Menu", _open_menu)
	var sub := HBoxContainer.new()
	sub.add_theme_constant_override("separation", 6)
	page.add_child(sub)
	title_sub = Look.label(sub, "", f_ui_bold, 16, MUTED)
	title_sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_text_button(sub, "Notebook", _open_notebook)


func _build_passage_card() -> void:
	passage_card = PanelContainer.new()
	passage_card.add_theme_stylebox_override("panel", Look.box(CARD, 14, RULE, 1, SHADOW, 14, Vector2(0, 6), Vector4(18, 14, 18, 16)))
	page.add_child(passage_card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	passage_card.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var label := Look.label(head, "Your note", f_ui_bold, 16, MUTED)
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sprig_node = _sprig()
	head.add_child(sprig_node)
	passage_flow = HFlowContainer.new()
	passage_flow.add_theme_constant_override("h_separation", 14)
	passage_flow.add_theme_constant_override("v_separation", 4)
	passage_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(passage_flow)
	status_label = Look.label(v, "", f_ui, 16, MUTED)


## A sage sprig for the card corner: a stem with three leaves (drawn at 0.6x).
func _sprig() -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(20, 26)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2(0.6, 0.6))
		c.draw_line(Vector2(17, 42), Vector2(17, 6), SAGE, 2.0, true)
		for k in 3:
			var side := -1.0 if k % 2 == 0 else 1.0
			c.draw_colored_polygon(_leaf(Vector2(17 + side * 7.0, 30.0 - k * 9.0), -0.5 * side, 8.0, 4.0), SAGE))
	return c


func _leaf(center: Vector2, angle: float, rx: float, ry: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in 14:
		var t := TAU * k / 14.0
		pts.append(center + Vector2(cos(t) * rx, sin(t) * ry).rotated(angle))
	return pts


## Docked clue bar, keyboard and actions (scripts/dock.gd). Signals route to the flow below.
func _build_dock() -> void:
	dock = Dock.new()
	dock.setup(motion, {"serif": f_serif, "ui": f_ui, "ui_bold": f_ui_bold})
	add_child(dock)
	dock.typed.connect(type_letter)
	dock.undo_pressed.connect(undo)
	dock.clear_pressed.connect(clear_answer)
	dock.hint_pressed.connect(hint_letter)
	dock.check_pressed.connect(check_answers)
	dock.coach_ok_pressed.connect(_advance_coach)
	dock.step_pressed.connect(browse)
	dock.slot_pressed.connect(set_cursor)
	dock.minimum_size_changed.connect(_layout)


func _layout() -> void:
	if dock == null or not is_inside_tree():
		return
	var ins := SafeArea.insets(get_viewport())
	var h := dock.get_combined_minimum_size().y
	dock.offset_left = ins["left"]
	dock.offset_right = -ins["right"]
	dock.offset_bottom = -ins["bottom"]
	dock.offset_top = -ins["bottom"] - h
	margin.add_theme_constant_override("margin_bottom", int(ceil(h)) + 18)


# ── button and surface helpers ──────────────────────────────────────────────
func _pill(parent: Node, text: String, cb: Callable, primary: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 52)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fill := PLUM if primary else CARD
	var ink := CARD if primary else PLUM
	var pressed := Look.box(PLUM.lightened(0.2), 12, PLUM, 1) if primary else Look.box(BLUSH, 12, PLUM, 1)
	Look.dress(b, {"normal": Look.key(fill, 12, PLUM, 2), "hover": Look.key(fill.lightened(0.14), 12, PLUM, 2),
		"pressed": pressed, "disabled": Look.box(LINEN.darkened(0.04), 12, RULE, 1),
		"focus": Look.focus_ring(PLUM, 12), "ink": ink, "ink_disabled": MUTED}, f_ui_bold, 18)
	b.pressed.connect(func() -> void:
		motion.press(b)
		cb.call())
	parent.add_child(b)
	return b


func _text_button(parent: Node, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(84, 48)
	var clear := Look.box(Color(0, 0, 0, 0), 10, Color(0, 0, 0, 0), 0)
	Look.dress(b, {"normal": clear, "hover": Look.box(CARD, 10, RULE, 1), "pressed": Look.box(BLUSH, 10, PLUM, 1),
		"disabled": clear, "focus": Look.focus_ring(PLUM, 10), "ink": PLUM, "ink_disabled": MUTED}, f_ui_bold, 17)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _underline(fill: Color, edge: Color, width: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = edge
	s.border_width_bottom = width
	s.set_corner_radius_all(4)
	s.set_content_margin_all(0)
	return s


func _free_children(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()


# ── puzzle flow ─────────────────────────────────────────────────────────────
func _index_puzzle() -> void:
	var p := puzzle()
	var phrase: String = p["phrase"]
	link = []
	word_of = []
	var word := 0
	var in_word := false
	for pos in phrase.length():
		link.append([])
		word_of.append(0)
		var ch := phrase.substr(pos, 1)
		if ch == " ":
			in_word = false
		else:
			if not in_word:
				word += 1
			in_word = true
			word_of[pos] = word
	for i in p["items"].size():
		var positions: Array = p["items"][i]["positions"]
		for j in positions.size():
			link[positions[j]] = [i, j]
	linked_order.clear()
	for pos in phrase.length():
		if not (link[pos] as Array).is_empty():
			linked_order.append(pos)


func _build_passage() -> void:
	_free_children(passage_flow)
	var phrase: String = puzzle()["phrase"]
	slot_nodes.clear()
	slot_num.clear()
	slot_letter.clear()
	slot_nodes.resize(phrase.length())
	slot_num.resize(phrase.length())
	slot_letter.resize(phrase.length())
	var row: HBoxContainer = null
	for pos in phrase.length():
		var ch := phrase.substr(pos, 1)
		if ch == " ":
			row = null
			continue
		if row == null:
			row = HBoxContainer.new()
			row.add_theme_constant_override("separation", 3)
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.set_meta("positions", [])
			row.gui_input.connect(_on_word_input.bind(row))
			passage_flow.add_child(row)
		var slot := _make_slot(pos, ch)
		row.add_child(slot)
		slot_nodes[pos] = slot
		var positions: Array = row.get_meta("positions")
		positions.append(pos)
		row.set_meta("positions", positions)
		if not (link[pos] as Array).is_empty():
			row.mouse_filter = Control.MOUSE_FILTER_STOP


func _make_slot(pos: int, ch: String) -> PanelContainer:
	var slot := PanelContainer.new()
	slot.custom_minimum_size = Vector2(22, 56)
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(v)
	var num := Look.label(v, "", f_ui_bold, 16, PLUM, HORIZONTAL_ALIGNMENT_CENTER, false)
	num.custom_minimum_size = Vector2(0, 18)
	var letter := Look.label(v, ch, f_serif, 26, PLUM, HORIZONTAL_ALIGNMENT_CENTER, false)
	letter.custom_minimum_size = Vector2(0, 38)
	slot_num[pos] = num
	slot_letter[pos] = letter
	return slot


## The word row is the tap target: slots ignore mouse, so a tap anywhere on the word counts.
func _on_word_input(event: InputEvent, row: HBoxContainer) -> void:
	var mouse_press: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	var touch_press: bool = event is InputEventScreenTouch and event.pressed
	if mouse_press or touch_press:
		_word_tap(row, event.position.x)


## Selects the clue of the linked letter in this word nearest to x (row-local coordinates).
func _word_tap(row: HBoxContainer, x: float) -> void:
	var positions: Array = row.get_meta("positions", [])
	var centers: Array = []
	var linked: Array = []
	for pos in positions:
		var slot: Control = slot_nodes[pos]
		centers.append(slot.position.x + slot.size.x / 2.0)
		linked.append(not (link[pos] as Array).is_empty())
	var k := R.nearest_linked(centers, linked, x)
	if k >= 0:
		_slot_tapped(int(positions[k]))


func _slot_tapped(pos: int) -> void:
	var l: Array = link[pos]
	if l.is_empty():
		return
	motion.press(slot_nodes[pos])
	if coach_step == 2:
		coach_step = 3
		persist()
	selected = int(l[0])
	cursor = int(l[1])
	along_note = true
	written = []
	render()


func _open_puzzle(animate: bool) -> void:
	_index_puzzle()
	_build_passage()
	clues.build(puzzle())
	wrong.clear()
	selected = clampi(selected, 0, puzzle()["items"].size() - 1)
	cursor = _first_blank(selected)
	along_note = false
	last_hint = ""
	render()
	_layout()
	if animate and is_inside_tree():
		motion.slide_swap(passage_card, 1)
		motion.stagger_in(clues.cards)


func level(i: int) -> void:
	_close_sheets()
	index = posmod(i, R.PUZZLES.size())
	a = R.blank(puzzle())
	selected = 0
	history.clear()
	note = "New note. Tap a clue to begin."
	written = []
	persist()
	_open_puzzle(true)
	scroll.scroll_vertical = 0


func today_index() -> int:
	var first := R.MINIS.size()
	return first + posmod(int(Time.get_unix_time_from_system() / 86400), R.PUZZLES.size() - first)


func daily() -> void:
	level(today_index())


## After the first warm-up a new player goes on to the first full acrostic.
func next_note() -> void:
	var first := R.MINIS.size()
	if index == 0 and not solved.has(1):
		for i in range(first, R.PUZZLES.size()):
			if not solved.has(i):
				level(i)
				return
	level(first if index == R.PUZZLES.size() - 1 else index + 1)


func _first_blank(i: int) -> int:
	return maxi(0, String(a[i]).find(R.BLANK))


func _answer(i: int) -> String:
	return puzzle()["items"][i]["answer"]


func pick(i: int) -> void:
	selected = clampi(i, 0, puzzle()["items"].size() - 1)
	cursor = _first_blank(selected)
	along_note = false
	written = []
	render()


## A letter of the selected answer was tapped in the clue bar.
func set_cursor(j: int) -> void:
	along_note = false
	written = []
	cursor = clampi(j, 0, _answer(selected).length() - 1)
	render()


## ‹ / › in the clue bar: the next clue still open, skipping completed ones when any remain.
func step_clue(dir: int) -> void:
	var items: Array = puzzle()["items"]
	var n := items.size()
	var target := posmod(selected + dir, n)
	for k in range(1, n):
		var i := posmod(selected + dir * k, n)
		if a[i] != items[i]["answer"]:
			target = i
			break
	pick(target)


## The player asked for another clue with ‹ or ›: bring its card into view too.
func browse(dir: int) -> void:
	step_clue(dir)
	if is_inside_tree():
		_reveal.call_deferred(clues.cards[selected])


## Scrolls so that a control is clear of the top edge and of the docked keyboard.
func _reveal(control: Control) -> void:
	if not is_instance_valid(control) or not control.is_inside_tree():
		return
	var r := control.get_global_rect()
	var top := scroll.get_global_rect().position.y + 8.0
	var bottom := dock.get_global_rect().position.y - 8.0
	if r.end.y > bottom:
		scroll.scroll_vertical += int(ceil(minf(r.end.y - bottom, r.position.y - top)))
	elif r.position.y < top:
		scroll.scroll_vertical -= int(ceil(top - r.position.y))


func _clear_wrong_for(i: int) -> void:
	for j in _answer(i).length():
		wrong.erase("%d:%d" % [i, j])


func _coach_to(step: int) -> void:
	if coach_step < step and coach_step < COACH.size():
		coach_step = step


## The next linked place along the note in one direction whose answer is not finished
## (and, with blank_only, that holds no letter). [] when there is none.
func _note_step(from: int, dir: int, blank_only: bool) -> Array:
	var n := from + dir
	while n >= 0 and n < linked_order.size():
		var l: Array = link[linked_order[n]]
		if a[l[0]] != _answer(l[0]) and (not blank_only or String(a[l[0]]).substr(l[1], 1) == R.BLANK):
			return l
		n += dir
	return []


## After a keystroke. Filling an empty square runs on to the next empty one; typing over
## a letter moves to the very next square, so a wrong word can be retyped in place.
func _advance(over: bool) -> void:
	var typed: String = a[selected]
	if along_note:
		var k := linked_order.find(_pos_of(selected, cursor))
		var l := _note_step(k, 1, not over)
		if l.is_empty() and not over:
			l = _note_step(-1, 1, true)
		if l.is_empty():
			l = _note_step(k, 1, false)
		if not l.is_empty():
			selected = l[0]
			cursor = l[1]
		return
	var next := -1
	if not over:
		next = typed.find(R.BLANK, cursor + 1)
		if next < 0:
			next = typed.find(R.BLANK)
	cursor = next if next >= 0 else mini(cursor + 1, typed.length() - 1)


## Everything undo has to bring back.
func _remember() -> void:
	history.append({"a": a.duplicate(), "selected": selected, "cursor": cursor, "along": along_note})


func type_letter(c: String) -> void:
	var p := puzzle()
	if R.complete(p, a):
		return
	if c == "":
		_erase()
		return
	if a[selected] == _answer(selected):
		note = "Clue %s is complete." % char(65 + selected)
		if along_note:
			_advance(true)
		render()
		return
	var i := selected
	var j := cursor
	var over := String(a[i]).substr(j, 1) != R.BLANK
	_remember()
	_clear_wrong_for(i)
	a[i] = R.put(a[i], j, c)
	written = [i, j]
	_coach_to(1)
	_advance(over)
	_settle_letter(i, j, "Letter linked to the note.")


## Back takes out the letter just typed; after that it works backwards, square by square,
## passing over finished answers.
func _erase() -> void:
	var at: Array = written
	written = []
	if not at.is_empty() and a[at[0]] != _answer(at[0]) and String(a[at[0]]).substr(at[1], 1) != R.BLANK:
		selected = at[0]
		cursor = at[1]
	elif String(a[selected]).substr(cursor, 1) == R.BLANK or a[selected] == _answer(selected):
		if along_note:
			var l := _note_step(linked_order.find(_pos_of(selected, cursor)), -1, false)
			if not l.is_empty():
				selected = l[0]
				cursor = l[1]
		else:
			cursor = maxi(0, cursor - 1)
	if String(a[selected]).substr(cursor, 1) == R.BLANK or a[selected] == _answer(selected):
		render()
		return
	_remember()
	_clear_wrong_for(selected)
	a[selected] = R.put(a[selected], cursor, R.BLANK)
	note = ""
	persist()
	render()


## Gentle hint: writes one correct letter where the player is. Not counted or penalised.
func hint_letter() -> void:
	var p := puzzle()
	var j := R.hint_at(p, a, selected, cursor)
	if R.complete(p, a) or j < 0:
		return
	var i := selected
	var over := String(a[i]).substr(j, 1) != R.BLANK
	_remember()
	written = []
	_clear_wrong_for(i)
	a[i] = R.put(a[i], j, _answer(i).substr(j, 1))
	last_hint = "Letter %d of clue %s is %s." % [j + 1, char(65 + i), _answer(i).substr(j, 1)]
	cursor = j
	_advance(over)
	_coach_to(1)
	_settle_letter(i, j, "Hint: " + last_hint.substr(0, 1).to_lower() + last_hint.substr(1))


## Shared tail of typing and hinting letter j of clue i: note, save, redraw, animate, then move on.
func _settle_letter(i: int, j: int, fallback: String) -> void:
	var p := puzzle()
	var solved_now := R.complete(p, a)
	var newly_done: bool = a[i] == _answer(i)
	if solved_now:
		note = "The note is revealed."
	elif newly_done:
		note = "Clue %s is complete." % char(65 + i)
	else:
		note = fallback
	if newly_done:
		_coach_to(2)
	# A letter into a blank note starts a new round.
	if history.back()["a"] == R.blank(p):
		counted = false
	var new_finish: bool = solved_now and not counted
	if new_finish:
		counted = true
	var saved := persist()
	render()
	_pop_letter(i, j)
	if newly_done and not solved_now:
		_sweep_clue(i)
		if not along_note:
			step_clue(1)
	if along_note and not solved_now:
		_reveal.call_deferred(slot_nodes[_pos_of(selected, cursor)])
	if solved_now:
		_ceremony()
	if new_finish and saved:
		_round_finished()


func undo() -> void:
	if not history.is_empty():
		var back: Dictionary = history.pop_back()
		a = back["a"]
		selected = back["selected"]
		cursor = back["cursor"]
		along_note = back["along"]
		written = []
		wrong.clear()
		persist()
		note = "Undone."
		render()


func clear_answer() -> void:
	if R.filled(a[selected]) == 0:
		return
	_remember()
	written = []
	a[selected] = R.BLANK.repeat(_answer(selected).length())
	cursor = 0
	_clear_wrong_for(selected)
	note = "Cleared clue %s." % char(65 + selected)
	persist()
	render()


func check_answers() -> void:
	var answer: String = _answer(selected)
	if R.filled(a[selected]) == 0:
		note = "Type an answer first, then check it."
		render()
		return
	wrong.clear()
	var bad: Array = []
	for j in answer.length():
		if a[selected][j] != R.BLANK and a[selected][j] != answer[j]:
			wrong["%d:%d" % [selected, j]] = true
			bad.append(j + 1)
	if bad.is_empty():
		note = "Clue %s is right so far." % char(65 + selected)
	else:
		var numbers := ""
		for n in bad:
			numbers += (", " if numbers != "" else "") + str(n)
		note = "Check this letter: letter %s of clue %s does not match." % [numbers, char(65 + selected)]
		for key in wrong:
			var parts: PackedStringArray = str(key).split(":")
			var k := int(parts[1])
			motion.shake(clues.cells[selected][k], 5.0)
			motion.shake(slot_nodes[_pos_of(selected, k)], 4.0)
	render()


## The letters in the linked places [from, to) of the note, in reading order.
func reveal_text(from: int, to: int) -> String:
	var out := ""
	for k in range(from, to):
		var l: Array = link[linked_order[k]]
		out += String(a[l[0]]).substr(l[1], 1)
	return out


func _pos_of(i: int, j: int) -> int:
	return int(puzzle()["items"][i]["positions"][j])


func _pop_letter(i: int, j: int) -> void:
	motion.pop(clues.cells[i][j])
	var tw := create_tween()
	tw.tween_interval(0.06)
	tw.tween_callback(_late_pop.bind((slot_nodes[_pos_of(i, j)] as Object).get_instance_id()))


## Bound by instance id: the slot may be freed (new note) before the 60 ms delay ends.
func _late_pop(id: int) -> void:
	var node := instance_from_id(id) as Control
	if node != null and node.is_inside_tree():
		motion.pop(node)


func _sweep_clue(i: int) -> void:
	var cells: Array = []
	for j in puzzle()["items"][i]["positions"].size():
		cells.append(slot_nodes[_pos_of(i, j)])
	motion.sweep(cells, BLUSH)
	motion.pop(clues.cards[i], 0.6)


# ── render (updates existing nodes only) ───────────────────────────────────
func render() -> void:
	var p := puzzle()
	var done := R.complete(p, a)
	title_sub.text = _name_of(index) + (" · today" if index == today_index() else "")
	_render_passage(p)
	clues.render(p, a, selected, wrong, -1 if done else cursor)
	_render_dock(p, done)


func _render_passage(p: Dictionary) -> void:
	var phrase: String = p["phrase"]
	for pos in phrase.length():
		var slot: PanelContainer = slot_nodes[pos]
		if slot == null:
			continue
		var ch := phrase.substr(pos, 1)
		var num: Label = slot_num[pos]
		var letter: Label = slot_letter[pos]
		var l: Array = link[pos]
		if l.is_empty():
			num.text = " "
			letter.text = ch
			slot.add_theme_stylebox_override("panel", _underline(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0))
			if ch.to_upper() != ch.to_lower():
				slot.accessibility_name = "Given letter %d, word %d: %s" % [pos + 1, word_of[pos], ch]
			else:
				slot.accessibility_name = "Punctuation %s" % ch
			continue
		var i: int = l[0]
		var j: int = l[1]
		var typed: String = String(a[i]).substr(j, 1).strip_edges()
		var is_sel := i == selected
		var bad := wrong.has("%d:%d" % [i, j])
		letter.text = typed
		num.text = char(65 + i)
		num.add_theme_color_override("font_color", PLUM if is_sel else MUTED)
		var fill := BLUSH if is_sel else Color(0, 0, 0, 0)
		var edge := PLUM if (typed != "" or bad) else MUTED
		var box := _underline(fill, edge, 4 if bad else 2)
		if is_sel and j == cursor and not R.complete(puzzle(), a):
			box.set_border_width_all(2)
			box.border_color = PLUM
		slot.add_theme_stylebox_override("panel", box)
		slot.accessibility_name = "Note letter %d, word %d: %s, from clue %s" % [
			pos + 1, word_of[pos], ("letter " + typed) if typed != "" else "empty", char(65 + i)]


func _render_dock(p: Dictionary, done: bool) -> void:
	var items: Array = p["items"]
	var typed: String = a[selected]
	var bad: Array = []
	for j in typed.length():
		if wrong.has("%d:%d" % [selected, j]):
			bad.append(j)
	status_label.text = note if note != "" else "Tap a clue, then type its answer."
	dock.show_state({"done": done, "coaching": coach_step < COACH.size() and not done,
		"coach": COACH[mini(coach_step, COACH.size() - 1)], "letter": char(65 + selected),
		"clue": items[selected]["clue"], "answer_len": items[selected]["answer"].length(),
		"typed": typed, "bad": bad, "cursor": -1 if done else cursor, "can_step": items.size() > 1,
		"can_undo": not history.is_empty(), "can_edit": not done,
		"clue_done": a[selected] == items[selected]["answer"]})


func _advance_coach() -> void:
	if coach_step < COACH.size():
		coach_step += 1
		persist()
		render()


# ── completion ceremony ─────────────────────────────────────────────────────
func _ceremony() -> void:
	var cells: Array = []
	for pos in slot_nodes.size():
		if slot_nodes[pos] != null and not (link[pos] as Array).is_empty():
			cells.append(slot_nodes[pos])
	motion.sweep(cells, BLUSH)
	motion.pop(sprig_node, 1.4)
	motion.celebrate(fx_layer, passage_card.get_global_rect().get_center(), [BLUSH, SAGE, CARD])
	var delay := 0.0 if motion.reduced_motion else 0.9
	get_tree().create_timer(delay).timeout.connect(_show_revealed)


func _show_revealed() -> void:
	if not is_inside_tree() or not R.complete(puzzle(), a):
		return
	var card := _sheet(false)
	card.name = "RevealedCard"
	var title := Look.label(card, "The note is revealed.", f_serif_bold, 26, PLUM, HORIZONTAL_ALIGNMENT_CENTER)
	title.accessibility_name = "The note is revealed"
	var passage := Look.label(card, sentence(puzzle()["phrase"]), f_serif, 22, PLUM, HORIZONTAL_ALIGNMENT_CENTER)
	if puzzle().has("title"):
		Look.label(card, "The first letters of the answers spell %s." % puzzle()["title"], f_ui_bold, 17, PLUM, HORIZONTAL_ALIGNMENT_CENTER)
	Look.label(card, "Kept in your Notebook. Reread it any time.", f_ui, 17, MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	card.add_child(row)
	_pill(row, "Notebook", _open_notebook, false)
	var nx := _pill(row, "Next note", next_note, true)
	nx.grab_focus.call_deferred()
	if not motion.reduced_motion:
		passage.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(passage, "modulate:a", 1.0, 0.5).set_delay(0.1)
	Feedback.play("chime", self)
	# The pause is counted from the card, not from the last letter.
	if not _review_rest.is_stopped():
		_review_rest.start()


# ── review request ──────────────────────────────────────────────────────────
## Every finished note counts. Only counts and days are kept, on the device.
func _round_finished() -> void:
	review.record_completion(review.completions() + 1)
	_review_rest.start()


## A tap or key means the player is busy; the request then waits for the next finished note.
func _input(event: InputEvent) -> void:
	if event.is_pressed():
		_review_rest.stop()


## The store's own review prompt, only at a pause over a finished note (foundry/review_gate.gd).
func _ask_for_review() -> void:
	if not R.complete(puzzle(), a):
		return
	# The finished note's own card may stay up; the Menu and the Notebook may not.
	if sheet_layer.get_child_count() > 0 and sheet_layer.find_child("RevealedCard", true, false) == null:
		return
	review.maybe_request_review(RELEASE, true)


## Words that keep their capital inside a sentence.
const PROPER := ["January", "April", "June", "July", "August", "September", "October",
	"December", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday", "Christmas"]


## The passage as a person writes it: capitals only at the start of a sentence and for "I".
static func sentence(phrase: String) -> String:
	var out := phrase.to_lower()
	for name in PROPER:
		out = out.replace(name.to_lower(), name)
	var start := true
	for k in out.length():
		var c := out[k]
		var alone := (k == 0 or out[k - 1] == " ") and (k == out.length() - 1 or out[k + 1] in [" ", ",", ".", "'"])
		if c != c.to_lower() and start:
			start = false
		elif c.to_upper() != c and (start or (c == "i" and alone)):
			out[k] = c.to_upper()
			start = false
		elif c == ".":
			start = true
		elif c.to_upper() != c:
			start = false
	return out


func _name_of(i: int) -> String:
	var first := R.MINIS.size()
	if i < first:
		return "Warm-up %d of %d" % [i + 1, first]
	return "Acrostic %d of %d" % [i - first + 1, R.PUZZLES.size() - first]


func _open_help() -> void:
	var v := _sheet(true)
	Help.fill(v, {"serif": f_serif, "serif_bold": f_serif_bold, "ui": f_ui, "ui_bold": f_ui_bold}, last_hint, get_viewport_rect().size.y)
	_pill(v, "Close", _close_sheets, false)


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
	dim.color = Color(PLUM, 0.42)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			_close_sheets())
	sheet_layer.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.box(CARD, 18, RULE, 1, Color(0, 0, 0, 0.25), 24, Vector2(0, 8), Vector4(20, 20, 20, 20)))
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


## Every note in order: kept notes can be reread; unsolved notes show only their shape.
func _open_notebook() -> void:
	var v := _sheet(true)
	Look.label(v, "Notebook", f_serif_bold, 30, PLUM)
	Look.label(v, "%d of %d notes kept. Every note you reveal stays here to reread." % [solved.size(), R.PUZZLES.size()], f_ui, 17, MUTED)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, minf(get_viewport_rect().size.y * 0.55, 480))
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 10)
	sc.add_child(inner)
	var today := today_index()
	var first := R.MINIS.size()
	Look.label(inner, "Full acrostics", f_ui_bold, 18, PLUM)
	for i in range(first, R.PUZZLES.size()):
		_notebook_entry(inner, i, today)
	Look.label(inner, "Warm-ups", f_ui_bold, 18, PLUM)
	for i in first:
		_notebook_entry(inner, i, today)
	_pill(v, "Close", _close_sheets, false)


## One Notebook entry for note i. today is the index of today's note.
func _notebook_entry(parent: Node, i: int, today: int) -> void:
	var kept: bool = solved.has(i)
	var is_open: bool = i == index and not kept
	var pc := PanelContainer.new()
	pc.name = "NoteEntry%d" % i
	pc.add_theme_stylebox_override("panel", Look.box(LINEN, 12, RULE, 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(14, 10, 14, 10)))
	parent.add_child(pc)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 6)
	pc.add_child(cv)
	var title := _name_of(i)
	if i == today:
		title += " · today's note"
	if kept:
		title += " · kept"
	Look.label(cv, title, f_ui_bold, 16, MUTED)
	var phrase: String = R.PUZZLES[i]["phrase"]
	if kept:
		Look.label(cv, sentence(phrase), f_serif, 19, PLUM)
		var reread := _pill(cv, "Reread this note", _reread.bind(i), false)
		reread.accessibility_name = "Reread %s" % _name_of(i)
	else:
		var shape_label := Look.label(cv, R.shape(phrase), f_serif, 19, MUTED)
		shape_label.accessibility_name = "%s, not solved yet" % _name_of(i)
		if is_open:
			var back := _pill(cv, "Back to this note", _close_sheets, false)
			back.accessibility_name = "Back to %s" % _name_of(i)
		else:
			var open_btn := _pill(cv, "Open this note", _reread.bind(i), false)
			open_btn.accessibility_name = "Open %s" % _name_of(i)


func _open_menu() -> void:
	var v := _sheet(true)
	Look.label(v, "Acrostic Notes", f_serif_bold, 30, PLUM)
	Look.label(v, "Answer the clues, or write straight into the note. Each letter appears in both places.", f_ui, 18, PLUM)
	var rm := CheckButton.new()
	rm.text = "Reduce motion"
	rm.name = "ReduceMotionToggle"
	rm.button_pressed = reduced_motion
	rm.add_theme_font_override("font", f_ui_bold)
	rm.add_theme_font_size_override("font_size", 18)
	rm.add_theme_color_override("font_color", PLUM)
	rm.custom_minimum_size.y = 48
	Look.dress_switch(rm, PLUM, RULE.darkened(0.15), CARD)
	rm.toggled.connect(func(on: bool) -> void:
		reduced_motion = on
		motion.reduced_motion = on
		persist())
	v.add_child(rm)
	Feedback.attach_toggles(self)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	_pill(row, "Daily note", daily, false)
	_pill(row, "Restart note", restart_note, false)
	_pill(v, "Replay tips", replay_tips, false)
	Look.label(v, "No ads, no account. Plays offline. Sends anonymous usage statistics (you can switch this off).", f_ui, 16, MUTED)
	_pill(v, "Close", _close_sheets, false)


func _reread(i: int) -> void:
	level(i)


func replay_tips() -> void:
	coach_step = 0
	_close_sheets()
	persist()
	render()


func restart_note() -> void:
	_close_sheets()
	if a == R.blank(puzzle()):
		return
	_remember()
	written = []
	a = R.blank(puzzle())
	selected = 0
	cursor = 0
	along_note = false
	note = "Fresh note. Undo brings your letters back."
	persist()
	render()


# ── QA hooks (tools/qa_shot.gd) ─────────────────────────────────────────────
func qa_reset(_seed: int) -> void:
	index = 0
	a = R.blank(puzzle())
	selected = 0
	cursor = 0
	along_note = false
	last_hint = ""
	solved.clear()
	history.clear()
	coach_step = COACH.size()
	note = ""
	_open_puzzle(false)


func qa_play_moves(n: int) -> void:
	var count := 0
	for i in puzzle()["items"].size():
		pick(i)
		for c in puzzle()["items"][i]["answer"]:
			if count >= n:
				return
			type_letter(c)
			count += 1


## Screenshot states for capture tools (no effect on play).
func qa_mode(mode: String) -> void:
	match mode:
		"mid":
			qa_reset(0)
			qa_play_moves(13)
		"win", "solved":
			qa_reset(0)
			qa_play_moves(999)
		"menu":
			qa_reset(0)
			qa_play_moves(13)
			_open_menu()
		"full", "fullwin":
			qa_reset(0)
			level(R.MINIS.size())
			coach_step = COACH.size()
			note = ""
			qa_play_moves(34 if mode == "full" else 999)
		"help":
			qa_reset(0)
			_open_help()
		"notebook":
			qa_reset(0)
			solved = [0, 2]
			_open_notebook()
