extends Control
## Mine Sweep Table: flow, state and persistence. Rules live in rules.gd (deduction in solver.gd),
## the grid in board.gd, sheets in sheets.gd. Identity: warm paper tiles on a deeper paper board,
## deep ink, one persimmon accent. See ../DESIGN.md.

const R = preload("res://scripts/rules.gd")
const Pal = preload("res://scripts/palette.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Board = preload("res://scripts/board.gd")
const Sheets = preload("res://scripts/sheets.gd")
const IconButton = preload("res://scripts/icon_button.gd")
const IconView = preload("res://scripts/icon_view.gd")
const ProgressStrip = preload("res://scripts/progress_strip.gd")
const Daily = preload("res://scripts/daily.gd")
const Milestones = preload("res://scripts/milestones.gd")
const I18n = preload("res://scripts/i18n.gd")

const SAVE := "user://mine_sweep_v1.json"
const COACH := [
	"Tap any square. The first is safe.",
	"Hold a square to flag a mine.",
	"Tap a number once its flags are set.",
]
const MAX_UNDO := 150
const SAVED_UNDO := 60
const END_DELAY := 1.0
const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

## The player's language ("" follows the device). Saved as an optional key: older saves lack it.
var lang := ""
var level := 0
var board_no: Array = [1, 1, 1]
var daily := false
var st: Dictionary = {}
var undo_stack: Array = []
var flag_mode := false
var hint_cell := -1
var hint_anchors: Array = []
var why_text := ""
var note := ""
var coach_step := 0
var coach_digs := 0
var hints_used := 0
var elapsed := 0.0
var timer_on := false
var cleared: Array = [0, 0, 0]
var reduced_motion := false
var instant := false
var pending: Variant = null
var _shown_second := -1
var _styled_mode := -1
var last_open := -1           # the square the last dig, chord or hint opened (the bloom ripples from it)
var daily_date := ""           # the date key a daily board was started with (survives midnight)
var milestones_migrated := false
var milestone_line := ""       # celebration line for the board just won; shown on its end sheet only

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
var counter: Label
var timer_label: Label
var timer_box: HBoxContainer
var progress: ProgressStrip
var mine_icon: IconView
var help_btn: Button
var menu_btn: Button
var reveal_btn: IconButton
var flag_btn: IconButton
var hint_btn: IconButton
var undo_btn: IconButton
var stamp: IconView = null


func _ready() -> void:
	motion.owner = self
	instant = DisplayServer.get_name() == "headless"
	_load()
	I18n.apply(lang)
	_fonts()
	motion.reduced_motion = reduced_motion
	board = Board.new(self)
	sheets = Sheets.new(self)
	_build()
	Display.watch(self)
	get_viewport().size_changed.connect(_layout)
	if pending is Dictionary and _restore(pending):
		board.rebuild(int(st["w"]), int(st["h"]))
	else:
		start_board(level, daily, false)
	pending = null
	_migrate_legacy()
	_layout()
	if R.over(st):
		sheets.show_end.call_deferred()


func _fonts() -> void:
	f_title = Look.font("res://fonts/Literata-Bold.ttf", 700)
	f_num = Look.font("res://fonts/Literata-Bold.ttf", 700)
	f_ui = Look.font("res://fonts/Figtree-Variable.ttf", 400)
	f_ui_bold = Look.font("res://fonts/Figtree-Variable.ttf", 700)
	if not I18n.attach_fallbacks([f_ui, f_ui_bold, f_title]):
		push_warning("No readable font for locale %s; showing English" % TranslationServer.get_locale())
		TranslationServer.set_locale("en")


# ── persistence ─────────────────────────────────────────────────────────────
func _is_num(v: Variant) -> bool:
	return (v is int or v is float) and not is_nan(float(v)) and not is_inf(float(v))


func _int_or(v: Variant, lo: int, hi: int, fallback: int) -> int:
	return clampi(int(v), lo, hi) if _is_num(v) else fallback


func _int_list(v: Variant, lo: int, hi: int, fallback: int) -> Array:
	var out: Array = [fallback, fallback, fallback]
	if v is Array and (v as Array).size() == 3:
		for i in 3:
			out[i] = _int_or(v[i], lo, hi, fallback)
	return out


func _load() -> void:
	var s := read_data()
	level = _int_or(s.get("level"), 0, R.LEVELS.size() - 1, 0)
	board_no = _int_list(s.get("board_no"), 1, 999999, 1)
	cleared = _int_list(s.get("cleared"), 0, 1000000, 0)
	daily = s.get("daily", false) == true
	flag_mode = s.get("flag_mode", false) == true
	var c: Variant = s.get("coach", 0 if s.is_empty() else COACH.size())
	coach_step = clampi(int(c), 0, COACH.size()) if _is_num(c) else COACH.size()
	coach_digs = _int_or(s.get("coach_digs"), 0, 1000, 0)
	reduced_motion = s.get("reduced_motion", false) == true
	timer_on = s.get("timer_on", false) == true
	hints_used = _int_or(s.get("hints_used"), 0, 100000, 0)
	elapsed = float(_int_or(s.get("elapsed"), 0, 360000, 0))
	pending = s.get("game")
	var dd: Variant = s.get("daily_date")
	daily_date = dd if dd is String else ""
	milestones_migrated = s.get("milestones_migrated", false) == true
	var l := str(s.get("lang", ""))
	lang = l if I18n.is_known(l) else ""


func _restore(g: Dictionary) -> bool:
	if not R.valid(g.get("state")):
		return false
	st = R.normalised(g["state"])
	level = int(st["level"])
	undo_stack.clear()
	var hist: Variant = g.get("undo", [])
	if hist is Array:
		for h in hist:
			if R.valid(h):
				undo_stack.append(R.normalised(h))
	_clear_marks()
	note = ""
	why_text = ""
	if st["phase"] == "lost" and not undo_stack.is_empty() and undo_stack.back()["phase"] == "play":
		_mark_loss(undo_stack.back(), st)
	return true


func persist() -> void:
	var keep := undo_stack.slice(maxi(0, undo_stack.size() - SAVED_UNDO))
	save_data({"level": level, "board_no": board_no, "cleared": cleared, "daily": daily, "flag_mode": flag_mode,
		"coach": coach_step, "coach_digs": coach_digs, "reduced_motion": reduced_motion, "timer_on": timer_on,
		"hints_used": hints_used, "elapsed": int(elapsed), "daily_date": daily_date,
		"milestones_migrated": milestones_migrated, "lang": lang, "game": {"state": st, "undo": keep}})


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
	if f == null or f.get_length() > 600000:
		return {}
	var v: Variant = JSON.parse_string(f.get_as_text())
	if v is Dictionary and v.get("version") == 1 and v.get("state") is Dictionary:
		return v["state"]
	return {}


## Switches the game's language ("" follows the device), saves it and rebuilds the screen in place;
## the board in progress is kept. Reopens the menu so the player sees the change. The hint
## explanation on screen keeps its old language until the next hint; a lost board's reason is
## re-derived, so the end sheet and "Why?" are right at once.
func set_language(code: String) -> void:
	lang = code if I18n.is_known(code) else ""
	persist()
	I18n.apply(lang)
	note = ""
	_clear_marks()
	why_text = ""
	if st["phase"] == "lost" and not undo_stack.is_empty() and undo_stack.back()["phase"] == "play":
		_mark_loss(undo_stack.back(), st)
	var gone: Array[Node] = []
	for c in get_children():
		if c.name != "FeedbackAudio":
			gone.append(c)
	# The kit binds viewport signals to controls (safe area); those connections outlive the
	# controls, so drop the ones bound to anything we are about to free.
	var resized := get_viewport().size_changed
	for conn in resized.get_connections():
		var cb: Callable = conn["callable"]
		for arg in cb.get_bound_arguments():
			if arg is Node and gone.any(func(n: Node) -> bool: return n == arg or n.is_ancestor_of(arg)):
				resized.disconnect(cb)
				break
	for c in gone:
		remove_child(c)
		c.queue_free()
	_fonts()
	stamp = null
	board.cells = []
	board.cols = 0
	board.rows = 0
	sheets = Sheets.new(self)
	_build()
	if not st.is_empty():
		board.rebuild(int(st["w"]), int(st["h"]))
	Display.apply(self)
	_layout()
	render()
	sheets.open_menu("language")


# ── build ───────────────────────────────────────────────────────────────────
func _ghost(text: String, a11y: String, w: float) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = a11y
	b.custom_minimum_size = Vector2(w, 48)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var pad := Vector4(8, 6, 8, 6)
	var none := Color(0, 0, 0, 0)
	Look.dress(b, {"normal": Look.box(none, 24, Pal.INK, 2, none, 0, Vector2.ZERO, pad),
		"hover": Look.box(Pal.PAPER, 24, Pal.INK, 2, none, 0, Vector2.ZERO, pad),
		"pressed": Look.box(Pal.TILE_LIP, 24, Pal.INK, 2, none, 0, Vector2.ZERO, pad),
		"disabled": Look.box(none, 24, Pal.TILE_EDGE, 2, none, 0, Vector2.ZERO, pad),
		"focus": Look.focus_ring(Pal.PERSIMMON_DEEP, 24), "ink": Pal.INK, "ink_disabled": Pal.SOFT_INK}, f_ui_bold, 18)
	return b


func _tool(kind: String, text: String, a11y: String) -> IconButton:
	var b := IconButton.new()
	b.icon_kind = kind
	b.text = text
	b.accessibility_name = a11y
	b.fit = true
	b.custom_minimum_size = Vector2(64, 52)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_override("font", f_ui_bold)
	b.add_theme_font_size_override("font_size", 17)
	_style_tool(b, false)
	return b


## Raised paper key, or (when `on`) a pressed-in ink key. State is shape as well as colour.
func _style_tool(b: IconButton, on: bool) -> void:
	var pad := Vector4(4, 28, 4, 4)
	var fill := Pal.INK if on else Pal.PAPER
	var edge := Pal.INK if on else Pal.TILE_EDGE
	var normal: StyleBoxFlat = Look.box(fill, 14, edge, 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad) if on else Look.key(fill, 14, edge, 4)
	if not on:
		normal.content_margin_left = pad.x
		normal.content_margin_right = pad.z
		normal.content_margin_top = pad.y
		normal.content_margin_bottom = pad.w
	var ink := Pal.PAPER_LIGHT if on else Pal.INK
	var pressed := Look.box(Pal.INK if on else Pal.TILE_LIP, 14, edge, 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad)
	Look.dress(b, {"normal": normal, "hover": normal, "pressed": pressed,
		"disabled": Look.box(Pal.PAPER.darkened(0.04), 14, Pal.LINE, 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad),
		"focus": Look.focus_ring(Pal.PERSIMMON_DEEP, 14), "ink": ink, "ink_disabled": Pal.SOFT_INK})
	b.icon_ink = ink
	b.icon_accent = Pal.PERSIMMON


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Pal.PAGE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	Look.texture_layer(self, Look.grain(Pal.INK, 0.08, 128, 41))
	scroll = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	margin = MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL   # the scroll view stretches the page to the screen
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 6)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	scroll.add_child(margin)
	page = VBoxContainer.new()
	page.add_theme_constant_override("separation", 5)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(page)
	SafeArea.attach(scroll)
	_build_header()
	_build_info_row()
	board.make_root()
	page.add_child(board.root)
	status = Look.label(page, "", f_ui_bold, 18, Pal.INK, HORIZONTAL_ALIGNMENT_CENTER, true)
	status.custom_minimum_size.y = 28
	status.accessibility_name = I18n.t("Status")
	_build_toolbar()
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
	var title := Look.label(titles, I18n.t("Minesweeper"), f_title, 24, Pal.INK, HORIZONTAL_ALIGNMENT_LEFT, true)
	title.accessibility_name = I18n.t("Minesweeper")
	title_sub = Look.label(titles, "", f_ui, 16, Pal.SOFT_INK, HORIZONTAL_ALIGNMENT_LEFT, true)
	help_btn = _ghost("?", I18n.t("Help"), 48)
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


func _build_info_row() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.custom_minimum_size.y = 32
	page.add_child(row)
	mine_icon = IconView.new()
	mine_icon.kind = "burr"
	mine_icon.custom_minimum_size = Vector2(28, 28)
	mine_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mine_icon.accessibility_name = I18n.t("Mines left")
	row.add_child(mine_icon)
	counter = Look.label(row, "0", f_num, 28, Pal.INK, HORIZONTAL_ALIGNMENT_LEFT, false)
	counter.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	counter.custom_minimum_size.x = 44
	counter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	progress = ProgressStrip.new()
	progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	progress.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	progress.accessibility_name = I18n.t("Progress")
	row.add_child(progress)
	timer_box = HBoxContainer.new()
	timer_box.add_theme_constant_override("separation", 6)
	var clock := IconView.new()
	clock.kind = "clock"
	clock.custom_minimum_size = Vector2(22, 22)
	clock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	timer_box.add_child(clock)
	timer_label = Look.label(timer_box, "0:00", f_ui_bold, 18, Pal.INK, HORIZONTAL_ALIGNMENT_RIGHT, false)
	timer_label.size_flags_horizontal = Control.SIZE_SHRINK_END
	timer_label.accessibility_name = I18n.t("Time")
	row.add_child(timer_box)


func _build_toolbar() -> void:
	# One row of four equal keys in every language (a flow container wrapped long labels onto
	# a second row and cost the board its 44 px squares).
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	page.add_child(bar)
	reveal_btn = _tool("trowel", I18n.t("Reveal"), I18n.t("Reveal mode. Taps dig squares."))
	reveal_btn.pressed.connect(func() -> void:
		motion.press(reveal_btn)
		set_flag_mode(false))
	bar.add_child(reveal_btn)
	flag_btn = _tool("pennant", I18n.t("Flag"), I18n.t("Flag mode. Taps mark mines."))
	flag_btn.pressed.connect(func() -> void:
		motion.press(flag_btn)
		set_flag_mode(true))
	bar.add_child(flag_btn)
	hint_btn = _tool("bulb", I18n.t("Hint"), I18n.t("Hint. Open one square that is certainly safe."))
	hint_btn.pressed.connect(func() -> void:
		motion.press(hint_btn)
		hint())
	bar.add_child(hint_btn)
	undo_btn = _tool("undo", I18n.t("Undo"), I18n.t("Undo the last move."))
	undo_btn.pressed.connect(func() -> void:
		motion.press(undo_btn)
		undo())
	bar.add_child(undo_btn)


func _layer() -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	return c


func _layout() -> void:
	render()


func _clear_marks() -> void:
	hint_cell = -1
	hint_anchors = []


## A lost board shows its reason: the numbers that proved the mine get the dashed outline, "Why?"
## and the end sheet carry the sentence, and an undecided loss lights the square the numbers did
## decide as safe. Derived from the undo top, so a reloaded lost board shows it again.
func _mark_loss(prev: Dictionary, next: Dictionary) -> void:
	var dug := _loss_cell(prev, next)
	if dug < 0:
		return
	var r := R.loss_reason(prev, dug)
	if r.is_empty():
		return
	why_text = String(r["why"])
	for a in [r["anchor"], r["anchor2"]]:
		if int(a) >= 0:
			hint_anchors.append(int(a))
	if int(r["safe"]) >= 0:
		hint_cell = int(r["safe"])


## The lowest-index mine that this move opened (a dig opens one; a chord may open several).
func _loss_cell(prev: Dictionary, next: Dictionary) -> int:
	for k in R.size(next):
		if int(next["cells"][k]) == R.OPEN and int(prev["cells"][k]) != R.OPEN and (next["mines"] as Array).has(k):
			return k
	return -1


func _process(delta: float) -> void:
	if st.is_empty() or st["phase"] != "play":
		return
	elapsed += delta
	var s := int(elapsed)
	if s != _shown_second:
		_shown_second = s
		if timer_on:
			timer_label.text = time_text()


func time_text() -> String:
	var s := int(elapsed)
	return "%d:%02d" % [s / 60, s % 60]


# ── flow ────────────────────────────────────────────────────────────────────
func cleared_total() -> int:
	return int(cleared[0]) + int(cleared[1]) + int(cleared[2])


func board_label() -> String:
	var name := I18n.t(R.LEVELS[level]["name"])
	if daily:
		# The date the daily board was dealt, so a board played across midnight keeps its label.
		var parts := daily_date.split("-")
		if parts.size() == 3:
			return I18n.t("%s · Daily %s %d") % [name, I18n.t(MONTHS[clampi(int(parts[1]), 1, 12) - 1]), int(parts[2])]
		var d := Time.get_date_dict_from_system()
		return I18n.t("%s · Daily %s %d") % [name, I18n.t(MONTHS[int(d["month"]) - 1]), int(d["day"])]
	return I18n.t("%s · Board %d") % [name, int(board_no[level])]


## "1 mine left" or "3 mines left": one whole sentence per count, so no grammar is glued on.
func mines_left_text(left: int) -> String:
	return I18n.t("1 mine left") if left == 1 else I18n.t("%d mines left") % left


func _seed_for(lv: int, no: int) -> int:
	return no * 9973 + lv * 1301 + 17


func start_board(lv: int, is_daily: bool, advance: bool) -> void:
	sheets.close_sheets()
	_drop_stamp()
	level = clampi(lv, 0, R.LEVELS.size() - 1)
	if advance:
		board_no[level] = mini(int(board_no[level]) + 1, 999999)
	daily = is_daily
	daily_date = Daily.today() if daily else ""
	milestone_line = ""
	var seed_no: int
	if daily:
		var d := Time.get_date_dict_from_system()
		seed_no = R.daily_seed(int(d["year"]), int(d["month"]), int(d["day"]), level)
	else:
		seed_no = _seed_for(level, int(board_no[level]))
	st = R.new_game(level, seed_no)
	undo_stack.clear()
	_clear_marks()
	why_text = ""
	note = ""
	hints_used = 0
	elapsed = 0.0
	_new_grid()
	persist()
	render()


func _new_grid() -> void:
	if board.cols != int(st["w"]) or board.rows != int(st["h"]):
		board.rebuild(int(st["w"]), int(st["h"]))
	motion.stagger_in(board.cells)


func retry() -> void:
	sheets.close_sheets()
	_drop_stamp()
	if int(st["first"]) < 0:
		return
	st = R.restart(st)
	milestone_line = ""
	undo_stack.clear()
	_clear_marks()
	why_text = ""
	note = ""
	hints_used = 0
	elapsed = 0.0
	persist()
	render()
	motion.stagger_in(board.cells)


func replay_tips() -> void:
	coach_step = 0
	coach_digs = 0
	persist()
	render()


func set_flag_mode(on: bool) -> void:
	flag_mode = on
	note = ""
	persist()
	render()


func tap_cell(i: int) -> void:
	if st.is_empty() or i < 0 or i >= R.size(st):
		return
	if R.over(st):
		if not sheets.is_open():
			sheets.show_end()
		return
	var v: int = st["cells"][i]
	if v == R.OPEN:
		_chord(i)
	elif flag_mode:
		_flag(i)
	else:
		_dig(i)


## Holding a square does what a tap would do in the other mode: flag in Reveal mode, dig in Flag
## mode. A held number chords, as a tap does. The mode buttons stay for anyone who cannot hold.
func hold_cell(i: int) -> void:
	if st.is_empty() or i < 0 or i >= R.size(st) or R.over(st) or sheets.is_open():
		return
	if int(st["cells"][i]) == R.OPEN:
		_chord(i)
		return
	Feedback.play("tap", self)
	if flag_mode:
		_dig(i)
	else:
		_flag(i)


func can_undo() -> bool:
	if undo_stack.is_empty() or st.is_empty():
		return false
	if st["phase"] == "won":
		return false
	return not (st["phase"] == "lost" and st["lost_undo"])


func _push_undo() -> void:
	undo_stack.append(R.copy(st))
	if undo_stack.size() > MAX_UNDO:
		undo_stack.pop_front()


func undo() -> void:
	if not can_undo():
		return
	var used: bool = st["lost_undo"] or st["phase"] == "lost"
	st = R.copy(undo_stack.pop_back())
	st["lost_undo"] = used
	sheets.close_sheets()
	_drop_stamp()
	_clear_marks()
	why_text = ""
	note = ""
	Feedback.play("tap", self)
	persist()
	render()


func _refuse(message: String, i: int = -1) -> void:
	note = message
	if i >= 0 and board.cell(i) != null:
		motion.shake(board.cell(i), 6.0)
	else:
		Feedback.play("error", self)
	render()


func _dig(i: int) -> void:
	if int(st["cells"][i]) == R.FLAG:
		_refuse(I18n.t("Lift the flag first."), i)
		return
	_move(R.reveal(st, i), i)


func _flag(i: int) -> void:
	if st["phase"] == "ready":
		_refuse(I18n.t("Dig once, then place flags."), i)
		return
	var next := R.toggle_flag(st, i)
	if R.key(next) == R.key(st):
		return
	_push_undo()
	st = next
	_clear_marks()
	note = ""
	if int(st["cells"][i]) == R.FLAG:
		coach_step = maxi(coach_step, 2) if coach_step == 1 else coach_step
	motion.pop(board.cell(i), 0.7)
	persist()
	render()


func _chord(i: int) -> void:
	var cnt: int = R.counts(st)[i]
	if cnt <= 0:
		return
	if R.can_chord(st, i):
		if coach_step == 2:
			coach_step = COACH.size()
		_move(R.chord(st, i), i)
		return
	var flags := R.flags_around(st, i)
	if R.open_targets(st, i).is_empty():
		_refuse(I18n.t("Nothing left to open here."), i)
	elif flags < cnt:
		if cnt - flags == 1:
			_refuse(I18n.t("This %d needs 1 more flag.") % cnt, i)
		else:
			_refuse(I18n.t("This %d needs %d more flags.") % [cnt, cnt - flags], i)
	else:
		_refuse(I18n.t("Too many flags around this %d.") % cnt, i)


## Applies a dig or chord: undo snapshot, newly opened squares animate outward, end handling.
func _move(next: Dictionary, origin: int) -> void:
	if R.key(next) == R.key(st):
		return
	var was_ready: bool = st["phase"] == "ready"
	var opened_now: Array = []
	for k in R.size(st):
		if int(st["cells"][k]) != R.OPEN and int(next["cells"][k]) == R.OPEN:
			opened_now.append(k)
	var prev := st
	_push_undo()
	st = next
	_clear_marks()
	if next["phase"] == "lost" and prev["phase"] == "play":
		_mark_loss(prev, next)
	note = ""
	last_open = origin
	if was_ready:
		coach_step = maxi(coach_step, 1) if coach_step == 0 else coach_step
	coach_digs += 1
	if coach_step in [1, 2] and coach_digs > 8:
		coach_step += 1
		coach_digs = 0
	persist()
	render()
	_animate_open(opened_now, origin)
	if R.over(st):
		_end_board()


func _animate_open(opened_now: Array, origin: int) -> void:
	var ordered := board.by_distance(opened_now, origin)
	var nodes: Array = []
	for k in ordered:
		nodes.append(board.cell(k))
	if nodes.size() == 1:
		motion.pop(nodes[0], 0.8)
	elif nodes.size() > 1:
		Feedback.play("place", self)
		motion.stagger_in(nodes)


func _end_board() -> void:
	coach_step = COACH.size()
	var won: bool = st["phase"] == "won"
	milestone_line = ""
	if won:
		cleared[level] = int(cleared[level]) + 1
		milestone_line = _record_win()
		persist()
		_win_moment()
	else:
		motion.shake(board.root, 8.0)
	if instant or reduced_motion or not is_inside_tree():
		sheets.show_end.call_deferred()
	else:
		get_tree().create_timer(END_DELAY).timeout.connect(_show_end_if_still_over)


## Journey record for a won board. A daily board counts for its date (streak) and its own
## milestone key; a journey board counts by level and board number. Replays of one key count once.
func _record_win() -> String:
	if daily:
		var date_key := daily_date if daily_date != "" else Daily.today()
		Daily.record_solve(date_key)
		return Milestones.record("D%d-%s" % [level, date_key], R.JOURNEY_TOTAL)
	return Milestones.record("L%d-B%d" % [level, int(board_no[level])], R.JOURNEY_TOTAL)


## Progress from before milestones existed is credited once, silently: no line, no badge shown.
func _migrate_legacy() -> void:
	if milestones_migrated:
		return
	milestones_migrated = true
	if Milestones.solved_count() == 0:
		# Capped at the last badge step: more legacy keys would add nothing and cost a write each.
		for i in mini(cleared_total(), int(Milestones.STEPS.back())):
			Milestones.record("legacy-%d" % i, R.JOURNEY_TOTAL)
	persist()


func _show_end_if_still_over() -> void:
	if is_inside_tree() and R.over(st) and not sheets.is_open():
		sheets.show_end()


## The signature moment: a ring stamp lands on the board and the flags ripple.
func _win_moment() -> void:
	_drop_stamp()
	stamp = IconView.new()
	stamp.kind = "stamp"
	stamp.accent = Pal.PERSIMMON_DEEP
	stamp.accessibility_name = I18n.t("Board cleared")
	var side := 150.0
	stamp.custom_minimum_size = Vector2(side, side)
	stamp.size = Vector2(side, side)
	fx_layer.add_child(stamp)
	var c := board.root.get_global_rect().get_center() - fx_layer.get_global_rect().position
	stamp.position = c - Vector2(side, side) / 2.0
	stamp.pivot_offset = Vector2(side, side) / 2.0
	stamp.rotation = deg_to_rad(-10.0)
	if not reduced_motion and is_inside_tree():
		stamp.scale = Vector2(1.7, 1.7)
		stamp.modulate.a = 0.0
		var tw := create_tween().set_parallel(true)
		tw.tween_property(stamp, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(stamp, "modulate:a", 0.92, 0.18)
	else:
		stamp.modulate.a = 0.92
	var flags: Array = []
	for k in R.size(st):
		if int(st["cells"][k]) == R.FLAG:
			flags.append(board.cell(k))
	motion.sweep(flags, Pal.PERSIMMON)
	motion.celebrate(fx_layer, board.root.get_global_rect().get_center(), [Pal.PERSIMMON, Pal.INK, Pal.PAPER_LIGHT])
	_bloom_mines()


## The field blooms: every mine on the won board becomes a paper flower, rippling outward from the
## last square opened (the board centre if unknown). 30 ms a step, compressed so the whole ripple
## ends within BLOOM_SPAN + BLOOM_MS (0.6 s). Reduced motion, instant or off-tree: set at rest, no
## tween. Game state never waits for these.
const BLOOM_STEP := 0.03
const BLOOM_SPAN := 0.38
const BLOOM_MS := 0.22
const BLOOM_FROM := 0.2


func _bloom_mines() -> void:
	var mines: Array = []
	for m in st["mines"]:
		if board.cell(int(m)) != null:
			mines.append(int(m))
	if mines.is_empty():
		return
	var centre := (board.rows / 2) * board.cols + board.cols / 2
	var origin := last_open if last_open >= 0 and last_open < R.size(st) else centre
	var ordered := board.by_distance(mines, origin)
	var step := minf(BLOOM_STEP, BLOOM_SPAN / maxi(1, ordered.size() - 1))
	var animate := not (reduced_motion or instant or not is_inside_tree())
	for i in ordered.size():
		var c = board.cell(int(ordered[i]))
		if not animate:
			c.bloom_scale = 1.0
			continue
		c.bloom_scale = BLOOM_FROM
		var tw := create_tween()
		c.bloom_tween = tw
		tw.tween_property(c, "bloom_scale", 1.0, BLOOM_MS).set_delay(i * step) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _drop_stamp() -> void:
	if stamp != null and is_instance_valid(stamp):
		stamp.queue_free()
	stamp = null


# ── hint ────────────────────────────────────────────────────────────────────
func hint() -> void:
	if st.is_empty() or st["phase"] != "play":
		return
	var h := R.hint(st)
	if h.is_empty():
		_refuse(I18n.t("No square is certain yet."))
		return
	var before := st
	var cell_i: int = h["cell"]
	var opened_now: Array = []
	var next := R.reveal(st, cell_i)
	for k in R.size(st):
		if int(st["cells"][k]) != R.OPEN and int(next["cells"][k]) == R.OPEN:
			opened_now.append(k)
	_push_undo()
	st = next
	hints_used += 1
	why_text = h["why"]
	hint_cell = cell_i
	last_open = cell_i
	hint_anchors = []
	for a in [h["anchor"], h["anchor2"]]:
		if int(a) >= 0:
			hint_anchors.append(int(a))
	note = ""
	coach_step = COACH.size() if coach_step == 2 else coach_step
	Feedback.play("tap", self)
	persist()
	render()
	_animate_open(opened_now, cell_i)
	if R.over(st) and before["phase"] == "play":
		_end_board()


# ── render ──────────────────────────────────────────────────────────────────
## Keeps the status line on one line where it can: long translations step the font down
## toward the 16 px floor before they wrap (a second line takes room from the board).
func _fit_status() -> void:
	var font := status.get_theme_font("font")
	var room := status.size.x if status.size.x > 0.0 else page.size.x
	if font == null or room <= 0.0:
		return
	var px := 18
	if status.has_meta(&"_display_px"):
		var base := int(status.get_meta(&"_display_px"))
		px = int(round(base * Display.LARGE_SCALE)) if Display.large_text else base
	while px > 16 and font.get_string_size(status.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
		px -= 1
	status.add_theme_font_size_override("font_size", px)


func status_text() -> String:
	match st["phase"]:
		"won":
			return I18n.t("Field swept.")
		"lost":
			return I18n.t("You dug a mine.")
	if note != "":
		return note
	if hint_cell >= 0:
		return I18n.t("The lit square is safe.")
	if coach_step < COACH.size():
		return I18n.t(COACH[coach_step])
	if st["phase"] == "ready":
		return I18n.t("Tap a square. The first is safe.")
	if flag_mode:
		return I18n.t("Flag mode: tap to mark mines.")
	var left := R.mines_left(st)
	if left < 0:
		return I18n.t("More flags than mines.")
	if left == 0:
		return I18n.t("Every mine is flagged.")
	if left == 1:
		return I18n.t("1 mine left to find.")
	return I18n.t("%d mines left to find.") % left


func render() -> void:
	if not is_inside_tree() or board == null or board.root == null or status == null or st.is_empty():
		return
	title_sub.text = board_label()
	var left := R.mines_left(st)
	counter.text = str(left)
	mine_icon.accessibility_name = mines_left_text(left)
	counter.accessibility_name = mines_left_text(left)
	progress.fraction = float(R.opened(st)) / float(maxi(1, R.safe_total(st)))
	progress.accessibility_name = I18n.t("%d of %d safe squares open") % [R.opened(st), R.safe_total(st)]
	status.text = status_text()
	_fit_status()
	timer_box.visible = timer_on
	timer_label.text = time_text()
	var playing: bool = st["phase"] == "play"
	hint_btn.disabled = not playing
	undo_btn.disabled = not can_undo()
	var mode := 1 if flag_mode else 0
	if _styled_mode != mode:
		_styled_mode = mode
		_style_tool(reveal_btn, not flag_mode)
		_style_tool(flag_btn, flag_mode)
	reveal_btn.accessibility_name = I18n.t("Reveal mode, selected. Taps dig squares.") if not flag_mode else I18n.t("Reveal mode. Taps dig squares.")
	flag_btn.accessibility_name = I18n.t("Flag mode, selected. Taps mark mines.") if flag_mode else I18n.t("Flag mode. Taps mark mines.")
	board.update(st, hint_cell, hint_anchors)


# ── QA hooks (tests, tools/qa_shot.gd, store capture) ───────────────────────
## A fresh deterministic board on `lv`, coach done, unstarted.
func qa_reset(seed_no: int, lv: int = 0) -> void:
	instant = true
	coach_step = COACH.size()
	level = lv
	daily = false
	flag_mode = false   # qa_flag_proven saves Flag mode mid-run; captures always start in Reveal
	board_no[lv] = maxi(1, seed_no)
	start_board(lv, false, false)


func qa_first_cell() -> int:
	return (int(st["h"]) / 2) * int(st["w"]) + int(st["w"]) / 2 - 1


## Plays n moves through the game's own methods: the first dig, then hints.
func qa_play_moves(n: int) -> void:
	for _i in n:
		if st["phase"] == "ready":
			tap_cell(qa_first_cell())
		elif st["phase"] == "play":
			hint()
		else:
			break


## Flags every mine the numbers already prove (what a careful player would mark).
func qa_flag_proven(limit: int = 99) -> void:
	var known := R.known_from(st)
	var d: Dictionary = preload("res://scripts/solver.gd").deduce(int(st["w"]), int(st["h"]), int(st["n"]), known)
	var done := 0
	var was := flag_mode
	flag_mode = true
	var keys: Array = (d["mine"] as Dictionary).keys()
	keys.sort()
	for m in keys:
		if done >= limit:
			break
		if int(st["cells"][m]) == R.HIDDEN:
			tap_cell(int(m))
			done += 1
	flag_mode = was
	render()


func qa_mode(mode: String) -> void:
	instant = true
	# "mode@locale" captures a screen in one language (QA only; the choice is not kept).
	if mode.contains("@"):
		var parts := mode.split("@")
		mode = parts[0]
		set_language(parts[1])
	coach_step = COACH.size()
	match mode:
		"launch":
			qa_reset(1)
			coach_step = 0
			render()
		"mid", "help":
			qa_reset(7)
			qa_play_moves(4)
			qa_flag_proven(2)
			if st["phase"] == "play":
				hint()
			if mode == "help":
				sheets.open_help()
		"adv_launch":
			qa_reset(3, 2)
			render()
		"adv_mid":
			qa_reset(5, 2)
			qa_play_moves(6)
			qa_flag_proven(3)
			if st["phase"] == "play":
				hint()
		"lose":
			qa_reset(7)
			qa_play_moves(3)
			for m in st["mines"]:
				if int(st["cells"][m]) == R.HIDDEN:
					tap_cell(int(m))
					break
		"win":
			qa_reset(7)
			qa_play_moves(400)
		"swept":
			qa_reset(7)
			qa_play_moves(400)
			sheets.close_sheets.call_deferred()   # after the end sheet's own deferred open
		"menu":
			qa_reset(5)
			sheets.open_menu()
		"flagmode":
			qa_reset(7)
			qa_play_moves(3)
			set_flag_mode(true)
		"hold":
			# A hold part-way: the ring fills round a covered mine the numbers prove, one flag already down.
			qa_reset(7)
			qa_play_moves(4)
			qa_flag_proven(1)
			for m in st["mines"]:
				if int(st["cells"][m]) == R.HIDDEN:
					var c = board.cell(int(m))
					c.button_down.emit()
					c.set_process(false)
					c.advance_hold(c.HOLD_SECONDS * 0.7)
					break
	instant = DisplayServer.get_name() == "headless"
	render()
