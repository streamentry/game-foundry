extends Control
## Region Digits: the bench with one panel on it and what the player does there. shelf.gd holds the
## panels, bench.gd the rules of play, logic.gd the deductions, save.gd the file; panel_view.gd draws
## the wood and sheets.gd what lies over the bench. See ../DESIGN.md.

const Shelf = preload("res://scripts/shelf.gd")
const Bench = preload("res://scripts/bench.gd")
const Save = preload("res://scripts/save.gd")
const Reasons = preload("res://scripts/reasons.gd")
const Palette = preload("res://scripts/palette.gd")
const Signs = preload("res://scripts/signs.gd")
const PanelView = preload("res://scripts/panel_view.gd")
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
const MARGIN := 10
const WIDEST := 760.0
const DISC := 62.0
const PAUSE_BEFORE_ASKING := 2.5
const DOUBLE_TAP_MS := 350
const TITLE_FONT := "res://fonts/GFSDidot-Regular.ttf"
const TEXT_FONT := "res://fonts/Commissioner-Variable.ttf"

var data: Dictionary = {}
var save_path := Save.PATH
var bench: Bench
var chosen := -1
var writing_notes := false
var hint := {}
var named := false  # whether the hint has given its digit away
var why := ""
var status := ""
var settings_note := ""
var instant := false  # headless tests and captures: no guard, no waiting
var review := ReviewBridge.new()
var nudges := Nudges.new()
var motion := Motion.new()
var f_title: Font
var f_ui: Font
var f_bold: Font
var clipboard_get: Callable = DisplayServer.clipboard_get  # replaced by tests
var clipboard_set: Callable = DisplayServer.clipboard_set
var quit_app: Callable  # replaced by tests, so no test really quits
var _back_frame := -9
var _last_key := ""
var _last_time := -9999
var _laid_at := -9999
var _turn := 0  # counts actions, so a delayed request knows the player has gone on

var ground: ColorRect  # felt; paper while a sheet lies over the bench
var frame: MarginContainer
var sheets: Sheets
var view: PanelView
var place_label: Label
var status_label: Label
var shelf_button: Button
var help_button: Button
var pad: Control
var digit_keys: Array[Button] = []
var next_button: Button
var undo_button: Button
var erase_button: Button
var notes_button: Button
var hint_button: Button


func _ready() -> void:
	quit_app = get_tree().quit
	set_anchors_preset(Control.PRESET_FULL_RECT)
	data = Save.load_from(save_path)
	if data["damaged"]:
		status = "The saved panels could not be read. Here is a fresh shelf."
	review.load_state()
	Display.watch(self)
	Feedback.load_settings()
	get_tree().quit_on_go_back = false
	var t := Telemetry.instance()
	if t:
		t.allow_events(["puzzle_start", "puzzle_complete", "level_complete", "hint_used"])
	resized.connect(_keep_narrow)
	rebuild()


## Builds the whole screen again: at the start and when the language changes.
func rebuild() -> void:
	I18n.apply(String(data["lang"]))
	_load_fonts()
	motion.reduced_motion = data["still"] or instant
	for c in get_children():
		remove_child(c)
		c.queue_free()
	ground = ColorRect.new()
	ground.color = Palette.FELT
	ground.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(ground)
	frame = MarginContainer.new()
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(frame)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	frame.add_child(column)
	_build_top(column)
	view = PanelView.new()
	view.layout_direction = Control.LAYOUT_DIRECTION_LTR
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.font = f_bold
	view.still = data["still"] or instant
	view.pressed.connect(on_square)
	column.add_child(view)
	status_label = label("", f_ui, 17, Palette.INK)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status_label.custom_minimum_size.y = 46
	status_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	column.add_child(status_label)
	_build_pad(column)
	_build_tools(column)
	sheets = Sheets.new(self)
	sheets.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(sheets)
	SafeArea.attach(frame)
	SafeArea.attach(sheets)
	_keep_narrow()
	if bench != null and bench.panel["id"] == data["at"]:
		_show_bench()  # another language, the same panel: undo, notes and choice stay
	else:
		_lay(String(data["at"]), false)
	Display.apply(self)


func _keep_narrow() -> void:
	if frame == null:
		return
	var side := maxi(MARGIN, int((size.x - WIDEST) / 2.0))
	for s in ["left", "right"]:
		frame.add_theme_constant_override("margin_" + s, side)
	for s in ["top", "bottom"]:
		frame.add_theme_constant_override("margin_" + s, MARGIN)


func _load_fonts() -> void:
	f_title = Look.font(TITLE_FONT)
	f_ui = Look.font(TEXT_FONT, 450)
	f_bold = Look.font(TEXT_FONT, 650, {}, {"lnum": 1})
	# A language this device cannot draw falls back to English rather than to empty boxes.
	if not I18n.attach_fallbacks([f_ui, f_bold, f_title]):
		I18n.apply("en")


func _build_top(column: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	column.add_child(row)
	shelf_button = sign_button("drawers", "Panels", Vector2(48, 48))
	shelf_button.pressed.connect(on_shelf)
	row.add_child(shelf_button)
	var names := VBoxContainer.new()
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.add_theme_constant_override("separation", -2)
	row.add_child(names)
	var title := label("Region Digits", f_title, 25, Palette.INK)
	title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	place_label = label("", f_ui, 16, Palette.INK_SOFT)
	place_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	for l in [title, place_label]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		names.add_child(l)
	help_button = sign_button("help", "Help", Vector2(48, 48))
	help_button.pressed.connect(on_help)
	row.add_child(help_button)


## Five digits; once the panel is finished their place is taken by the way to the next one.
func _build_pad(column: VBoxContainer) -> void:
	pad = HBoxContainer.new()
	pad.add_theme_constant_override("separation", 8)
	pad.layout_direction = Control.LAYOUT_DIRECTION_LTR
	pad.custom_minimum_size.y = DISC
	column.add_child(pad)
	digit_keys.clear()
	for d in range(1, 6):
		var b := key_button(str(d), false)
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		b.add_theme_font_size_override("font_size", 28)
		b.custom_minimum_size = Vector2(DISC, DISC)
		b.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
		dress(b, Palette.BOXWOOD, Palette.INK, int(DISC / 2.0))  # loose inlays, ready to be set
		b.pressed.connect(on_digit.bind(d))
		pad.add_child(b)
		digit_keys.append(b)
	next_button = key_button("Next panel", true)
	next_button.custom_minimum_size.y = DISC
	next_button.pressed.connect(on_next)
	column.add_child(next_button)


func _build_tools(column: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	column.add_child(row)
	undo_button = sign_button("undo", "Undo")
	erase_button = sign_button("erase", "Erase")
	notes_button = sign_button("notes", "Notes")
	hint_button = sign_button("hint", "Hint")
	undo_button.pressed.connect(on_undo)
	erase_button.pressed.connect(on_erase)
	notes_button.pressed.connect(on_notes)
	hint_button.pressed.connect(on_hint)
	for b in [undo_button, erase_button, notes_button, hint_button]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_undress(b)
		row.add_child(b)


# --- the words and buttons every screen uses ---

func label(text: String, font: Font, size_px: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func key_button(text: String, main: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(48, 52)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_font_override("font", f_bold)
	b.add_theme_font_size_override("font_size", 18)
	dress(b, Palette.WALNUT if main else Palette.BOXWOOD, Palette.PAPER if main else Palette.INK)
	return b


func dress(b: Button, fill: Color, ink: Color, corner: int = 12) -> void:
	var pad_in := Vector4(6, 5, 6, 5)
	var edge := 2 if corner > 12 else 1
	var none := Color(0, 0, 0, 0)
	var shade := Color(0.17, 0.1, 0.07, 0.28)
	var faces := {
		"normal": Look.box(fill, corner, Palette.BOXWOOD_EDGE, edge, shade, 3, Vector2(0, 3), pad_in),
		"hover": Look.box(fill.lightened(0.08), corner, Palette.BOXWOOD_EDGE, edge, shade, 3, Vector2(0, 3), pad_in),
		"pressed": Look.box(fill.darkened(0.1), corner, Palette.BOXWOOD_EDGE, 2, none, 0, Vector2.ZERO, pad_in),
		"disabled": Look.box(Color(fill, 0.38), corner, Color(Palette.BOXWOOD_EDGE, 0.4), edge, none, 0, Vector2.ZERO, pad_in),
	}
	for state in faces:
		b.add_theme_stylebox_override(state, faces[state])
		b.add_theme_stylebox_override(state + "_mirrored", faces[state])  # Arabic and Hebrew ask for these
	b.add_theme_stylebox_override("focus", Look.box(none, corner, Palette.INK, 3, none, 0, Vector2.ZERO, pad_in))
	for item in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(item, ink)
	b.add_theme_color_override("font_disabled_color", Color(ink, 0.5))


## Tools lie on the felt without a key around them: only the sign, and a ground while pressed.
func _undress(b: Button) -> void:
	var none := Color(0, 0, 0, 0)
	for state in ["normal", "hover", "disabled"]:
		b.add_theme_stylebox_override(state, Look.box(none, 12))
	b.add_theme_stylebox_override("pressed", Look.box(Palette.FELT_DEEP, 12))


## A button that carries a drawn sign; its name is for screen readers and the key in the help.
func sign_button(sign_name: String, spoken: String, least: Vector2 = Vector2(48, 50)) -> Button:
	var b := key_button("", false)
	b.custom_minimum_size = least
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.accessibility_name = I18n.t(spoken)
	b.draw.connect(func() -> void:
		var ink := Palette.PAPER if b == notes_button and writing_notes else Palette.INK
		Signs.draw(b, sign_name, b.size / 2.0, 15.0 if least.x == 48 and least.y == 50 else 13.0, Color(ink, 0.4) if b.disabled else ink))
	return b


# --- what is on the bench ---

## Puts a panel on the bench as it was left.
func _lay(key: String, count: bool = true) -> void:
	var panel := Shelf.panel(key)
	if panel.is_empty():
		key = Shelf.key_of(0, 0)
		panel = Shelf.panel(key)
	data["at"] = key
	bench = Bench.new(panel, data["panels"].get(key, {}))
	chosen = -1
	_forget_hint()
	_show_bench()
	if count:
		_keep()
		var t := Telemetry.instance()
		if t:
			t.track("puzzle_start", {"level": _level()})


func _show_bench() -> void:
	view.build(bench.panel)
	view.values = bench.values
	view.polish(bench.polished(), false)
	refresh()


## 1 to 6 for the drawers, 7 for a daily panel: the only thing statistics learn about a panel.
func _level() -> int:
	return 7 if Shelf.is_daily(data["at"]) else Shelf.drawer_of(data["at"]) + 1


func place_name() -> String:
	var key: String = data["at"]
	if Shelf.is_daily(key):
		return I18n.t("Today's panel") if key == today_key() else I18n.t("Panel of %s") % key.trim_prefix("day-")
	return "%s %d" % [I18n.t(Shelf.WOODS[Shelf.drawer_of(key)]), Shelf.number_of(key) + 1]


func refresh() -> void:
	place_label.text = place_name()
	var done := bench.is_done()
	view.values = bench.values
	view.notes = bench.notes
	view.bad = bench.wrong()
	view.chosen = chosen
	view.framed = int(hint.get("cell", -1))
	view.proof = Bench.proof(hint)
	view.filled = hint.get("filled", [])
	view.ghost = int(hint.get("digit", 0)) if named else 0
	for i in view.squares.size():
		view.squares[i].accessibility_name = _spoken(i)
	view.queue_redraw()
	pad.visible = not done
	next_button.visible = done
	for k in digit_keys.size():
		# A piece of three squares takes no 4: the keys say so.
		digit_keys[k].disabled = chosen >= 0 and (k + 1 > int(bench.panel["sizes"][chosen]) or bench.inlaid(chosen))
	undo_button.disabled = not bench.can_undo()
	erase_button.disabled = chosen < 0 or bench.inlaid(chosen) or (bench.values[chosen] == 0 and bench.notes[chosen] == 0)
	hint_button.disabled = done
	notes_button.disabled = done
	if writing_notes:
		dress(notes_button, Palette.WALNUT, Palette.PAPER)
	else:
		_undress(notes_button)
	notes_button.accessibility_name = I18n.t("Notes are on: digits go in small.") if writing_notes else I18n.t("Notes")
	for b in [undo_button, erase_button, notes_button, hint_button]:
		b.queue_redraw()
	status_label.text = I18n.t(status) if status != "" else _standing_line(done)


func _standing_line(done: bool) -> String:
	if done:
		return I18n.t("The panel is finished.")
	if writing_notes:
		return I18n.t("Notes are on: digits go in small.")
	if int(data["finished"]) < 2 and chosen < 0:
		return I18n.t("Tap a square, then a digit.")
	if int(data["finished"]) < 2 and not bench.inlaid(chosen) and bench.values[chosen] == 0:
		var n := int(bench.panel["sizes"][chosen])
		return I18n.t("This piece takes only a 1.") if n == 1 else I18n.t("This piece takes the digits 1 to %d.") % n
	return ""


func _spoken(i: int) -> String:
	var w := int(bench.panel["w"])
	var what := I18n.t("empty")
	if int(bench.values[i]) > 0:
		what = str(bench.values[i])
		if bench.inlaid(i):
			what += ", " + I18n.t("inlaid")
		if view.bad.has(i):
			what += ", " + I18n.t("breaks a rule")
	elif int(bench.notes[i]) > 0:
		what = I18n.t("Notes") + " " + " ".join(PackedStringArray(Bench.Logic.digits_of(bench.notes[i])))
	var out := I18n.t("Row %d, column %d: %s") % [i / w + 1, i % w + 1, what]
	out += ", " + I18n.t("piece %d, squares: %d") % [int(bench.panel["regions"][i]) + 1, int(bench.panel["sizes"][i])]
	if i == chosen:
		out += ", " + I18n.t("chosen")
	if i == view.framed:
		out += ", " + I18n.t("framed by the hint")
	if view.proves(i):
		out += ", " + I18n.t("helps to prove the hint") + " " + view.letters_of(i)
	return out.strip_edges()


# --- what the player does ---

func on_square(i: int) -> void:
	if sheets.is_open():
		return
	_turn += 1
	status = ""
	chosen = -1 if chosen == i else i
	if not hint.is_empty() and i != int(hint["cell"]):
		_forget_hint()
	elif not hint.is_empty():
		chosen = i
	if chosen >= 0:
		Feedback.play("tap", self)
	refresh()


## True when the same key comes again faster than anybody means it: a double tap.
func _twice(what: String) -> bool:
	var now := Time.get_ticks_msec()
	var again: bool = not instant and what == _last_key and now - _last_time < DOUBLE_TAP_MS
	_last_key = what
	_last_time = now
	return again


func on_digit(d: int) -> void:
	if sheets.is_open() or bench.is_done() or _twice("digit %d %d" % [d, chosen]):
		return
	if not instant and Time.get_ticks_msec() - _laid_at < DOUBLE_TAP_MS:
		return  # the second half of a double tap on "Next panel"
	_turn += 1
	status = ""
	if chosen < 0 and not hint.is_empty():
		chosen = int(hint["cell"])
	var before := bench.polished()
	var problem := bench.note(chosen, d) if writing_notes else bench.put(chosen, d)
	match problem:
		"no_square":
			status = "Tap a square first."
		"inlaid":
			status = "This digit is set in the wood."
		"filled":
			status = "Erase the digit first, then write notes."
	if problem != "":
		Feedback.play("error", self)
		refresh()
		return
	if not writing_notes:
		_forget_hint()
	_settle_change(before, not writing_notes)


## After a change of digits or notes: save, polish what is now finished, say what is wrong.
func _settle_change(before: Array, digit: bool) -> void:
	var now := bench.polished()
	var fresh := false
	for r in now.size():
		fresh = fresh or (now[r] and not before[r])
	view.values = bench.values
	view.polish(now, true)
	var sound := "place" if digit else "tap"
	if digit and chosen >= 0 and int(bench.values[chosen]) > 0 and bench.wrong().has(chosen):
		status = "Twice in one piece, or touching its equal."
		sound = "error"
	elif fresh:
		sound = "chime"
	if bench.is_done():
		_finish()
	else:
		Feedback.play(sound, self)
	_keep()
	refresh()


func _finish() -> void:
	chosen = -1
	writing_notes = false
	var first: bool = Save.state_of(data, data["at"]) != "done"
	Feedback.play("solve", self)
	view.celebrate()
	if not first:
		return
	data["finished"] = maxi(int(data["finished"]), review.completions()) + 1  # goes on if the save was lost
	var t := Telemetry.instance()
	if t:
		t.track("puzzle_complete", {"level": _level()})
	review.record_completion(int(data["finished"]))
	_ask_when_idle()


## The store's own rating sheet, only after a finished panel and a pause with nothing pressed.
func _ask_when_idle() -> void:
	if instant or not is_inside_tree():
		review.maybe_request_review(RELEASE, not sheets.is_open())
		return
	var turn := _turn
	await get_tree().create_timer(PAUSE_BEFORE_ASKING).timeout
	if turn == _turn and not sheets.is_open():
		review.maybe_request_review(RELEASE, true)


func on_erase() -> void:
	if sheets.is_open():
		return
	_turn += 1
	status = ""
	var before := bench.polished()
	if bench.erase(chosen) == "":
		_forget_hint()
		_settle_change(before, false)
	else:
		refresh()


func on_undo() -> void:
	if sheets.is_open():
		return
	_turn += 1
	status = ""
	_forget_hint()
	if bench.undo():
		view.settle()
		view.values = bench.values
		view.polish(bench.polished(), false)
		Feedback.play("page", self)
		_keep()
	refresh()


func on_notes() -> void:
	if sheets.is_open():
		return
	_turn += 1
	status = ""
	writing_notes = not writing_notes
	Feedback.play("tap", self)
	refresh()


## First tap: where to look, and the squares that prove it. Second tap: the digit. Third: it is set.
func on_hint() -> void:
	if sheets.is_open() or bench.is_done() or _twice("hint"):
		return
	_turn += 1
	if hint.is_empty():
		hint = bench.hint()
		named = false
		if hint.is_empty():
			refresh()
			return
		chosen = int(hint["cell"])
		why = Reasons.of(hint)
		bench.hints += 1
		status = "The framed digit cannot stay. Tap Hint to lift it." if hint["kind"] == "mistake" else "Look at the framed square. Tap Hint for its digit."
		Feedback.play("tap", self)
		var t := Telemetry.instance()
		if t:
			t.track("hint_used", {"level": _level()})
	elif hint["kind"] != "mistake" and not named:
		named = true
		status = "Tap Hint to set it. The question mark says why."
		Feedback.play("tap", self)
	else:
		var step := hint
		var before := bench.polished()
		status = ""
		chosen = int(step["cell"])
		if step["kind"] == "mistake":
			bench.erase(chosen)
		else:
			bench.put(chosen, int(step["digit"]))
		hint = {}
		named = false
		_settle_change(before, true)
		return
	refresh()


func _forget_hint() -> void:
	hint = {}
	named = false
	why = ""


func on_help() -> void:
	if not sheets.is_open():
		_turn += 1
		sheets.help()


func on_shelf() -> void:
	if not sheets.is_open():
		_turn += 1
		sheets.shelf(maxi(Shelf.drawer_of(data["at"]), 0))


func open_panel(key: String) -> void:
	_turn += 1
	status = ""
	writing_notes = false
	sheets.close()
	_lay(key)
	_laid_at = Time.get_ticks_msec()
	Feedback.play("page", self)


## The next panel on the shelf that is not finished; after the last one, the shelf itself.
func on_next() -> void:
	if sheets.is_open():
		return
	var key: String = Shelf.key_of(0, 0) if Shelf.is_daily(data["at"]) else Shelf.after(data["at"])
	while key != "" and Save.state_of(data, key) == "done":
		key = Shelf.after(key)
	if key == "":
		on_shelf()
	else:
		open_panel(key)


func start_over() -> void:
	_turn += 1
	sheets.close()
	_forget_hint()
	status = ""
	if bench.start_over():
		status = "Started over. Undo brings it back."
		view.settle()
		view.values = bench.values
		view.polish(bench.polished(), false)
		_keep()
	refresh()


static func today_key() -> String:
	var d := Time.get_date_dict_from_system()
	return "day-%04d-%02d-%02d" % [d["year"], d["month"], d["day"]]


# --- settings ---

func set_still(on: bool) -> void:
	data["still"] = on
	motion.reduced_motion = on or instant
	view.still = on or instant
	if on:
		view.settle()
	_keep()


func set_language(lang: String) -> void:
	data["lang"] = lang
	_keep()
	status = ""
	rebuild()
	sheets.settings()


func copy_backup() -> void:
	clipboard_set.call(Save.text_of(data))
	settings_note = I18n.t("Backup copied.")
	sheets.settings()


func restore_backup() -> void:
	var read := Save.parse(String(clipboard_get.call()))
	if read.is_empty():
		settings_note = I18n.t("That is not a Region Digits backup.")
	else:
		_keep()
		data = Save.merge(data, read)
		bench = null
		settings_note = I18n.t("Restored.")
		status = ""
		rebuild()
		_keep()
	sheets.settings()


func _keep() -> void:
	if bench != null and (bench.begun() or data["panels"].has(data["at"])):
		Save.store(data, data["at"], bench.saved())
	if not Save.write(save_path, data):
		push_warning("The panels could not be saved.")


## Puts the screen in a known state for captures; see qa_stage.gd.
func qa_mode(mode: String) -> void:
	QaStage.run(self, mode)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or sheets == null or sheets.is_open():
		return
	if key.keycode >= KEY_1 and key.keycode <= KEY_5:
		on_digit(key.keycode - KEY_0)
	elif key.keycode == KEY_BACKSPACE or key.keycode == KEY_DELETE:
		on_erase()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			# Android 16 reports one press of Back twice within a frame.
			var now := Engine.get_process_frames()
			var again := now - _back_frame <= 1
			_back_frame = now
			if again or sheets == null:
				return
			if sheets.is_open():
				sheets.close()
			else:
				_keep()
				quit_app.call()
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST:
			if bench != null:
				_keep()
				if what == NOTIFICATION_APPLICATION_PAUSED and Nudges.available():
					nudges.offer(data, ReviewBridge.local_day_ordinal() + 2)
