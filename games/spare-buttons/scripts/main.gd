extends Control
## Spare Buttons: the table and what the player does at it. The rules are tray.gd, a turn on the
## saved game play.gd, the file save.gd, the hint hint.gd; board_view.gd draws the tray and
## sheets.gd what lies over it. See ../DESIGN.md.

const Tray = preload("res://scripts/tray.gd")
const Play = preload("res://scripts/play.gd")
const Save = preload("res://scripts/save.gd")
const Hint = preload("res://scripts/hint.gd")
const Palette = preload("res://scripts/palette.gd")
const ButtonArt = preload("res://scripts/button_art.gd")
const BoardView = preload("res://scripts/board_view.gd")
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
const GAP := 6
const MARGIN := 8
const MIN_SQUARE := 44.0
const CARD_WIDTH := 142.0
const IDLE_BEFORE_ASKING := 2.5
const TITLE_FONT := "res://fonts/Fraunces-Variable.ttf"
const TEXT_FONT := "res://fonts/AtkinsonHyperlegible-Regular.ttf"
const BOLD_FONT := "res://fonts/AtkinsonHyperlegible-Bold.ttf"

var data: Dictionary = {}
var save_path := Save.PATH
var picked := -1
var reach := PackedInt32Array()
var hint := {}
var why := ""  # the reason for the last hint, for the rules sheet
var status := ""  # the one line that changes with play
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
var _turns := 0  # counts actions, so a delayed request knows the player has gone on

var frame: MarginContainer
var sheets: Sheets
var board: BoardView
var title_label: Label
var help_button: Button
var card_meter: Control
var score_label: Label
var best_label: Label
var next_label: Label
var next_art: Control
var status_label: Label
var back_button: Button
var hint_button: Button
var new_button: Button


func _ready() -> void:
	quit_app = get_tree().quit
	set_anchors_preset(Control.PRESET_FULL_RECT)
	data = Save.load_from(save_path)
	if data["damaged"]:
		status = "The saved tray could not be read. Here is a new one."
		data["damaged"] = false
	review.load_state()
	Display.watch(self)
	Feedback.load_settings()
	get_tree().quit_on_go_back = false
	var t := Telemetry.instance()
	if t:
		t.allow_events(["puzzle_start", "puzzle_complete", "level_complete", "hint_used"])
	rebuild()


## Builds the whole screen again: at the start and when the language changes.
func rebuild() -> void:
	I18n.apply(String(data["lang"]))
	_load_fonts()
	motion.reduced_motion = data["still"] or instant
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var cloth := ColorRect.new()
	cloth.color = Palette.CLOTH
	cloth.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(cloth)
	frame = MarginContainer.new()
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		frame.add_theme_constant_override("margin_" + side, MARGIN)
	add_child(frame)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", GAP)
	frame.add_child(column)
	_build_header(column)
	_build_card(column)
	board = BoardView.new()
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.still = data["still"] or instant
	board.square_pressed.connect(on_square)
	column.add_child(board)
	status_label = label("", f_ui, 17, Palette.CHALK)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status_label.custom_minimum_size.y = 46
	status_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	column.add_child(status_label)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", GAP)
	column.add_child(bar)
	back_button = key_button("Take back", false)
	hint_button = key_button("Hint", false)
	new_button = key_button("New tray", false)
	back_button.pressed.connect(on_take_back)
	hint_button.pressed.connect(on_hint)
	new_button.pressed.connect(on_new)
	for b in [back_button, hint_button, new_button]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.add_child(b)
	for b in [back_button, hint_button, new_button]:
		b.custom_minimum_size.x = _longest_word(b) + 14.0
	sheets = Sheets.new(self)
	sheets.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(sheets)
	SafeArea.attach(frame)
	SafeArea.attach(sheets)
	board.build(int(data["tray"]["size"]))
	picked = -1
	reach = PackedInt32Array()
	hint = {}
	refresh()
	Display.apply(self)


func _load_fonts() -> void:
	f_title = Look.font(TITLE_FONT, 600, {"opsz": 48})
	f_ui = Look.font(TEXT_FONT)
	f_bold = Look.font(BOLD_FONT, 700)
	# A language this device cannot draw falls back to English rather than to empty boxes.
	if not I18n.attach_fallbacks([f_ui, f_bold, f_title]):
		I18n.apply("en")


## The name, the two numbers and the way to the rules.
func _build_header(column: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	column.add_child(row)
	title_label = label("Spare Buttons", f_title, 21, Palette.CHALK)
	title_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	title_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(title_label)
	var scores := VBoxContainer.new()
	scores.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scores.alignment = BoxContainer.ALIGNMENT_CENTER
	scores.add_theme_constant_override("separation", 0)
	row.add_child(scores)
	score_label = label("", f_bold, 22, Palette.CHALK)
	best_label = label("", f_ui, 16, Palette.CHALK_SOFT)
	for l in [score_label, best_label]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		scores.add_child(l)
	help_button = key_button("?", false)
	help_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	help_button.custom_minimum_size = Vector2(48, 48)
	help_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	help_button.add_theme_font_size_override("font_size", 22)
	help_button.accessibility_name = I18n.t("Help")
	help_button.pressed.connect(on_help)
	row.add_child(help_button)


## The card being filled, and the buttons that come next.
func _build_card(column: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	column.add_child(row)
	card_meter = Control.new()
	card_meter.custom_minimum_size = Vector2(CARD_WIDTH, 44)
	card_meter.draw.connect(_draw_card)
	row.add_child(card_meter)
	next_label = label("Next", f_ui, 16, Palette.CHALK_SOFT)
	next_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	next_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	next_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	next_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	next_label.clip_text = true
	next_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(next_label)
	next_art = Control.new()
	next_art.custom_minimum_size = Vector2(112, 44)
	next_art.draw.connect(func() -> void:
		var coming: Array = data["tray"]["next"]
		for i in coming.size():
			ButtonArt.draw(next_art, int(coming[i][0]), Vector2(20 + i * 36, next_art.size.y / 2.0), 14.5))
	row.add_child(next_art)


## How many places of the card in hand are filled: 20 when one has just been completed.
static func _on_card(sewn: int) -> int:
	return 0 if sewn == 0 else (sewn - 1) % Tray.CARD + 1


## The card the sewn buttons go onto: twenty places, filled as they are earned.
func _draw_card() -> void:
	var on_card := _on_card(int(data["tray"]["sewn"]))
	var rect := Rect2(0, 2, CARD_WIDTH, card_meter.size.y - 4)
	card_meter.draw_style_box(Look.box(Palette.LINEN, 8, Palette.BRASS, 2), rect)
	for i in Tray.CARD:
		var at := Vector2(12 + (i % 10) * 12.9, rect.position.y + rect.size.y * (0.31 if i < 10 else 0.69))
		if i < on_card:
			# A cross-stitch, whatever kind was sewn.
			for d in [Vector2(3.8, 3.8), Vector2(3.8, -3.8)]:
				card_meter.draw_line(at - d, at + d, Palette.THREAD, 2.2, true)
		else:
			card_meter.draw_circle(at, 2.3, Color(Palette.INK, 0.45), true, -1.0, true)


func _longest_word(b: Button) -> float:
	# Chinese, Japanese and Thai may break between any letters.
	var locale := TranslationServer.get_locale()
	if locale.begins_with("zh") or locale.begins_with("ja") or locale.begins_with("th"):
		return 48.0
	var font := b.get_theme_font("font")
	var px := b.get_theme_font_size("font_size")
	var widest := 48.0
	for word in I18n.t(b.text).split(" ", false):
		widest = maxf(widest, font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
	return ceilf(widest)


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
	b.add_theme_font_size_override("font_size", 17)
	var fill := Palette.BRASS if main else Palette.LINEN
	var pad := Vector4(6, 6, 6, 6)
	b.add_theme_stylebox_override("normal", Look.box(fill, 10, Palette.INK, 1, Color(0, 0, 0, 0.25), 3, Vector2(0, 2), pad))
	b.add_theme_stylebox_override("hover", Look.box(fill.lightened(0.15), 10, Palette.INK, 1, Color(0, 0, 0, 0.25), 3, Vector2(0, 2), pad))
	b.add_theme_stylebox_override("pressed", Look.box(fill.darkened(0.12), 10, Palette.INK, 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad))
	b.add_theme_stylebox_override("disabled", Look.box(Color(fill, 0.45), 10, Palette.INK, 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad))
	b.add_theme_stylebox_override("focus", Look.box(Color(0, 0, 0, 0), 10, Palette.THREAD, 3, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad))
	for item in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(item, Palette.INK)
	b.add_theme_color_override("font_disabled_color", Color(Palette.INK, 0.55))
	return b


# --- what is on screen ---

func refresh() -> void:
	var tray: Dictionary = data["tray"]
	if board.side != int(tray["size"]):
		board.build(int(tray["size"]))
	var coming := {}
	for entry in tray["next"]:
		coming[int(entry[1])] = int(entry[0])
	for i in board.squares.size():
		var kind := int(tray["board"][i])
		var hinted := 0
		var ghost := Tray.EMPTY
		if not hint.is_empty():
			if i == hint["from"]:
				hinted = 1
			elif i == hint["to"]:
				hinted = 2
				ghost = int(tray["board"][hint["from"]])
		var can: bool = reach.has(i)
		var mark: int = coming.get(i, Tray.EMPTY) if kind == Tray.EMPTY else Tray.EMPTY
		board.squares[i].show_state(kind, mark, can, i == picked, hinted, ghost)
		board.squares[i].accessibility_name = _spoken_square(i, kind, mark, can)
	# The score is the large figure on its own: the word would not fit beside the name in every
	# language with Larger text on. It is still said aloud.
	score_label.text = str(int(tray["score"]))
	score_label.accessibility_name = I18n.t("Score %d") % int(tray["score"])
	var best: Dictionary = data["best"][str(int(tray["size"]))]
	# The best score earned without a take-back; the other is on the new tray sheet.
	best_label.text = I18n.t("Best %d") % int(best["own"])
	best_label.accessibility_name = best_label.text + ", " + I18n.t("Best with take-backs %d") % int(best["helped"])
	var done := int(tray["sewn"])
	card_meter.accessibility_name = I18n.t("Card %d: %d of 20 buttons") % [maxi(done - 1, 0) / Tray.CARD + 1, _on_card(done)]
	var names: Array = tray["next"].map(func(e: Array) -> String: return I18n.t(Palette.NAMES[int(e[0])]))
	next_art.accessibility_name = ", ".join(PackedStringArray(names))
	back_button.disabled = data["back"].is_empty()
	hint_button.disabled = tray["over"]
	status_label.text = I18n.t(status) if status != "" else _standing_line()
	card_meter.queue_redraw()
	next_art.queue_redraw()


## What the line says when nothing has just happened: the next thing to do.
func _standing_line() -> String:
	var tray: Dictionary = data["tray"]
	if tray["over"]:
		return I18n.t("The tray is full.")
	if picked >= 0:
		return I18n.t("Now tap a square with a dot.")
	if int(data["moves_ever"]) < 6:
		return I18n.t("Tap a button. Five of a kind in a line are sewn on.")
	return I18n.t("Your move.")


func _spoken_square(i: int, kind: int, mark: int, can: bool) -> String:
	var n := int(data["tray"]["size"])
	var what := I18n.t("empty")
	if kind != Tray.EMPTY:
		what = I18n.t(Palette.NAMES[kind])
	elif mark != Tray.EMPTY:
		what = I18n.t("chalk mark, %s") % I18n.t(Palette.NAMES[mark])
	var out := I18n.t("Row %d, column %d: %s") % [i / n + 1, i % n + 1, what]
	if can:
		out += ", " + I18n.t("can move here")
	if i == picked:
		out += ", " + I18n.t("picked up")
	return out


# --- what the player does ---

func on_square(i: int) -> void:
	if sheets.is_open():
		return
	# The last button is still settling: the end sheet follows by itself.
	if data["tray"]["over"] and board.busy():
		return
	board.finish()
	_turns += 1
	var tray: Dictionary = data["tray"]
	if tray["over"]:
		sheets.over()
		return
	# A hint stays while the player follows it.
	if not hint.is_empty() and i != hint["from"] and i != hint["to"]:
		hint = {}
	status = ""
	if int(tray["board"][i]) != Tray.EMPTY:
		if picked == i:
			picked = -1
			reach = PackedInt32Array()
		else:
			picked = i
			reach = Tray.reachable(tray, i)
			if reach.is_empty():
				status = "This button is walled in."
				motion.shake(board.squares[i])
			else:
				motion.press(board.squares[i])
	elif picked < 0:
		status = "Tap a button first."
		Feedback.play("error", self)
	elif reach.has(i):
		_move(picked, i)
		return
	else:
		status = "No way through to that square."
		motion.shake(board.squares[i])
	refresh()


func _move(from: int, to: int) -> void:
	var tray: Dictionary = data["tray"]
	var seen: Array = tray["board"].duplicate()
	var kind := int(seen[from])
	data["finished"] = maxi(int(data["finished"]), review.completions())  # goes on if the save was lost
	var r := Play.move(data, from, to)
	if not r["ok"]:
		return
	data["moves_ever"] = int(data["moves_ever"]) + 1
	picked = -1
	reach = PackedInt32Array()
	hint = {}
	why = ""
	# What lay where just before any sewing, to know the kinds that leave.
	seen[from] = Tray.EMPTY
	seen[to] = kind
	for e in r["arrived"]:
		seen[e[1]] = e[0]
	var sewn: Array = []
	for cell in r["sewn"]:
		sewn.append([int(seen[cell]), cell])
	_keep()
	if r["card"]:
		status = "A card is full."
	elif r["points"] > 0:
		status = ""
	refresh()
	if r["points"] > 0 and not r["card"]:
		status_label.text = I18n.t("Sewn: %d buttons, %d points.") % [sewn.size(), r["points"]]
	# The card sits on the other side in right-to-left languages.
	board.home = card_meter.get_global_rect().get_center() - board.global_position
	board.play(r["path"], kind, sewn, r["runs"], r["arrived"])
	Feedback.play("chime" if r["points"] > 0 else "place", self)
	var t := Telemetry.instance()
	if r["card"] and t:
		t.track("level_complete", {"level": Tray.cards(int(data["tray"]["sewn"]))})
	if r["ended"] or data["tray"]["over"]:
		if r["ended"] and t:
			t.track("puzzle_complete", {"level": int(data["tray"]["size"])})
		_show_end(r["ended"])
	if r["card"] or r["ended"]:
		review.record_completion(int(data["finished"]))
	# Asked only when a tray has ended, never in the middle of one.
	if r["ended"]:
		_ask_when_idle()


func _show_end(first_time: bool) -> void:
	if not instant and is_inside_tree():
		var turn := _turns
		await get_tree().create_timer(1.1).timeout
		if turn != _turns or not data["tray"]["over"] or sheets.is_open():
			return
	if first_time:
		Feedback.play("solve", self)
	sheets.over()


## The store's own rating sheet, only after a pause with nothing pressed.
func _ask_when_idle() -> void:
	if instant or not is_inside_tree():
		review.maybe_request_review(RELEASE, true)
		return
	var turn := _turns
	await get_tree().create_timer(IDLE_BEFORE_ASKING).timeout
	if turn == _turns and not board.busy():
		review.maybe_request_review(RELEASE, true)


func on_take_back() -> void:
	if sheets.is_open():
		return
	board.finish()
	_turns += 1
	picked = -1
	reach = PackedInt32Array()
	hint = {}
	why = ""
	if Play.take_back(data):
		status = "Taken back."
		Feedback.play("page", self)
		_keep()
	refresh()


func on_hint() -> void:
	if sheets.is_open():
		return
	board.finish()
	_turns += 1
	picked = -1
	reach = PackedInt32Array()
	hint = Hint.find(data["tray"])
	if hint.is_empty():
		status = "Nothing can move."
		refresh()
		return
	match hint["reason"]:
		"line":
			why = I18n.t("This move finishes a line of %d.") % int(hint["count"])
		"build":
			why = I18n.t("This puts %d of one kind in a line with room for more.") % int(hint["count"])
		_:
			why = I18n.t("This keeps the free squares together.")
	status = "Move the stitched button to the stitched square."
	Feedback.play("tap", self)
	var t := Telemetry.instance()
	if t:
		t.track("hint_used", {"level": int(data["tray"]["size"])})
	refresh()


func on_help() -> void:
	if sheets.is_open():
		return
	board.finish()
	_turns += 1
	sheets.help(why)


func on_new() -> void:
	board.finish()
	_turns += 1
	sheets.new_tray(wide_enough(9))


## Whether a tray of `n` squares a side keeps every square at least 44 points here.
func wide_enough(n: int) -> bool:
	var side: float = minf(size.x - 2.0 * MARGIN, board.size.y)
	return floorf(side / n) >= MIN_SQUARE


func start_tray(n: int, daily: bool) -> void:
	if n == 9 and not wide_enough(9):
		return
	var tray: Dictionary
	if daily:
		tray = Tray.fresh_daily(today())
	else:
		tray = Tray.fresh(n, Tray.TRAYS[n], int(Time.get_unix_time_from_system()) ^ Time.get_ticks_usec())
	Play.new_tray(data, tray)
	picked = -1
	reach = PackedInt32Array()
	hint = {}
	why = ""
	status = ""
	if daily:
		status = "Today's tray"
	_keep()
	sheets.close()
	Feedback.play("page", self)
	var t := Telemetry.instance()
	if t:
		t.track("puzzle_start", {"level": n})
	refresh()


static func today() -> String:
	var d := Time.get_date_dict_from_system()
	return "%04d-%02d-%02d" % [d["year"], d["month"], d["day"]]


# --- settings ---

func set_still(on: bool) -> void:
	data["still"] = on
	motion.reduced_motion = on or instant
	board.still = on or instant
	if on:
		board.finish()
	_keep()


func set_language(lang: String) -> void:
	data["lang"] = lang
	_keep()
	why = ""
	status = ""
	rebuild()
	sheets.settings()


func copy_backup() -> void:
	clipboard_set.call(Save.backup(data))
	settings_note = I18n.t("Backup copied.")
	sheets.settings()


func restore_backup() -> void:
	var restored := Save.parse(String(clipboard_get.call()))
	if restored.is_empty():
		settings_note = I18n.t("That is not a Spare Buttons backup.")
		sheets.settings()
		return
	if int(restored["tray"]["size"]) == 9 and not wide_enough(9):
		settings_note = I18n.t("Needs a wider screen, such as a tablet.")
		sheets.settings()
		return
	for side in data["best"]:
		for column in data["best"][side]:
			restored["best"][side][column] = maxi(int(restored["best"][side][column]), int(data["best"][side][column]))
	data = restored
	settings_note = I18n.t("Restored.")
	why = ""
	status = ""
	_keep()
	rebuild()
	sheets.settings()


func _keep() -> void:
	if not Save.write(save_path, data):
		push_warning("The tray could not be saved.")


## Puts the screen in a known state for captures; see qa_stage.gd.
func qa_mode(mode: String) -> void:
	QaStage.run(self, mode)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			var now := Engine.get_process_frames()
			if now - _back_frame <= 1:
				return
			_back_frame = now
			if sheets != null and sheets.is_open():
				sheets.close()
			elif picked >= 0:
				picked = -1
				reach = PackedInt32Array()
				status = ""
				refresh()
			else:
				_keep()
				quit_app.call()
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST:
			if not data.is_empty():
				_keep()
				if what == NOTIFICATION_APPLICATION_PAUSED and Nudges.available():
					nudges.offer(data, ReviewBridge.local_day_ordinal() + 2)
