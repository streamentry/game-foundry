extends Control
## Erne Spotter: the corner on the table and what the player does to it. The words are words.gd,
## the crossing is grid.gd, the choice of words spotter.gd, the filling corner.gd; grid_view.gd
## draws the squares and sheets.gd everything that lies over them. See ../DESIGN.md.

const Words = preload("res://scripts/words.gd")
const Grid = preload("res://scripts/grid.gd")
const Spotter = preload("res://scripts/spotter.gd")
const Corner = preload("res://scripts/corner.gd")
const Save = preload("res://scripts/save.gd")
const Palette = preload("res://scripts/palette.gd")
const GridView = preload("res://scripts/grid_view.gd")
const MarkButton = preload("res://scripts/mark_button.gd")
const ErneArt = preload("res://scripts/erne_art.gd")
const Sheets = preload("res://scripts/sheets.gd")
const Nudges = preload("res://scripts/nudges.gd")
const QaStage = preload("res://scripts/qa_stage.gd")
const I18n = preload("res://scripts/i18n.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const Look = preload("res://scripts/kit/skin.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")
const Telemetry = preload("res://scripts/telemetry/telemetry.gd")

const RELEASE := 1  # the store build number; raise with every store release (review request limit)
const GUARD_MS := 400  # taps are deaf this long after a screen changes, so a double tap cannot play
const LETTERS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
## Crossword fill is full of vowels, so they have a row of their own, with erase and the eye.
const VOWELS := "AEIOU"
const CONSONANTS := "BCDFGHJKLMNPQRSTVWXYZ"
const KEY_H := 44.0
const GAP := 4
const CLUE_FONT := 22  # the clue, in the title face, on a card of its own
const CLUE_PAD := 4.0  # the card's top and bottom padding; grid_limits() reserves the same
const TITLE_FONT := "res://fonts/Bitter-Variable.ttf"
const TEXT_FONT := "res://fonts/SourceSans3-Variable.ttf"

var data: Dictionary = {}
var corner := Corner.new()
var sheets: Sheets
var review := ReviewBridge.new()
var nudges := Nudges.new()
var motion := Motion.new()
var instant := false  # headless tests and captures: no guard, no waiting
var pal: Dictionary = {}
var f_title: Font
var f_ui: Font
var f_bold: Font
var message := ""  # a line that replaces "4 letters · ..." until the next move
var message_is_english := false  # it is a word and its field note
var last_word := ""  # the last word found or peeked, for "Why?" on the help sheet
var results: Array = []
var open_url: Callable = OS.shell_open  # replaced by tests, so none opens a browser
var clipboard: Callable = DisplayServer.clipboard_get  # replaced by tests
var quit_app: Callable  # replaced by tests, so no test really quits
var _back_frame := -9

var frame: MarginContainer
var sheet_root: Control
var grid_view: GridView
var title_label: Label
var pips: Control
var meta_label: Label
var clue_label: Label
var keys_box: GridContainer
var body: BoxContainer
var side: VBoxContainer
var _muted_until := 0
var _wide := false


func _ready() -> void:
	quit_app = get_tree().quit
	instant = DisplayServer.get_name() == "headless"
	motion.owner = self
	review.load_state()
	Display.watch(self)
	get_viewport().size_changed.connect(_resized)
	get_tree().quit_on_go_back = false
	var t := Telemetry.instance()
	if t != null:
		t.allow_events(["puzzle_start", "puzzle_complete", "hint_used"])
	_adopt(Save.read())


## Takes over a notebook (at launch, or from a restored backup).
func _adopt(d: Dictionary) -> void:
	data = d
	motion.reduced_motion = bool(data["reduced_motion"])
	message = ""
	message_is_english = false
	last_word = ""
	var kept := Corner.new()
	var whole := kept.from_dict(data["board"], Words.has) and not kept.done()
	corner = kept if whole else Corner.new()
	rebuild()
	if not whole:
		next_corner()


func adopt_backup(text: String) -> bool:
	var d := Save.restore(text)
	if d.is_empty():
		return false
	Save.keep_copy(Save.BEFORE_RESTORE)  # what was here is set aside, not lost
	Save.apply_settings(text)
	_adopt(d)
	persist()
	return true


func persist() -> void:
	data["reduced_motion"] = motion.reduced_motion
	data["board"] = {} if corner.done() or corner.words.is_empty() else corner.to_dict()
	Save.write(data)


# ── building the screen ─────────────────────────────────────────────────────
## Builds the whole screen again, for a new language, look or orientation.
func rebuild() -> void:
	I18n.apply(str(data["lang"]))
	pal = Palette.tokens(str(data["look"]))
	if sheets != null:
		sheets._drop()  # its layer goes with the old screen; the object stays, so its buttons still work
	# The old screen's notch listeners go with it, or each resize would call into freed controls.
	for link in get_viewport().size_changed.get_connections():
		var call: Callable = link["callable"]
		var held := call.get_bound_arguments()
		if held.size() == 1 and (is_same(held[0], frame) or is_same(held[0], sheet_root)):
			get_viewport().size_changed.disconnect(call)
	for child in get_children():
		if child.name != "FeedbackAudio":
			remove_child(child)
			child.queue_free()
	f_title = Look.font(TITLE_FONT, 700)
	f_ui = Look.font(TEXT_FONT, 500)
	f_bold = Look.font(TEXT_FONT, 700)
	# Greek headings fall to the text face, which has the letters Bitter lacks.
	if not I18n.attach_fallbacks([f_ui, f_bold, f_title]):
		push_warning("No readable font for %s; showing English" % TranslationServer.get_locale())
		TranslationServer.set_locale("en")
	RenderingServer.set_default_clear_color(pal["bg"])
	var backdrop := ColorRect.new()
	backdrop.color = pal["bg"]
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	frame = MarginContainer.new()
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	for edge in ["left", "right"]:
		frame.add_theme_constant_override("margin_" + edge, 8)
	for edge in ["top", "bottom"]:
		frame.add_theme_constant_override("margin_" + edge, 6)
	add_child(frame)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", GAP)
	frame.add_child(column)
	column.add_child(_build_top())
	var size := get_viewport_rect().size
	_wide = size.x > size.y * 1.1
	body = BoxContainer.new()
	body.vertical = not _wide
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	column.add_child(body)
	grid_view = GridView.new()
	grid_view.name = "GridView"
	grid_view.layout_direction = Control.LAYOUT_DIRECTION_LTR  # the words are English in every language
	grid_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid_view.clip_contents = true
	grid_view.square_pressed.connect(on_square)
	body.add_child(grid_view)
	side = VBoxContainer.new()
	side.add_theme_constant_override("separation", GAP)
	side.size_flags_vertical = Control.SIZE_SHRINK_CENTER if _wide else Control.SIZE_SHRINK_END
	if _wide:
		side.custom_minimum_size.x = 360
	body.add_child(side)
	_build_clue(side)
	_build_keys(side)
	sheet_root = Control.new()
	sheet_root.name = "SheetRoot"
	sheet_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	sheet_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sheet_root)
	if sheets == null:
		sheets = Sheets.new(self)
	SafeArea.attach(frame)
	SafeArea.attach(sheet_root)
	if not corner.words.is_empty():
		grid_view.open(corner, pal, f_title)
	Display.apply(self)
	refresh()


func _build_top() -> Control:
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	var guide := icon_button("guide", "Field guide")
	guide.name = "GuideButton"
	guide.pressed.connect(func() -> void:
		if awake() and not sheets.is_open():
			sheets.open_guide())
	top.add_child(guide)
	var middle := VBoxContainer.new()
	middle.add_theme_constant_override("separation", 0)
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(middle)
	title_label = Label.new()
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_override("font", f_title)
	title_label.add_theme_font_size_override("font_size", 20)
	title_label.add_theme_color_override("font_color", pal["ink"])
	title_label.clip_text = true
	middle.add_child(title_label)
	pips = Control.new()
	pips.custom_minimum_size.y = 16
	pips.draw.connect(_draw_pips)
	middle.add_child(pips)
	var help := icon_button("", "Help")
	help.name = "HelpButton"
	help.text = "?"
	help.pressed.connect(func() -> void:
		if awake() and not sheets.is_open():
			sheets.open_help())
	top.add_child(help)
	return top


func _draw_pips() -> void:
	var n := corner.words.size()
	if n == 0:
		return
	var step := 16.0
	var left := (pips.size.x - step * (n - 1)) / 2.0
	var mid := pips.size.y / 2.0
	for i in n:
		var at := Vector2(left + step * i, mid)
		if i < corner.found_count():
			pips.draw_circle(at, 6.0, pal["ink"])
		else:
			# A 2 px ring whose outer edge is also at radius 6, the same size as a filled dot.
			pips.draw_arc(at, 5.0, 0, TAU, 24, pal["edge"], 2.0, true)


## A square button that draws its own icon. `spoken` is its name for screen readers.
func icon_button(mark: String, spoken: String) -> Button:
	var b := MarkButton.new()
	b.custom_minimum_size = Vector2(48, 48)
	b.focus_mode = Control.FOCUS_ALL
	Look.dress(b, {"normal": Look.box(pal["panel"], 10, pal["key_edge"], 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4.ZERO),
		"hover": Look.box(pal["panel"], 10, pal["ink"], 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4.ZERO),
		"pressed": Look.box(pal["word"], 10, pal["ink"], 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4.ZERO),
		"focus": Look.focus_ring(pal["ink"], 10)}, f_title, 24)
	for item in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color", &"font_hover_pressed_color"]:
		b.add_theme_color_override(item, pal["ink"])
	b.set_mark(mark, pal["ink"])
	b.accessibility_name = I18n.t(spoken)
	b.tooltip_text = spoken
	return b


func _build_clue(parent: Node) -> void:
	# The line about the word spans the whole width, so a long note or a long translation stays on two rows.
	meta_label = _line(parent, f_bold, 16, pal["sub"], 2)
	meta_label.name = "Meta"
	var row := HBoxContainer.new()
	row.layout_direction = Control.LAYOUT_DIRECTION_LTR  # an English clue between a left and a right arrow
	row.add_theme_constant_override("separation", GAP)
	parent.add_child(row)
	var back := icon_button("previous", "Previous word")
	back.name = "PreviousWord"
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(func() -> void: on_step(-1))
	row.add_child(back)
	# The clue sits on a card of its own; the arrows stay outside it, at their own size.
	var card := PanelContainer.new()
	card.name = "ClueCard"
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", Look.box(pal["cell"], 10, pal["edge"], 1,
		Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(6, CLUE_PAD, 6, CLUE_PAD)))
	row.add_child(card)
	clue_label = _line(card, f_title, CLUE_FONT, pal["ink"], 2)
	clue_label.name = "Clue"
	clue_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	clue_label.text_direction = Control.TEXT_DIRECTION_LTR
	clue_label.resized.connect(fit_clue)
	var forward := icon_button("next", "Next word")
	forward.name = "NextWord"
	forward.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	forward.pressed.connect(func() -> void: on_step(1))
	row.add_child(forward)


## The clue keeps CLUE_FONT, and goes smaller only when Larger text would need more than three lines.
func fit_clue() -> void:
	var text := clue_label.text
	var width := clue_label.size.x
	if text == "" or width <= 0.0:
		return
	var px := roundi(CLUE_FONT * (Display.LARGE_SCALE if Display.large_text else 1.0))
	while px > 16 and _clue_lines(text, width, px) > 3:
		px -= 1
	if clue_label.get_theme_font_size("font_size") != px:
		clue_label.add_theme_font_size_override("font_size", px)


func _clue_lines(text: String, width: float, px: int) -> int:
	var h := f_title.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, width, px, -1, TextServer.BREAK_WORD_BOUND).y
	return roundi(h / f_title.get_height(px))


## A centred line of text that always keeps room for `rows` lines, so nothing below it jumps.
func _line(parent: Node, font: Font, px: int, colour: Color, rows: int) -> Label:
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.max_lines_visible = rows + 1
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", colour)
	l.custom_minimum_size.y = font.get_height(px) * rows * (Display.LARGE_SCALE if Display.large_text else 1.0)
	parent.add_child(l)
	return l


func _build_keys(parent: Node) -> void:
	keys_box = GridContainer.new()
	keys_box.layout_direction = Control.LAYOUT_DIRECTION_LTR  # A to Z, left to right
	keys_box.columns = 7
	keys_box.add_theme_constant_override("h_separation", GAP)
	keys_box.add_theme_constant_override("v_separation", GAP)
	parent.add_child(keys_box)
	for letter in VOWELS:
		_letter_key(letter, pal["vowel"])
	var erase := _key("")
	erase.name = "EraseKey"
	erase.set_mark("erase", pal["ink"])
	erase.accessibility_name = I18n.t("Erase")
	erase.pressed.connect(on_erase)
	var peek := _key("")
	peek.name = "PeekKey"
	peek.set_mark("peek", pal["ink"])
	peek.accessibility_name = I18n.t("Peek: show one letter")
	peek.pressed.connect(on_peek)
	for letter in CONSONANTS:
		_letter_key(letter, pal["key"])


func _letter_key(letter: String, fill: Color) -> void:
	var b := _key(letter, fill)
	b.name = "Key_" + letter
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.pressed.connect(on_letter.bind(letter))


func _key(text: String, fill: Color = Color(0, 0, 0, 0)) -> Button:
	if fill.a == 0.0:
		fill = pal["key"]
	var b := MarkButton.new()
	b.text = text
	b.custom_minimum_size = Vector2(44, KEY_H)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_ALL
	Look.dress(b, {"normal": Look.box(fill, 8, pal["key_edge"], 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4.ZERO),
		"hover": Look.box(fill, 8, pal["ink"], 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4.ZERO),
		"pressed": Look.box(pal["word"], 8, pal["ink"], 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4.ZERO),
		"focus": Look.focus_ring(pal["ink"], 8)}, f_title, 21)
	for item in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color", &"font_hover_pressed_color"]:
		b.add_theme_color_override(item, pal["ink"])
	keys_box.add_child(b)
	return b


# ── what is shown ───────────────────────────────────────────────────────────
func refresh() -> void:
	if title_label == null:
		return
	title_label.text = I18n.t("Corner %d") % (int(data["corner"]) + (0 if corner.done() else 1))
	title_label.accessibility_name = title_label.text
	pips.queue_redraw()
	if corner.words.is_empty():
		return
	var word := String(corner.word()["word"])
	clue_label.text = Words.clue(word)
	fit_clue()
	var meta := message
	# A field note is English and reads left to right; everything else follows the language.
	meta_label.text_direction = Control.TEXT_DIRECTION_LTR if message_is_english else Control.TEXT_DIRECTION_INHERITED
	if meta == "":
		var first_corner: bool = int(data["corner"]) == 0 and corner.found_count() == 0
		if first_corner and corner.cells.values().all(func(e: Dictionary) -> bool: return e["typed"] == ""):
			meta = I18n.t("Tap a square, then type the word the clue describes.")
		elif first_corner:
			meta = I18n.t("Stuck? The eye shows one letter.")
		else:
			meta = I18n.t("%d letters · %s") % [word.length(), I18n.t(Words.HABITATS[Words.habitat(word)])]
	meta_label.text = meta
	grid_view.refresh()


# ── the player's moves ──────────────────────────────────────────────────────
func awake() -> bool:
	return instant or Time.get_ticks_msec() >= _muted_until


func mute_for_a_moment() -> void:
	_muted_until = Time.get_ticks_msec() + GUARD_MS


func _playing() -> bool:
	return awake() and not corner.done() and not corner.words.is_empty() and not sheets.is_open()


func on_square(cell: Vector2i) -> void:
	if not _playing():
		return
	message = ""
	message_is_english = false
	corner.select_cell(cell)
	Feedback.play("tap", self)
	persist()
	refresh()


func on_step(direction: int) -> void:
	if not _playing():
		return
	message = ""
	message_is_english = false
	corner.step_word(direction)
	Feedback.play("tap", self)
	persist()
	refresh()


func on_letter(letter: String) -> void:
	if not _playing():
		return
	message = ""
	message_is_english = false
	var held := corner.active
	var out := corner.type_letter(letter)
	if out["cell"] == null:
		return
	Feedback.play("place", self)
	_after(out, held)


func on_erase() -> void:
	if not _playing():
		return
	message = ""
	message_is_english = false
	if corner.erase():
		Feedback.play("tap", self)
		persist()
	refresh()


func on_peek() -> void:
	if not _playing():
		return
	var held := corner.active
	var out := corner.peek()
	if out["cell"] == null:
		return
	last_word = corner.words[held]["word"]
	message = I18n.t("This word will come back soon.")
	message_is_english = false
	var t := Telemetry.instance()
	if t != null:
		t.track("hint_used", {"level": int(data["corner"]) + 1})
	Feedback.play("page", self)
	_after(out, held)


func _after(out: Dictionary, held: int) -> void:
	for i in out["found"]:
		var word := String(corner.words[i]["word"])
		last_word = word
		var note := Words.note(word)
		message = "%s: %s" % [word, note] if note != "" else I18n.t("%s: found.") % word
		message_is_english = note != ""
		Feedback.play("chime", self)
	if out["wrong"]:
		message = I18n.t("Not quite. Change a letter.")
		message_is_english = false
		Feedback.play("error", self)
	if corner.done():
		_finish()
		return
	if out["found"].has(held):
		corner.step_word(1)
	persist()
	refresh()


## Files how every word fared, saves, and shows the list.
func _finish() -> void:
	var records: Dictionary = data["records"]
	data["corner"] = int(data["corner"]) + 1
	results = []
	for i in corner.words.size():
		var word := String(corner.words[i]["word"])
		var outcome := corner.outcome(i)
		Spotter.record(records, word, outcome, int(data["corner"]))
		results.append([word, outcome])
	data["finished"] = maxi(int(data["finished"]), review.completions()) + 1  # goes on if the save was lost
	persist()
	review.record_completion(int(data["finished"]))
	var t := Telemetry.instance()
	if t != null:
		t.track("puzzle_complete", {"level": int(data["corner"])})
	refresh()
	sheets.open_done(results)
	_glide()
	review.maybe_request_review(RELEASE, true)


## The erne crosses the screen once when a corner closes. Not with Reduce motion.
func _glide() -> void:
	Feedback.play("solve", self)
	if instant or motion.reduced_motion:
		return
	var bird := ErneArt.new()
	bird.line = pal["ink"]
	bird.size = Vector2(150, 70)
	bird.position = Vector2(-170, size.y * 0.3)
	add_child(bird)
	var tw := create_tween()
	tw.tween_property(bird, "position", Vector2(size.x + 20, size.y * 0.16), 1.2).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(bird.queue_free)


## Lays out the next corner from the words that are due and the words not met.
func next_corner() -> void:
	var number := int(data["corner"]) + 1
	var pool := Spotter.pool(data["records"], Words.first_meeting_order(), number)
	var limits := grid_limits()
	var built := Grid.build(pool, Spotter.TARGET, limits.x, limits.y, number)
	corner = Corner.new()
	corner.setup(built)
	# The corner opens on the most urgent word: the first one, ERNE; later the weakest that is due.
	for i in corner.words.size():
		if not pool.is_empty() and corner.words[i]["word"] == pool[0]:
			corner.select_word(i)
	message = ""
	message_is_english = false
	grid_view.open(corner, pal, f_title)
	persist()
	var t := Telemetry.instance()
	if t != null:
		t.track("puzzle_start", {"level": number})
	refresh()
	mute_for_a_moment()


## Puts the screen in a known state for captures; see qa_stage.gd.
func qa_mode(mode: String) -> void:
	QaStage.run(self, mode)


## The most columns and rows that still give squares of at least 44 points on this screen.
func grid_limits() -> Vector2i:
	var view := get_viewport_rect().size
	var insets := SafeArea.insets(get_viewport())
	var scale := Display.LARGE_SCALE if Display.large_text else 1.0
	# The clue card: two lines of the 22 px title face, its padding and its 1 px border.
	var clue_row: float = maxf(48.0, 2.0 * f_title.get_height(CLUE_FONT) * scale + 2.0 * CLUE_PAD + 2.0)
	var below: float = 4.0 * KEY_H + 3.0 * GAP + 2.0 * GAP + 2.0 * f_bold.get_height(16) * scale + clue_row
	var width: float = view.x - 16.0 - insets["left"] - insets["right"]
	var height: float = view.y - 12.0 - insets["top"] - insets["bottom"] - 52.0 - 8.0
	if view.x > view.y * 1.1:
		width -= 368.0
	else:
		height -= below
	return Vector2i(clampi(int((width + 2.0) / 46.0), 5, 7), clampi(int((height + 2.0) / 46.0), 5, 7))


func after_sheet() -> void:
	mute_for_a_moment()
	refresh()


func _resized() -> void:
	if title_label == null:
		return
	var view := get_viewport_rect().size
	if (view.x > view.y * 1.1) != _wide:
		var open := sheets.kind
		rebuild()
		sheets.reopen(open, results)
	else:
		refresh()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed:
		return
	if key.keycode == KEY_ESCAPE and sheets.is_open():
		sheets.back()
	elif sheets.is_open():
		return
	elif key.keycode == KEY_BACKSPACE:
		on_erase()
	elif key.keycode == KEY_LEFT or key.keycode == KEY_UP:
		on_step(-1)
	elif key.keycode == KEY_RIGHT or key.keycode == KEY_DOWN:
		on_step(1)
	elif key.keycode >= KEY_A and key.keycode <= KEY_Z and not (key.ctrl_pressed or key.meta_pressed or key.alt_pressed):
		on_letter(LETTERS[key.keycode - KEY_A])
	else:
		return
	get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if data.is_empty():
		return
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			# Android 16 reports a Back key twice within a frame (a swipe or the button on the screen
			# only once): the second report is the same press.
			var again := Engine.get_process_frames() - _back_frame <= 1
			_back_frame = Engine.get_process_frames()
			if again:
				return
			if sheets != null and sheets.is_open():
				sheets.back()
			else:
				persist()
				quit_app.call()
		NOTIFICATION_APPLICATION_FOCUS_IN:
			nudges.scheduler.set_in_session(true)
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST:
			persist()
			nudges.scheduler.set_in_session(false)
			if what == NOTIFICATION_APPLICATION_PAUSED and Nudges.available():
				nudges.offer(data, ReviewBridge.local_day_ordinal() + 2)
