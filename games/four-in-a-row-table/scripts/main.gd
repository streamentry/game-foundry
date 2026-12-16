extends Control
## Four in a Row Table: flow, state and persistence. Rules live in rules.gd, the computer
## in ai.gd, the board in board.gd, the pieces in disc.gd, sheets in sheets.gd.
## Identity: deep teal board, coral solid discs, cream ringed discs, gold for hints and the
## winning line. See ../DESIGN.md.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Disc = preload("res://scripts/disc.gd")
const Board = preload("res://scripts/board.gd")
const Sheets = preload("res://scripts/sheets.gd")
const I18n = preload("res://scripts/i18n.gd")

const PAGE := Color("#072228")
const PAGE_DEEP := Color("#02100F")
const BOARD := Color("#0E3B43")
const BOARD_RIM := Color("#2E7C8A")
const SEAT := Color("#0C3138")
const ON_PAGE := Color("#F6EBD3")
const INK := Color("#10242A")
const CORAL := Color("#F26B5B")
const CORAL_EDGE := Color("#A83A2C")
const GOLD := Color("#F2C14E")

const SAVE := "user://four_in_a_row_v1.json"
const COACH := [
	"Tap a column to drop your disc.",
	"Line up four in any direction.",
	"Stuck? Try Hint, or Undo a move.",
]
const AI_DELAY := 0.7
const END_DELAY := 0.9

var number := 1
var mode := "cpu"
var level := 1
var scores: Array = [0, 0]
var st: Dictionary = {}
var marks: Array = []
var preview_col := 3
var hint_col := -1
var why_text := ""
var note := ""        # a refusal, shown until the next action
var said := ""        # what the computer just did, shown when nothing more urgent is
var coach_step := 0
var busy := false
var reduced_motion := false
var instant := false
var games_played := 0
var games_won := 0
var level_wins: Array = [0, 0, 0]          # wins against the computer at Easy, Medium, Hard
var firsts_shown: Array = [false, false, false]  # the first-win line has been shown at that level
var pending: Variant = null
var lang := ""                             # the chosen language; "" follows the phone
var last_ai_col := -1                      # the column the computer last played (for its line)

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
var undo_btn: Button
var hint_btn: Button
var key_btn: Button
var seat_panels: Array = []
var seat_names: Array = []
var seat_counts: Array = []
var seat_active: Array = [-1, -1]


func _ready() -> void:
	motion.owner = self
	instant = DisplayServer.get_name() == "headless"
	_fonts()
	_load()
	# Language is applied before any control is built. Every string is translated explicitly
	# (I18n.t), so the scene itself must not translate text a second time.
	I18n.apply(lang)
	_font_fallbacks()
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	motion.reduced_motion = reduced_motion
	_construct()
	Display.watch(self)
	get_viewport().size_changed.connect(_layout)
	var restored := false
	if pending is Dictionary:
		var g: Dictionary = R.restore(pending)
		if not g.is_empty():
			st = g
			number = int(g["number"])
			_restore_marks(pending.get("undo", []))
			restored = true
	pending = null
	if not restored:
		start_game(number)
	_layout()
	board.sync(st, false)
	board.show_line(false)
	if st["over"]:
		sheets.show_game_end.call_deferred()
	elif _computer_turn():
		_ai_turn()


func _fonts() -> void:
	f_title = Look.font("res://fonts/Arvo-Bold.ttf", 700)
	f_num = Look.font("res://fonts/Arvo-Bold.ttf", 700)
	f_ui = Look.font("res://fonts/Lato-Regular.ttf", 400)
	f_ui_bold = Look.font("res://fonts/Lato-Bold.ttf", 700)
	_font_fallbacks()


## Explicit CJK fallbacks on every game font, ordered for the current language.
func _font_fallbacks() -> void:
	var loc := TranslationServer.get_locale()
	for pair in [[f_title, 700], [f_num, 700], [f_ui, 400], [f_ui_bold, 700], [ThemeDB.fallback_font, 400]]:
		if pair[0] is Font:
			(pair[0] as Font).fallbacks = I18n.fallbacks(loc, pair[1])


# ── persistence ─────────────────────────────────────────────────────────────
func _is_num(v: Variant) -> bool:
	return (v is int or v is float) and not is_nan(float(v)) and not is_inf(float(v))


func _int_or(v: Variant, lo: int, hi: int, fallback: int) -> int:
	return clampi(int(v), lo, hi) if _is_num(v) else fallback


func _load() -> void:
	var s := read_data()
	number = _int_or(s.get("number"), 1, 999999, 1)
	mode = "two" if s.get("mode") == "two" else "cpu"
	level = _int_or(s.get("level"), 0, 2, 1)
	var sc: Variant = s.get("scores")
	scores = [0, 0]
	if sc is Array and sc.size() == 2:
		scores = [_int_or(sc[0], 0, 9999, 0), _int_or(sc[1], 0, 9999, 0)]
	var c: Variant = s.get("coach", 0 if s.is_empty() else COACH.size())
	coach_step = clampi(int(c), 0, COACH.size()) if _is_num(c) else COACH.size()
	reduced_motion = s.get("reduced_motion", false) == true
	lang = _saved_lang(s.get("lang"))
	games_played = _int_or(s.get("games_played"), 0, 1000000, 0)
	games_won = _int_or(s.get("games_won"), 0, games_played, 0)
	level_wins = _load_level_wins(s.get("level_wins"))
	firsts_shown = _load_firsts(s.get("firsts"))
	for i in 3:
		if int(level_wins[i]) > 0:
			firsts_shown[i] = true
	var g: Variant = s.get("game")
	if g is Dictionary:
		pending = g.duplicate()
		pending["undo"] = s.get("undo", [])


## Optional key: the chosen language. "" (follow the phone) is the default; anything that is not
## a supported or loaded locale reads as "".
func _saved_lang(raw: Variant) -> String:
	if not (raw is String):
		return ""
	var code: String = raw
	if code == "" or code in I18n.LANGS or TranslationServer.get_loaded_locales().has(code):
		return code
	return ""


## Optional key: three counts. Anything malformed reads as zero.
func _load_level_wins(raw: Variant) -> Array:
	var out := [0, 0, 0]
	if raw is Array and raw.size() == 3:
		for i in 3:
			out[i] = _int_or(raw[i], 0, 1000000, 0)
	return out


## Optional key: three flags. Any malformed entry reads as all false.
func _load_firsts(raw: Variant) -> Array:
	var out := [false, false, false]
	if not (raw is Array and raw.size() == 3):
		return out
	for v in raw:
		if not (v is bool):
			return out
	return raw.duplicate()


## True when the game that just ended is the first win at the current level and its line is due.
func first_win_due() -> bool:
	return mode == "cpu" and st["winner"] == 1 and int(level_wins[level]) == 1 and not firsts_shown[level]


## The first-win line has been shown: it never shows again at this level, even after an undo.
func mark_first_shown() -> void:
	firsts_shown[level] = true
	persist()


func _restore_marks(raw: Variant) -> void:
	marks.clear()
	if not (raw is Array):
		return
	var n: int = (st["moves"] as Array).size()
	var prev := -1
	for m in raw:
		if _is_num(m) and int(m) > prev and int(m) < n:
			marks.append(int(m))
			prev = int(m)


func persist() -> void:
	save_data({"number": number, "mode": mode, "level": level, "scores": scores, "coach": coach_step,
		"reduced_motion": reduced_motion, "lang": lang, "games_played": games_played, "games_won": games_won,
		"level_wins": level_wins, "firsts": firsts_shown,
		"game": {"number": st["number"], "moves": st["moves"]}, "undo": marks})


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
	if f == null or f.get_length() > 100000:
		return {}
	var v: Variant = JSON.parse_string(f.get_as_text())
	if v is Dictionary and v.get("version") == 1 and v.get("state") is Dictionary:
		return v["state"]
	return {}


# ── build ───────────────────────────────────────────────────────────────────
func _construct() -> void:
	board = Board.new(self)
	sheets = Sheets.new(self)
	_build()


## Saves and applies a language ("" follows the phone). Call relocalize() to redraw.
func set_language(code: String) -> void:
	lang = code
	I18n.apply(code)
	_font_fallbacks()
	persist()


## Rebuilds the screen in the current language: every control is made again from the table.
## The game itself (board, scores, undo, hint) is untouched.
func relocalize() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	seat_panels.clear()
	seat_names.clear()
	seat_counts.clear()
	seat_active = [-1, -1]
	if hint_col >= 0 and not st.is_empty() and not st["over"]:
		why_text = AI.hint(st)["why"]
	if said != "":
		said = _said_text(last_ai_col)
	_construct()
	_layout()
	board.sync(st, false)
	board.show_line(false)
	render()


func _ghost(text: String, a11y: String, w: float) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = a11y
	b.custom_minimum_size = Vector2(w, 48)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var pad := Vector4(8, 6, 8, 6)
	var clear := Color(0, 0, 0, 0)
	Look.dress(b, {"normal": Look.box(clear, 24, ON_PAGE.darkened(0.25), 2, clear, 0, Vector2.ZERO, pad),
		"hover": Look.box(BOARD, 24, ON_PAGE, 2, clear, 0, Vector2.ZERO, pad),
		"pressed": Look.box(CORAL, 24, CORAL_EDGE, 2, clear, 0, Vector2.ZERO, pad),
		"disabled": Look.box(clear, 24, ON_PAGE.darkened(0.6), 2, clear, 0, Vector2.ZERO, pad),
		"focus": Look.focus_ring(GOLD, 24), "ink": ON_PAGE, "ink_disabled": ON_PAGE.darkened(0.45)}, f_ui_bold, 18)
	return b


func _key_button(text: String, a11y: String, w: float) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = a11y
	b.custom_minimum_size = Vector2(w, 52)
	var pad := Vector4(8, 6, 8, 6)
	var clear := Color(0, 0, 0, 0)
	var normal := Look.key(CORAL, 14, CORAL_EDGE, 4)
	var hover := Look.key(CORAL.lightened(0.08), 14, CORAL_EDGE, 4)
	for sb in [normal, hover]:
		(sb as StyleBoxFlat).content_margin_left = pad.x
		(sb as StyleBoxFlat).content_margin_right = pad.z
	Look.dress(b, {"normal": normal, "hover": hover, "pressed": Look.box(CORAL_EDGE, 14, CORAL_EDGE, 1, clear, 0, Vector2.ZERO, pad),
		"disabled": Look.box(BOARD, 14, BOARD, 1, clear, 0, Vector2.ZERO, pad),
		"focus": Look.focus_ring(ON_PAGE, 14), "ink": INK, "ink_disabled": BOARD_RIM}, f_ui_bold, 18)
	return b


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = PAGE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	Look.texture_layer(self, Look.grain(PAGE_DEEP, 0.12, 128, 17))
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
	_build_header()
	_build_seats()
	page.add_child(_spacer(1.0))
	board.root = Control.new()
	board.root.custom_minimum_size = Vector2(0, 340)
	board.root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.root.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	board.root.accessibility_name = I18n.t("Board")
	# The board's columns read left to right in every language; only text follows the language.
	board.root.layout_direction = Control.LAYOUT_DIRECTION_LTR
	page.add_child(board.root)
	board.build()
	board.root.resized.connect(board.layout)
	status = Look.label(page, "", f_ui_bold, 18, ON_PAGE, HORIZONTAL_ALIGNMENT_CENTER, true)
	status.custom_minimum_size.y = 30
	status.accessibility_name = I18n.t("Status")
	_build_actions()
	page.add_child(_spacer(1.3))
	scroll.resized.connect(_fit_page)
	page.minimum_size_changed.connect(board.layout, CONNECT_DEFERRED)
	fx_layer = _layer()
	fx_layer.z_index = 90
	sheet_layer = _layer()
	sheet_layer.z_index = 100


func _build_header() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", -2)
	row.add_child(titles)
	var title := Look.label(titles, I18n.t("Four in a Row"), f_title, 24, ON_PAGE, HORIZONTAL_ALIGNMENT_LEFT, true)
	title.accessibility_name = I18n.t("Four in a Row")
	title_sub = Look.label(titles, "", f_ui, 16, ON_PAGE.darkened(0.08), HORIZONTAL_ALIGNMENT_LEFT, true)
	help_btn = _ghost(I18n.t("?"), I18n.t("Help"), 48)
	help_btn.add_theme_font_override("font", f_title)
	help_btn.add_theme_font_size_override("font_size", 24)
	help_btn.pressed.connect(func() -> void:
		motion.press(help_btn)
		sheets.open_help())
	row.add_child(help_btn)
	menu_btn = _ghost(I18n.t("Menu"), I18n.t("Open menu"), 76)
	menu_btn.pressed.connect(func() -> void:
		motion.press(menu_btn)
		sheets.open_menu())
	row.add_child(menu_btn)


func _build_seats() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	for who in [1, 2]:
		var panel := PanelContainer.new()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(panel)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		panel.add_child(h)
		var d := Disc.new(who, true)
		d.custom_minimum_size = Vector2(34, 34)
		d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(d)
		var nm := Look.label(h, "", f_ui_bold, 18, ON_PAGE, HORIZONTAL_ALIGNMENT_LEFT, false)
		nm.clip_text = true
		nm.resized.connect(_fit_seat_name.bind(nm))
		nm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var ct := Look.label(h, "0", f_num, 26, GOLD, HORIZONTAL_ALIGNMENT_RIGHT, false)
		ct.size_flags_horizontal = Control.SIZE_SHRINK_END
		ct.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		seat_panels.append(panel)
		seat_names.append(nm)
		seat_counts.append(ct)


func _build_actions() -> void:
	var actions := HFlowContainer.new()
	actions.add_theme_constant_override("h_separation", 8)
	actions.add_theme_constant_override("v_separation", 8)
	actions.alignment = FlowContainer.ALIGNMENT_CENTER
	page.add_child(actions)
	undo_btn = _ghost(I18n.t("Undo"), I18n.t("Undo"), 76)
	undo_btn.pressed.connect(func() -> void:
		motion.press(undo_btn)
		undo())
	actions.add_child(undo_btn)
	hint_btn = _ghost(I18n.t("Hint"), I18n.t("Hint"), 76)
	hint_btn.pressed.connect(func() -> void:
		motion.press(hint_btn)
		hint())
	actions.add_child(hint_btn)
	key_btn = _key_button(I18n.t("Play again"), I18n.t("Play again"), 140)
	key_btn.pressed.connect(func() -> void:
		motion.press(key_btn)
		new_game())
	actions.add_child(key_btn)


func _spacer(ratio: float) -> Control:
	var c := Control.new()
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.size_flags_stretch_ratio = ratio
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _layer() -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	return c


func _layout() -> void:
	_fit_page()
	board.layout()
	render()


## A long seat name ("Computadora", "Datamaskinen") steps down from its display size until it
## fits its chip, never below the 16 px floor; Larger text is respected as the starting size.
func _fit_seat_name(nm: Label) -> void:
	if nm.size.x <= 0.0 or nm.text == "":
		return
	if not nm.has_meta(&"_display_px"):
		nm.set_meta(&"_display_px", nm.get_theme_font_size("font_size"))
	var base: int = int(nm.get_meta(&"_display_px"))
	var px: int = int(round(base * Display.LARGE_SCALE)) if Display.large_text else base
	var f: Font = nm.get_theme_font("font")
	while px > 16 and f.get_string_size(nm.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > nm.size.x:
		px -= 1
	if nm.get_theme_font_size("font_size") != px:
		nm.add_theme_font_size_override("font_size", px)


func _fit_page() -> void:
	if scroll == null or margin == null:
		return
	margin.custom_minimum_size.y = maxf(0.0, scroll.size.y)


# ── flow ────────────────────────────────────────────────────────────────────
func seat_name(who: int) -> String:
	if mode == "two":
		return I18n.t("Player %d") % who
	return I18n.t("You") if who == 1 else I18n.t("Computer")


func start_game(n: int) -> void:
	sheets.close_sheets()
	number = clampi(n, 1, 999999)
	st = R.new_game(number)
	marks.clear()
	_clear_marks()
	preview_col = 3
	note = ""
	said = ""
	busy = false
	persist()


func new_game() -> void:
	start_game(number + 1)
	board.sync(st, false)
	board.show_line(false)
	render()
	if _computer_turn():
		_ai_turn()


## Switch who you play. Changing only the level applies to the game in progress.
func set_opponent(new_mode: String, new_level: int) -> void:
	var changed_mode := new_mode != mode
	mode = "two" if new_mode == "two" else "cpu"
	level = clampi(new_level, 0, 2)
	if changed_mode:
		_clear_marks()
		note = ""
	persist()
	render()
	if _computer_turn() and not busy:
		_ai_turn()


func _computer_turn() -> bool:
	return mode == "cpu" and st["turn"] == 2 and not st["over"]


func _clear_marks() -> void:
	hint_col = -1
	if board != null:
		board.set_hint(-1)


func my_turn() -> bool:
	return not busy and not st["over"] and (mode == "two" or st["turn"] == 1)


func _undo_index() -> int:
	if busy:
		return -1
	for i in range(marks.size() - 1, -1, -1):
		if mode == "two" or R.rewind(st, marks[i])["turn"] == 1:
			return i
	return -1


func can_undo() -> bool:
	return _undo_index() >= 0


func undo() -> void:
	var i := _undo_index()
	if i < 0:
		return
	var was_over: bool = st["over"]
	var winner: int = st["winner"]
	var n: int = marks[i]
	marks = marks.slice(0, i)
	st = R.rewind(st, n)
	if was_over and winner > 0:
		scores[winner - 1] = maxi(0, int(scores[winner - 1]) - 1)
		if mode == "cpu":
			games_played = maxi(0, games_played - 1)
			if winner == 1:
				games_won = maxi(0, games_won - 1)
				level_wins[level] = maxi(0, int(level_wins[level]) - 1)
	sheets.close_sheets()
	_clear_marks()
	why_text = ""
	note = ""
	said = ""
	if coach_step == 2:
		coach_step = COACH.size()
	preview_col = (st["moves"] as Array).back() if not (st["moves"] as Array).is_empty() else 3
	Feedback.play("tap", self)
	persist()
	board.sync(st, false)
	board.show_line(false)
	render()


func _refuse(message: String, col: int = -1) -> void:
	note = message
	Feedback.play("error", self)
	if col >= 0 and col < board.buttons.size():
		motion.shake(board.marker, 8.0)
	render()


func set_preview(col: int) -> void:
	preview_col = clampi(col, 0, R.COLS - 1)
	board.set_marker(preview_col)


func tap_column(col: int) -> void:
	set_preview(col)
	if st["over"]:
		_refuse("Game over. Tap Play again.")
		return
	if not my_turn():
		_refuse("Wait for the computer.")
		return
	if not R.can_drop(st, col):
		_refuse("That column is full.", col)
		return
	marks.append((st["moves"] as Array).size())
	st = R.drop(st, col)
	_clear_marks()
	why_text = ""
	note = ""
	said = ""
	coach_step = maxi(coach_step, 1 if (st["moves"] as Array).size() <= 2 else 2)
	_after_move(col, "place")


func _after_move(col: int, sound: String) -> void:
	preview_col = col
	board.marker_col = col
	Feedback.play(sound, self)
	persist()
	board.sync(st, true)
	if st["over"]:
		_end_game()
		return
	render()
	if _computer_turn():
		_ai_turn()


func _end_game() -> void:
	var w: int = st["winner"]
	if w > 0:
		scores[w - 1] = int(scores[w - 1]) + 1
		if mode == "cpu":
			games_played += 1
			if w == 1:
				games_won += 1
				level_wins[level] = int(level_wins[level]) + 1
	coach_step = COACH.size()
	busy = false
	persist()
	board.show_line(true)
	render()
	if instant or reduced_motion or not is_inside_tree():
		sheets.show_game_end.call_deferred()
	else:
		get_tree().create_timer(END_DELAY).timeout.connect(func() -> void:
			if st["over"] and sheet_layer.get_child_count() == 0:
				sheets.show_game_end())


# ── the computer ────────────────────────────────────────────────────────────
func _ai_turn() -> void:
	busy = true
	render()
	if instant or reduced_motion or not is_inside_tree():
		_ai_play()
	else:
		get_tree().create_timer(AI_DELAY).timeout.connect(_ai_play)


func _ai_play() -> void:
	if not is_inside_tree() or not _computer_turn():
		busy = false
		render()
		return
	var col := AI.pick(st, level)
	st = R.drop(st, col)
	last_ai_col = col
	said = _said_text(col)
	busy = false
	_after_move(col, "place")


# ── hint ────────────────────────────────────────────────────────────────────
func hint() -> void:
	if not my_turn():
		return
	var h := AI.hint(st)
	hint_col = h["col"]
	why_text = h["why"]
	note = ""
	said = ""
	board.set_hint(hint_col)
	set_preview(hint_col)
	if coach_step == 2:
		coach_step = COACH.size()
	Feedback.play("tap", self)
	persist()
	board.sync(st, false)
	render()


# ── render ──────────────────────────────────────────────────────────────────
## The computer's line, e.g. "Computer played the middle column." (translated as a whole).
func _said_text(col: int) -> String:
	return I18n.t("Computer played %s.") % R.phrase(col)


func status_text() -> String:
	if st["over"]:
		if st["winner"] == 0:
			return I18n.t("The board is full. It is a draw.")
		if mode == "two":
			return I18n.t("Player %d wins with four in a row.") % st["winner"]
		return I18n.t("You win with four in a row.") if st["winner"] == 1 else I18n.t("Computer wins with four in a row.")
	if busy:
		return I18n.t("Computer is thinking.")
	if note != "":
		return I18n.t(note)
	if coach_step < COACH.size():
		return I18n.t(COACH[coach_step])
	if said != "":
		return said
	if hint_col >= 0:
		return I18n.t("Try the lit column.")
	if mode == "two":
		return I18n.t("Player %d: tap a column.") % st["turn"]
	return I18n.t("Your turn: tap a column.")


func render() -> void:
	if not is_inside_tree() or board == null or board.root == null or status == null or st.is_empty():
		return
	title_sub.text = I18n.t("Game %d · %s") % [number, I18n.t("Two players") if mode == "two" else I18n.t(AI.LEVEL_NAMES[level])]
	status.text = status_text()
	undo_btn.disabled = not can_undo()
	hint_btn.disabled = not my_turn()
	key_btn.visible = st["over"]
	for i in 2:
		var who := i + 1
		var active: bool = not st["over"] and st["turn"] == who
		if seat_active[i] != int(active):
			seat_active[i] = int(active)
			var edge := GOLD if active else Color(ON_PAGE, 0.22)
			seat_panels[i].add_theme_stylebox_override("panel", Look.box(SEAT, 14, edge, 3 if active else 1,
				Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(10, 6, 12, 6)))
		seat_names[i].text = seat_name(who)
		_fit_seat_name(seat_names[i])
		seat_counts[i].text = str(scores[i])
		seat_panels[i].accessibility_name = I18n.t("%s, %s disc, %d won%s") % [seat_name(who),
			I18n.t("solid") if who == 1 else I18n.t("ringed"), scores[i], I18n.t(", to move") if active else ""]
	board.marker_col = preview_col
	board.sync(st, false)


# ── QA hooks (tests, tools/qa_shot.gd, store capture) ───────────────────────
## A fresh deterministic game against the computer, coach done, you to move.
func qa_reset(seed_no: int) -> void:
	instant = true
	mode = "cpu"
	scores = [0, 0]
	coach_step = COACH.size()
	start_game(seed_no if seed_no % 2 == 1 else seed_no + 1)
	board.sync(st, false)
	board.show_line(false)
	render()


## Plays n of your moves through the game's own methods (the hint's column each time).
func qa_play_moves(n: int) -> void:
	for _i in n:
		if not my_turn() or st["over"]:
			break
		tap_column(AI.hint(st)["col"])


func qa_mode(m: String) -> void:
	instant = true
	coach_step = COACH.size()
	match m:
		"launch":
			start_game(1)
			coach_step = 0
		"mid", "help":
			qa_reset(7)
			_qa_moves([3, 3, 2, 4, 3, 2, 4, 4])
			hint()
			if m == "help":
				sheets.open_help()
		"win":
			qa_reset(3)
			_qa_moves([3, 2, 3, 2, 3, 1, 3])
		"helpkey":
			qa_mode("help")
			(func() -> void:
				for sc in sheet_layer.find_children("*", "ScrollContainer", true, false):
					(sc as ScrollContainer).scroll_vertical = 100000).call_deferred()
		"board_win":
			qa_mode("win")
			sheets.close_sheets.call_deferred()
		"draw":
			qa_reset(1)
			_qa_moves([6, 3, 5, 2, 2, 5, 5, 2, 6, 3, 6, 2, 4, 6, 3, 0, 5, 5, 3, 4, 6, 6, 2, 5, 2, 4, 0, 4, 1, 3, 1, 0, 4, 1, 1, 1, 0, 1, 0, 3, 4, 0])
		"menu":
			qa_reset(5)
			sheets.open_menu()
	instant = DisplayServer.get_name() == "headless"
	board.sync(st, false)
	board.show_line(false)
	render()


## Plays both sides' columns in order, the computer's replies skipped (qa only).
func _qa_moves(cols: Array) -> void:
	mode = "cpu"
	for c in cols:
		if st["over"]:
			break
		marks.append((st["moves"] as Array).size())
		st = R.drop(st, c)
	preview_col = cols.back()
	board.marker_col = preview_col
	if st["over"]:
		_end_game()
