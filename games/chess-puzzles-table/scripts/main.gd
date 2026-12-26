extends Control
## Chess Puzzles Table: flow, state and saving. The chess rules live in rules.gd, one puzzle in
## session.gd, the board drawing in board_view.gd and the sheets in sheets.gd.
## Identity: slate page, cream and slate squares, one ember accent. See ../DESIGN.md.

const R = preload("res://scripts/rules.gd")
const P = preload("res://scripts/puzzles.gd")
const Endings = preload("res://scripts/endings.gd")
const Session = preload("res://scripts/session.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Look = preload("res://scripts/kit/skin.gd")
const BoardView = preload("res://scripts/board_view.gd")
const Strip = preload("res://scripts/strip.gd")
const Sheets = preload("res://scripts/sheets.gd")
const Daily = preload("res://scripts/daily.gd")
const Milestones = preload("res://scripts/milestones.gd")
const I18n = preload("res://scripts/i18n.gd")
const QaStage = preload("res://scripts/qa_stage.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")

## Raise with every store release (the build number): the system review request is made at
## most once per release.
const RELEASE := 2

const SLATE := Color("#27323D")
const SLATE_DEEP := Color("#1A222B")
const SLATE_MID := Color("#3A4856")
const SLATE_EDGE := Color("#8EA0B0")
const ON_SLATE := Color("#F1EADB")
const INK := Color("#1B232C")
const EMBER := Color("#E8663C")
const EMBER_EDGE := Color("#8F3A1C")
const GOLD := Color("#F2C14E")
const CREAM := Color("#FBF4E2")

const SAVE := "user://chess_puzzles_v1.json"
const COACH := [
	"Tap a piece of yours.",
	"Tap a dotted square to move.",
]
const REPLY_DELAY := 0.55
## Time for one move while "Show me" plays; long enough to follow.
const SHOW_DELAY := 0.85
const SHOW_TIME := 8.0
## Space the page keeps around the board: the margins above and below and the gaps.
const PAGE_MARGIN_V := 20.0
const TIGHT := 720.0
const SIDE_MARGIN := 8.0
const BOARD_MAX := 68.0

var index := 0
var sess := Session.new()
var solved: Dictionary = {}
var sel := -1
var note := ""
var why_text := ""
var milestone_line := ""
var coach_step := 0
var busy := false
var show_pos: Dictionary = {}   # the board "Show me" is playing on; {} when it is not running
var show_text := ""
var show_run := 0
var show_from := -1
var show_to := -1
var reduced_motion := false
var instant := false
var lang := ""  # the chosen language; "" follows the device
var pending: Variant = null
var review := ReviewBridge.new()

var f_title: Font
var f_num: Font
var f_ui: Font
var f_ui_bold: Font
var motion := Motion.new()
var board: BoardView
var strip: Strip
var sheets: Sheets
var scroll: ScrollContainer
var margin: MarginContainer
var page: VBoxContainer
var fx_layer: Control
var sheet_layer: Control
var title_name: Label
var title_sub: Label
var status: Label
var help_btn: Button
var menu_btn: Button
var undo_btn: Button
var hint_btn: Button
var list_btn: Button
var key_btn: Button


func _ready() -> void:
	motion.owner = self
	# Every string is translated explicitly (I18n.t), so the scene must not translate it again.
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	instant = DisplayServer.get_name() == "headless"
	_load()
	review.load_state()
	I18n.apply(lang)
	_fonts()
	motion.reduced_motion = reduced_motion
	sheets = Sheets.new(self)
	_build()
	Display.watch(self)
	get_viewport().size_changed.connect(_layout)
	if not (pending is Dictionary and sess.restore(pending)):
		sess.start(P.get_puzzle(index))
	elif sess.puzzle["id"] != P.get_puzzle(index)["id"]:
		sess.start(P.get_puzzle(index))
	pending = null
	_layout()
	call_deferred("_layout")


## Back on Android: a sheet closes first (the language page returns to the menu); with no sheet
## open the game saves and leaves. Godot's own quit is off (project.godot), so this decides.
func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_GO_BACK_REQUEST or sheets == null:
		return
	if sheets.is_open():
		sheets.back()
	else:
		persist()
		get_tree().quit()


func _fonts() -> void:
	f_title = Look.font("res://fonts/Literata-Variable.ttf", 700)
	f_num = Look.font("res://fonts/Literata-Variable.ttf", 700)
	f_ui = Look.font("res://fonts/Manrope-Variable.ttf", 500)
	f_ui_bold = Look.font("res://fonts/Manrope-Variable.ttf", 800)
	if not I18n.attach_fallbacks([f_ui, f_ui_bold, f_title, f_num]):
		push_warning("No readable font for locale %s; showing English" % TranslationServer.get_locale())
		TranslationServer.set_locale("en")


# ── persistence ─────────────────────────────────────────────────────────────
func _is_num(v: Variant) -> bool:
	return (v is int or v is float) and not is_nan(float(v)) and not is_inf(float(v))


func _load() -> void:
	var s := read_data()
	index = clampi(int(s["index"]), 0, P.count() - 1) if _is_num(s.get("index")) else 0
	solved = {}
	var sv: Variant = s.get("solved")
	if sv is Array:
		for id in sv:
			if id is String and P.index_of(id) >= 0:
				solved[id] = true
	var c: Variant = s.get("coach", 0 if s.is_empty() else COACH.size())
	coach_step = clampi(int(c), 0, COACH.size()) if _is_num(c) else COACH.size()
	reduced_motion = s.get("reduced_motion", false) == true
	var l: Variant = s.get("lang", "")
	lang = l if l is String and I18n.is_known(l) else ""
	pending = s.get("session")


func persist() -> void:
	var ids: Array = solved.keys()
	ids.sort()
	save_data({"index": index, "solved": ids, "coach": coach_step, "reduced_motion": reduced_motion,
		"session": sess.to_dict(), "lang": lang})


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
	if f == null or f.get_length() > 200000:
		return {}
	var j := JSON.new()
	if j.parse(f.get_as_text()) != OK:
		return {}
	var v: Variant = j.data
	if v is Dictionary and v.get("version") == 1 and v.get("state") is Dictionary:
		return v["state"]
	return {}


func is_solved(i: int) -> bool:
	return solved.has(P.get_puzzle(i)["id"])


func solved_count() -> int:
	return solved.size()


# ── language ────────────────────────────────────────────────────────────────
## Switches the game's language ("" follows the device), saves it and rebuilds the screen in
## place. The puzzle, the moves, the undo history and the settings stay as they are. Any
## "Show me" run ends, and the old page is freed with its signal connections.
func set_language(code: String) -> void:
	lang = code if I18n.is_known(code) else ""
	persist()
	I18n.apply(lang)
	milestone_line = ""  # it was written in the old language
	_end_show()
	var gone: Array[Node] = []
	for c in get_children():
		if c.name != "FeedbackAudio":
			gone.append(c)
	# The kit binds viewport signals to the controls it was given; drop those about to go.
	var resized := get_viewport().size_changed
	for conn in resized.get_connections():
		var cb: Callable = conn["callable"]
		for arg in cb.get_bound_arguments():
			if arg is Node and gone.any(func(n: Node) -> bool: return n == arg or n.is_ancestor_of(arg)):
				resized.disconnect(cb)
				break
	for n in gone:
		remove_child(n)
		n.queue_free()
	_fonts()
	sheets = Sheets.new(self)
	_build()
	Display.apply(self)
	_layout()


# ── build ───────────────────────────────────────────────────────────────────
## The smallest size a touch target may have on screen: 44 px, whatever the window's scale.
## The page is laid out in design units, so the design unit is larger when the window is small.
func touch_min() -> float:
	return maxf(48.0, ceilf(44.0 / window_scale()))


## Screen pixels per design unit: the page is designed at 375 x 640 and scales to the window.
func window_scale() -> float:
	if get_viewport() != get_window():
		return 1.0  # a page drawn into a picture has its own size
	var win := Vector2(get_window().size)
	var vp := get_viewport_rect().size
	if win.x > 0.0 and win.y > 0.0 and vp.x > 0.0 and vp.y > 0.0:
		return minf(win.x / vp.x, win.y / vp.y)
	return 1.0


## Every button on the page, with the width it was designed for (kept in meta "base_w").
func _touch_buttons() -> Array[Button]:
	var out: Array[Button] = []
	for b in [help_btn, menu_btn, undo_btn, hint_btn, list_btn, key_btn]:
		if b != null:
			out.append(b)
	return out


func _size_touch(b: Button, t: float) -> void:
	b.custom_minimum_size = Vector2(maxf(float(b.get_meta("base_w", 48.0)), t), t)


func _ghost(text: String, a11y: String, w: float) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = a11y
	b.set_meta("base_w", w)
	b.custom_minimum_size = Vector2(w, 48)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var pad := Vector4(8, 6, 8, 6)
	var clear := Color(0, 0, 0, 0)
	Look.dress(b, {"normal": Look.box(clear, 24, SLATE_EDGE, 2, clear, 0, Vector2.ZERO, pad),
		"hover": Look.box(SLATE_MID, 24, ON_SLATE, 2, clear, 0, Vector2.ZERO, pad),
		"pressed": Look.box(EMBER, 24, EMBER_EDGE, 2, clear, 0, Vector2.ZERO, pad),
		"disabled": Look.box(clear, 24, SLATE_MID, 2, clear, 0, Vector2.ZERO, pad),
		"focus": Look.focus_ring(EMBER, 24), "ink": ON_SLATE, "ink_disabled": Color("#8696A5")}, f_ui_bold, 18)
	return b


func _key_button(text: String, a11y: String, w: float) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = a11y
	b.set_meta("base_w", w)
	b.custom_minimum_size = Vector2(w, 52)
	var pad := Vector4(8, 6, 8, 6)
	var clear := Color(0, 0, 0, 0)
	var normal := Look.key(EMBER, 14, EMBER_EDGE, 4)
	var hover := Look.key(EMBER.lightened(0.08), 14, EMBER_EDGE, 4)
	for sb in [normal, hover]:
		(sb as StyleBoxFlat).content_margin_left = pad.x
		(sb as StyleBoxFlat).content_margin_right = pad.z
	Look.dress(b, {"normal": normal, "hover": hover, "pressed": Look.box(EMBER_EDGE, 14, EMBER_EDGE, 1, clear, 0, Vector2.ZERO, pad),
		"disabled": Look.box(SLATE_MID, 14, SLATE_MID, 1, clear, 0, Vector2.ZERO, pad),
		"focus": Look.focus_ring(ON_SLATE, 14), "ink": INK, "ink_disabled": Color("#8696A5")}, f_ui_bold, 18)
	return b


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = SLATE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	Look.texture_layer(self, Look.grain(SLATE_DEEP, 0.12, 128, 17))
	scroll = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	margin = MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, int(SIDE_MARGIN))
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 12)
	scroll.add_child(margin)
	page = VBoxContainer.new()
	page.add_theme_constant_override("separation", 8)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(page)
	SafeArea.attach(scroll)
	var row := HBoxContainer.new()
	row.layout_direction = I18n.direction()
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", -2)
	titles.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(titles)
	# The game's name is never translated.
	title_name = Look.label(titles, "Chess Puzzles Table", f_title, 24, ON_SLATE, HORIZONTAL_ALIGNMENT_LEFT, true)
	title_name.accessibility_name = "Chess Puzzles Table"
	title_sub = Look.label(titles, "", f_ui, 16, ON_SLATE, HORIZONTAL_ALIGNMENT_LEFT, true)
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
	var top_gap := Control.new()
	top_gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	top_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(top_gap)
	strip = Strip.new()
	strip.layout_direction = Control.LAYOUT_DIRECTION_LTR  # the strip never mirrors
	strip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	page.add_child(strip)
	board = BoardView.new()
	board.layout_direction = Control.LAYOUT_DIRECTION_LTR  # the board and coordinates never mirror
	board.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	board.instant = instant
	board.reduced_motion = reduced_motion
	board.square_pressed.connect(tap_square)
	page.add_child(board)
	status = Look.label(page, "", f_ui_bold, 18, ON_SLATE, HORIZONTAL_ALIGNMENT_CENTER, true)
	status.custom_minimum_size.y = 52  # room for two lines, so the board does not jump
	status.accessibility_name = I18n.t("Status")
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(spacer)
	var actions := HFlowContainer.new()
	actions.layout_direction = I18n.direction()
	actions.add_theme_constant_override("h_separation", 8)
	actions.add_theme_constant_override("v_separation", 8)
	actions.alignment = FlowContainer.ALIGNMENT_CENTER
	page.add_child(actions)
	undo_btn = _ghost(I18n.t("Undo"), I18n.t("Undo"), 68)
	undo_btn.pressed.connect(func() -> void:
		motion.press(undo_btn)
		undo())
	actions.add_child(undo_btn)
	hint_btn = _ghost(I18n.t("Hint"), I18n.t("Hint"), 68)
	hint_btn.pressed.connect(func() -> void:
		motion.press(hint_btn)
		_on_hint())
	actions.add_child(hint_btn)
	list_btn = _ghost(I18n.t("Puzzles"), I18n.t("Puzzle list"), 96)
	list_btn.pressed.connect(func() -> void:
		motion.press(list_btn)
		sheets.open_list())
	actions.add_child(list_btn)
	key_btn = _key_button(I18n.t("Next"), I18n.t("Next puzzle"), 84)
	key_btn.pressed.connect(func() -> void:
		motion.press(key_btn)
		_on_key())
	actions.add_child(key_btn)
	scroll.resized.connect(_layout)
	fx_layer = _layer()
	fx_layer.z_index = 90
	sheet_layer = _layer()
	sheet_layer.layout_direction = I18n.direction()
	sheet_layer.z_index = 100


func _layer() -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	return c


func _layout() -> void:
	_fit_page()
	_fit_board()
	render()


func _fit_page() -> void:
	if scroll == null or margin == null:
		return
	margin.custom_minimum_size.y = maxf(0.0, scroll.size.y)


## The largest square that fits both ways: across the width and, with everything else on the
## page, down the height. Nothing scrolls and nothing passes an edge: 44 screen px squares from 375
## wide upward, 40 px below that.
func _fit_board() -> void:
	if scroll == null or board == null or page == null:
		return
	# The visible rectangle, not the scroll box: the box catches up a frame after a resize.
	var vp := get_viewport_rect().size
	var w := vp.x
	var h := vp.y
	var by_width := floorf((w - 2.0 * SIDE_MARGIN) / 8.0)
	for b in _touch_buttons():
		_size_touch(b, touch_min())
	# Short windows give their spare room to the board: tighter gaps, and only the puzzle line on top.
	var tight := h < TIGHT
	title_name.visible = not tight
	page.add_theme_constant_override("separation", 3 if tight else 8)
	margin.add_theme_constant_override("margin_top", 4 if tight else 8)
	margin.add_theme_constant_override("margin_bottom", 4 if tight else 12)
	var fixed := page.get_combined_minimum_size().y - board.get_combined_minimum_size().y
	var by_height := floorf((h - (8.0 if tight else PAGE_MARGIN_V) - fixed) / 8.0)
	var floor_px := ceilf((44.0 if get_window().size.x >= 375 else 40.0) / window_scale())
	var sq := minf(minf(by_width, BOARD_MAX), maxf(by_height, floor_px))  # never wider than the page
	if sq != board.sq_px or strip.custom_minimum_size.x != sq * 8.0:
		board.set_square_size(sq)
		strip.custom_minimum_size = Vector2(sq * 8.0, 48)


# ── flow ────────────────────────────────────────────────────────────────────
func open_puzzle(i: int) -> void:
	sheets.close_sheets()
	index = clampi(i, 0, P.count() - 1)
	sess.start(P.get_puzzle(index))
	sel = -1
	note = ""
	why_text = ""
	milestone_line = ""
	busy = false
	_end_show()
	persist()
	render()


func next_index() -> int:
	for step in range(1, P.count() + 1):
		var i := (index + step) % P.count()
		if not is_solved(i):
			return i
	return (index + 1) % P.count()


func next_puzzle() -> void:
	open_puzzle(next_index())


func my_turn() -> bool:
	return not busy and sess.phase == "play"


func can_undo() -> bool:
	return not busy and sess.can_undo()


func _say(text: String, sound: String = "") -> void:
	note = text
	if sound != "":
		Feedback.play(sound, self)
	render()


func tap_square(sq: int) -> void:
	if busy or sheets.is_open():
		return
	match sess.phase:
		"solved":
			return
		"wrong":
			_say("Undo, or try again.", "error")
			return
		"reply":
			return
	var b: PackedInt32Array = sess.pos["b"]
	if sel >= 0 and sq in sess.destinations(sel):
		_move(sel, sq)
		return
	if b[sq] * sess.turn() > 0:
		sel = -1 if sq == sel else sq
		note = ""
		sess.hint_level = 0
		if sel >= 0:
			coach_step = maxi(coach_step, 1)
		Feedback.play("tap", self)
		render()
		return
	if sel >= 0:
		sel = -1
		_say("It cannot go there.", "error")
	else:
		_say("Tap one of your pieces.", "error")


func _move(from: int, to: int) -> void:
	var m := sess.move_for(from, to)
	if m < 0:
		return
	sel = -1
	note = ""
	var res := sess.play(m)
	coach_step = COACH.size()
	render()
	board.slide(from, to)
	match res["result"]:
		"correct":
			Feedback.play("place", self)
			busy = true
			render()
			if instant or reduced_motion or not is_inside_tree():
				_do_reply()
			else:
				get_tree().create_timer(REPLY_DELAY).timeout.connect(_do_reply)
		"wrong":
			Feedback.play("error", self)
		"solved":
			_solved()
	persist()


func _do_reply() -> void:
	if not is_inside_tree() or sess.phase != "reply":
		busy = false
		render()
		return
	sess.apply_reply()
	busy = false
	render()
	board.slide(sess.last_from, sess.last_to)
	if sess.phase == "solved":  # the reply left you no move: stalemate, the draw is held
		_solved()
	else:
		Feedback.play("place", self)
	persist()


func _solved() -> void:
	var id: String = sess.puzzle["id"]
	var newly := not solved.has(id)
	solved[id] = true
	milestone_line = Milestones.record(id, P.count()) if newly else ""
	if newly:
		# Every finished puzzle counts as a round for the review pause, whatever the result.
		review.record_completion(maxi(solved_count(), review.completions() + 1))
	if index == Daily.index_for(Daily.today(), P.count()):
		Daily.record_solve(Daily.today())
	Feedback.play("solve", self)
	if not reduced_motion and is_inside_tree() and not instant:
		motion.celebrate(fx_layer, board.get_global_rect().get_center(), [EMBER, GOLD, CREAM])
	render()


func _on_key() -> void:
	match sess.phase:
		"wrong":
			undo()
		"solved":
			# Pressing Next after a solved puzzle is the natural pause: the bridge decides whether
			# the system review request may show now (it never does during a busy reply).
			review.maybe_request_review(RELEASE, not busy)
			next_puzzle()


func undo() -> void:
	if busy or not sess.can_undo():
		return
	_end_show()
	sess.undo()
	sel = -1
	note = ""
	milestone_line = ""
	Feedback.play("tap", self)
	persist()
	render()


## The Hint button: a hint, or after a wrong move "Show me".
func _on_hint() -> void:
	if sess.phase == "wrong":
		show_me()
	else:
		hint()


## Plays what the other side does to a wrong move, on the board only: the puzzle and the save
## stay where they are. Undo, Try again or another puzzle stops it at any moment.
func show_me() -> void:
	if sess.phase != "wrong" or busy:
		return
	var line := sess.refutation()
	_end_show()
	show_pos = sess.pos
	Feedback.play("tap", self)
	_show_step(show_run, line, 0)


func _show_step(run: int, line: Dictionary, i: int) -> void:
	if run != show_run or show_pos.is_empty() or not is_inside_tree():
		return
	var moves: PackedInt32Array = line["moves"]
	if i >= moves.size():
		show_text = line["text"]
		render()
		return
	show_from = R.from_of(moves[i])
	show_to = R.to_of(moves[i])
	show_pos = R.apply(show_pos, moves[i])
	render()
	board.slide(show_from, show_to)
	if i > 0 or not instant:
		Feedback.play("place", self)
	if instant:
		_show_step(run, line, i + 1)
	else:
		get_tree().create_timer(clampf(SHOW_TIME / moves.size(), 0.5, SHOW_DELAY)).timeout.connect(_show_step.bind(run, line, i + 1))


func showing() -> bool:
	return not show_pos.is_empty()


func _end_show() -> void:
	show_run += 1
	show_pos = {}
	show_text = ""
	show_from = -1
	show_to = -1


func hint() -> void:
	if not my_turn():
		return
	sel = -1
	sess.hint()
	why_text = sess.why()
	note = ""
	Feedback.play("tap", self)
	render()


# ── render ──────────────────────────────────────────────────────────────────
func status_text() -> String:
	match sess.phase:
		"solved":
			return _solved_text()
		"wrong":
			if showing():
				return I18n.t(show_text) if show_text != "" else I18n.t("Watch what happens.")
			return I18n.t(sess.note)
	if busy:
		return I18n.t(P.replies(sess.turn()))
	if note != "":
		return I18n.t(note)
	if coach_step < COACH.size():
		return I18n.t(COACH[coach_step])
	if sess.hint_level == 1:
		return I18n.t("Try the lit piece.")
	if sess.hint_level >= 2:
		return I18n.t("Move it to the lit square.")
	if sess.step == 0:
		return I18n.t(P.to_move(sess.turn()))
	if sess.is_ending():
		return I18n.t("Your move. Hold on.") if sess.puzzle["kind"] == "hold" else I18n.t("Your move. Still winning.")
	return I18n.t("Now take the piece.") if sess.puzzle["kind"] == "fork" else I18n.t("Now deliver checkmate.")


## The solved line: the result, the one-sentence idea (why), then a milestone if one was just reached.
func _solved_text() -> String:
	var line := I18n.t(sess.note)
	if not sess.is_ending():
		line += " " + I18n.t(P.why(sess.puzzle))
	if milestone_line != "":
		line += " " + milestone_line
	return line


func render() -> void:
	if not is_inside_tree() or board == null or status == null or sess.puzzle.is_empty():
		return
	var p := sess.puzzle
	title_sub.text = I18n.t("Puzzle %d · %s") % [index + 1, I18n.t(P.goal(p))]
	status.text = status_text()
	board.pos = show_pos if showing() else sess.pos
	board.flipped = sess.player() == R.BLACK
	board.selected = sel
	board.dests = sess.destinations(sel) if sel >= 0 else PackedInt32Array()
	board.hint_from = sess.hint_from()
	board.hint_to = sess.hint_to()
	board.last_from = show_from if show_from >= 0 else sess.last_from
	board.last_to = show_to if show_to >= 0 else sess.last_to
	var kings: PackedInt32Array = board.pos["ks"]
	board.face_sq = (kings[0] + kings[1]) >> 1 if sess.is_ending() and Endings.facing(board.pos) else -1
	var done: bool = sess.phase == "solved"
	var ks: PackedInt32Array = sess.pos["ks"]
	board.mate_sq = ks[0 if sess.turn() == R.WHITE else 1] if done and p["kind"] in ["mate1", "mate2"] else -1
	board.win_sq = -1
	if done and p["kind"] == "fork":
		board.win_sq = sess.captured_sq
	elif done and p["kind"] == "promote":
		board.win_sq = sess.last_to
	board.refresh()
	strip.set_state(sess.player() == R.WHITE, p["kind"], sess.total_steps(), sess.done_steps())
	undo_btn.disabled = not can_undo()
	var wrong: bool = sess.phase == "wrong"
	# Three buttons at a time: after a mistake Try again is the undo, and a solved puzzle needs no hint.
	undo_btn.visible = not wrong
	hint_btn.visible = not done
	hint_btn.disabled = not (my_turn() or wrong)
	hint_btn.text = I18n.t("Show me") if wrong else I18n.t("Hint")
	hint_btn.accessibility_name = I18n.t("Show me what happens") if wrong else I18n.t("Hint")
	var show_key: bool = sess.phase == "wrong" or done
	key_btn.visible = show_key
	key_btn.text = I18n.t("Retry") if wrong else I18n.t("Next")
	key_btn.accessibility_name = I18n.t("Try again") if wrong else I18n.t("Next puzzle")
	# A new button label can wrap or unwrap the action row: the board follows the page height.
	_fit_board()


# ── QA hooks (tests, tools/qa_shot.gd, store capture) ───────────────────────
## Plays the puzzle's own answer through the real tap methods until it ends.
func qa_solve() -> void:
	var guard := 0
	while sess.phase == "play" and guard < 40:
		guard += 1
		var m := sess.expected_move()
		tap_square(R.from_of(m))
		tap_square(R.to_of(m))


## Plays the first answer move only, leaving the computer's reply done.
func qa_first_move() -> void:
	var m := sess.expected_move()
	tap_square(R.from_of(m))
	tap_square(R.to_of(m))


func qa_open(id: String) -> void:
	open_puzzle(P.index_of(id))


func qa_mode(mode: String) -> void:
	QaStage.show(self, mode)
