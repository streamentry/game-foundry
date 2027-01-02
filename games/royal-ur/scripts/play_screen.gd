extends Control
## The play screen: a header (Home, the dice code, "?"), the board, and the tray below it with
## one status line (with Hint beside it while a piece is to be chosen), the chance of being hit,
## the four dice with their total, and one button for Throw, Move or, after a win, "See the
## result". No rules are written here.

signal home_pressed
signal help_pressed
## The meaning of the tray's buttons changed: presses wait a moment (a double tap must not
## act), longer when it was the person's own touch.
signal shifted(own: bool)
## "See the result" on a finished game.
signal summary_pressed
signal coach_done(skipped: bool)
signal hinted
## A button got a new look: the display settings (larger text, high contrast) apply to it again.
signal restyled(control: Control)

const Flow = preload("res://scripts/flow.gd")
const Board = preload("res://scripts/board.gd")
const DiceView = preload("res://scripts/dice_view.gd")
const Art = preload("res://scripts/art.gd")
const P = preload("res://scripts/palette.gd")
const Ui = preload("res://scripts/ui.gd")
const Words = preload("res://scripts/words.gd")
const I18n = preload("res://scripts/i18n.gd")
const Rules = preload("res://scripts/rules.gd")
const Dice = preload("res://scripts/dice.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const Coach = preload("res://scripts/coach.gd")

var flow: Flow
var board: Board
var home_btn: Button
var help_btn: Button
var title: Label
var code_line: Label
var status: Label
var status_box: PanelContainer
var skip_btn: Button
var hit_row: BoxContainer
var hit_label: Label
var hit_dots: Control
var who: Control
var dice: DiceView
var total: Label
var action: Button
var hint_btn: Button
var dice_row: HBoxContainer
var value_row: HBoxContainer
var value_buttons: Array[Button] = []

var _column: VBoxContainer
var _shown_throw := -1
var _who_side := 0
var _hit := 0
var _note := ""
var _meaning := ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_column = VBoxContainer.new()
	_column.add_theme_constant_override("separation", 6)
	add_child(_column)
	_build_header()
	board = Board.new()
	board.name = "Board"
	# The board and the dice keep their left and right in every language.
	board.layout_direction = Control.LAYOUT_DIRECTION_LTR
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.custom_minimum_size = Vector2(0, 8.0 * 44.0 + 6.0)
	_column.add_child(board)
	board.tapped.connect(_on_cell)
	_build_tray()
	resized.connect(_fit_column)
	_fit_column()
	flow.changed.connect(render)
	flow.thrown.connect(_on_thrown)
	flow.moved.connect(_on_moved)


## A centred column no wider than a large phone. It is anchored, so that it returns to this
## size when a wrapped line has needed more height for a moment.
func _fit_column() -> void:
	var half := minf(size.x - 16.0, 520.0) / 2.0
	_column.anchor_left = 0.5
	_column.anchor_right = 0.5
	_column.anchor_top = 0.0
	_column.anchor_bottom = 1.0
	_column.offset_left = -half
	_column.offset_right = half
	_column.offset_top = 4.0
	_column.offset_bottom = -4.0
	# What fits beside what depends on the width.
	if _meaning != "":
		render.call_deferred()


## The width of the column, and of what the tray holds, from the window: not from the controls,
## which may not be laid out yet.
func _column_width() -> float:
	return minf(size.x - 16.0, 520.0)


func _tray_width() -> float:
	return _column_width() - 22.0


func _build_header() -> void:
	var head := Ui.row(_column, 8)
	head.name = "Header"
	head.custom_minimum_size.y = 48.0
	home_btn = Ui.glyph_button(head, "home", I18n.t("Menu"))
	home_btn.name = "HomeButton"
	home_btn.pressed.connect(func() -> void: home_pressed.emit())
	var names := Ui.column(head, 0)
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	title = Ui.title(names, I18n.k("Royal Game of Ur"), 19, HORIZONTAL_ALIGNMENT_CENTER)
	code_line = Ui.text(names, "", 16, P.SHELL_SOFT, false, HORIZONTAL_ALIGNMENT_CENTER)
	code_line.name = "CodeLine"
	code_line.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	help_btn = Button.new()
	help_btn.name = "HelpButton"
	help_btn.text = "?"
	help_btn.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	help_btn.accessibility_name = I18n.t("Help")
	help_btn.custom_minimum_size = Vector2(Ui.TOUCH, Ui.TOUCH)
	help_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var round_box := Look.box(P.PANEL, 24, P.SHELL_SOFT, 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(4, 0, 4, 2))
	Look.dress(help_btn, {"normal": round_box, "hover": round_box, "pressed": round_box,
		"focus": Look.focus_ring(P.GOLD, 24), "ink": P.SHELL}, P.title_font(), 24)
	help_btn.pressed.connect(func() -> void: help_pressed.emit())
	head.add_child(help_btn)


func _build_tray() -> void:
	var tray := PanelContainer.new()
	tray.name = "Tray"
	tray.add_theme_stylebox_override("panel", Look.box(P.SHEET, 18, P.PANEL_EDGE, 1, Color(0, 0, 0, 0.4), 6, Vector2(0, 2), Vector4(10, 2, 10, 4)))
	tray.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_column.add_child(tray)
	var col := Ui.column(tray, 2)

	# The status line and, once a piece is chosen, the chance of being hit share this space, so
	# that the board above does not jump.
	var message := Ui.column(col, 0)
	message.name = "Message"
	message.custom_minimum_size.y = 58.0
	status_box = PanelContainer.new()
	status_box.name = "StatusBox"
	status_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	message.add_child(status_box)
	var line := Ui.row(status_box, 6)
	status = Ui.text(line, "", 19, P.SHELL, false, HORIZONTAL_ALIGNMENT_CENTER)
	status.name = "Status"
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	status.accessibility_live = AccessibilityServer.LIVE_POLITE
	skip_btn = Ui.button(line, I18n.k("Skip"), "plain", 16)
	skip_btn.name = "SkipButton"
	skip_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	skip_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	skip_btn.autowrap_mode = TextServer.AUTOWRAP_OFF
	skip_btn.pressed.connect(func() -> void: coach_done.emit(true))
	# Hint stands by the words, never where Throw or Move were a moment before.
	hint_btn = Ui.button(line, I18n.k("Hint"), "lapis", 17)
	hint_btn.name = "HintButton"
	hint_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	hint_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hint_btn.autowrap_mode = TextServer.AUTOWRAP_OFF
	hint_btn.visible = false
	hint_btn.pressed.connect(_on_hint)

	hit_row = BoxContainer.new()
	var hit := hit_row
	hit.name = "HitRow"
	hit.add_theme_constant_override("separation", 8)
	hit.alignment = BoxContainer.ALIGNMENT_CENTER
	message.add_child(hit)
	hit_label = Ui.text(hit, "", 17, P.SHELL, true)
	hit_label.name = "HitLabel"
	hit_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	hit_label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	hit_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	hit_dots = Control.new()
	hit_dots.name = "HitDots"
	hit_dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hit_dots.custom_minimum_size = Vector2(150, 14)
	hit_dots.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hit_dots.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	# The filled dots start where the line is read from.
	hit_dots.draw.connect(func() -> void: Art.sixteen(hit_dots, Rect2(Vector2.ZERO, hit_dots.size), _hit, hit_dots.is_layout_rtl()))
	hit.add_child(hit_dots)

	# A container, so that the row is as tall as its tallest part (the numeral, with Larger text).
	var slot := MarginContainer.new()
	slot.name = "Slot"
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.custom_minimum_size.y = 60.0
	col.add_child(slot)

	dice_row = HBoxContainer.new()
	dice_row.layout_direction = Control.LAYOUT_DIRECTION_LTR
	dice_row.add_theme_constant_override("separation", 8)
	slot.add_child(dice_row)
	who = Control.new()
	who.name = "WhoThrew"
	who.mouse_filter = Control.MOUSE_FILTER_IGNORE
	who.custom_minimum_size = Vector2(24, 24)
	who.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	who.draw.connect(func() -> void:
		if _shown_throw >= 0:
			Art.piece(who, who.size / 2.0, 11.0, _who_side))
	dice_row.add_child(who)
	dice = DiceView.new()
	dice.name = "Dice"
	dice.custom_minimum_size = Vector2(142, 46)
	dice.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dice_row.add_child(dice)
	total = Ui.text(dice_row, "", 38, P.SHELL, true, HORIZONTAL_ALIGNMENT_CENTER)
	total.name = "Total"
	total.add_theme_font_override("font", P.number_font())
	total.autowrap_mode = TextServer.AUTOWRAP_OFF
	total.custom_minimum_size.x = 38.0
	total.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	total.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	total.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	action = Ui.button(dice_row, "", "primary", 22)
	action.name = "ActionButton"
	action.custom_minimum_size = Vector2(96, 56)
	action.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	action.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	action.pressed.connect(_on_action)

	value_row = HBoxContainer.new()
	value_row.layout_direction = Control.LAYOUT_DIRECTION_LTR
	value_row.name = "ValueRow"
	value_row.add_theme_constant_override("separation", 6)
	slot.add_child(value_row)
	for value in 5:
		var b := Ui.button(value_row, str(value), "primary", 28)
		b.name = "Value%d" % value
		b.add_theme_font_override("font", P.number_font())
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		b.custom_minimum_size = Vector2(52, 56)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.pressed.connect(_on_value.bind(value))
		value_buttons.append(b)


# --- showing the state ----------------------------------------------------------------------

func render() -> void:
	if not flow.has_game():
		return
	var state := flow.state()
	var phase := flow.phase()
	var level := flow.level()
	var turn := flow.turn()
	var can: Array = flow.movable() if phase == "choose" else []
	var target := flow.target_of(flow.chosen) if flow.chosen >= 0 else -1
	board.trail = flow.trail()
	board.show_state(state["pieces"], turn, can, flow.chosen, target, bool(state["options"]["safe_middle"]), level)

	var game: Dictionary = flow.data["game"]
	if not flow.uses_coins(0) or not flow.uses_coins(1):
		code_line.text = I18n.t("Dice code %s") % str(game["code"])
	else:
		code_line.text = I18n.t("Your own coins")

	# A long name of the game is set a little smaller rather than broken in two.
	Ui.fit_text(title, title.atr(title.text), 19, 16, _column_width() - 2.0 * Ui.TOUCH - 18.0)

	_show_dice(state)
	_show_status(phase, level, turn, target)
	_show_hit(phase, target)
	_show_buttons(phase)
	_fit_status()
	var meaning := "%s:%d:%d:%d" % [phase, flow.chosen, turn, int(state["throw_index"])]
	if meaning != _meaning:
		_meaning = meaning
		_note = ""
		_show_status(phase, level, turn, target)
		_fit_status()
		shifted.emit(flow.by_person)


## The four dice show the last throw of the game, whoever made it.
func _show_dice(state: Dictionary) -> void:
	var history: Array = state["history"]
	var index := history.size() - 1
	if index < 0:
		_shown_throw = -1
		dice.clear()
		total.text = ""
		who.queue_redraw()
		return
	var entry: Dictionary = history[index]
	var value := int(entry["throw"])
	if index != _shown_throw or dice.faces.is_empty():
		_shown_throw = index
		_who_side = int(entry["side"])
		dice.show_faces(faces_of(index, _who_side, value), false)
	total.text = str(value)
	who.queue_redraw()


## Which dice show a white point for throw number `index`: the app's own faces for an app
## throw, and for coins thrown by hand just as many points as were tapped.
func faces_of(index: int, side: int, value: int) -> Array:
	if not flow.uses_coins(side):
		var app := Dice.faces(int(flow.data["game"]["seed"]), index)
		if app.count(true) == value:
			return app
	var out: Array = [false, false, false, false]
	for i in value:
		out[(i + index) % 4] = true
	return out


func _show_status(phase: String, level: int, turn: int, target: int) -> void:
	var parts := PackedStringArray()
	var said := flow.news_line()
	if said != "" and flow.chosen < 0:
		parts.append(said)
	var coached := Coach.active(flow)
	if coached:
		parts = PackedStringArray([Coach.line(flow)])
	match phase:
		"over":
			parts.append(win_line(flow.winner(), level))
		"throw":
			if not coached:
				parts.append(Words.your_throw(turn, level))
		"value":
			if coached:
				pass
			elif level >= 0 and turn == 1:
				parts.append(I18n.t("Throw four coins for the computer and tap the heads."))
			elif level >= 0:
				parts.append(I18n.t("Throw four coins and tap how many show heads."))
			else:
				parts.append(I18n.t("%s: tap how many coins show heads.") % Words.side_name(turn, level))
		"choose":
			if not coached and flow.chosen < 0:
				parts.append(Words.threw(turn, level, flow.pending_throw()))
				parts.append(I18n.t("Choose a piece."))
			elif not coached and Rules.is_rosette(target):
				parts.append(I18n.t("Rosette: you throw again.") if Words.is_you(turn, level) else I18n.t("Rosette: %s throws again.") % Words.side_name(turn, level))
			elif not coached:
				parts.append(I18n.t("Tap again to move."))
		"wait":
			if flow.pending_throw() >= 0:
				parts.append(Words.threw(turn, level, flow.pending_throw()))
			elif parts.is_empty():
				parts.append(I18n.t("%s is throwing.") % Words.side_name(turn, level))
	status.text = _note if _note != "" else Words.join(parts)
	skip_btn.visible = coached
	hint_btn.visible = not coached and phase == "choose" and flow.chosen < 0
	if hint_btn.visible:
		Ui.fit_text(hint_btn, hint_btn.atr(hint_btn.text), 17, 16, _tray_width() * 0.34)
	status_box.add_theme_stylebox_override("panel", Look.box(P.PANEL if coached else Color(0, 0, 0, 0), 12,
		P.GOLD if coached else Color(0, 0, 0, 0), 2 if coached else 0, Color(0, 0, 0, 0), 0, Vector2.ZERO,
		Vector4(8, 2, 6, 2) if coached else Vector4(8, 0, 6, 0)))


## "You win." or "Computer wins." or, with two people, "Ivory wins."
static func win_line(side: int, level: int) -> String:
	if Words.is_you(side, level):
		return I18n.t("You win!")
	return I18n.t("%s wins.") % Words.side_name(side, level)


func _show_hit(phase: String, target: int) -> void:
	var text := ""
	var dots := false
	if phase == "choose" and flow.chosen >= 0:
		if target == Rules.OFF:
			text = I18n.t("This piece leaves the board.")
		# On a rosette the person throws again first, so a chance for the next throw misleads.
		elif not Rules.is_rosette(target) and bool(flow.data["settings"].get("hit_chance", true)):
			_hit = maxi(0, flow.chosen_risk())
			text = I18n.t("Hit next: %d in 16") % _hit
			dots = true
	hit_label.text = text
	hit_row.visible = text != ""
	hit_dots.visible = dots
	# The dots sit beside the words where both fit, and under them where a language is longer.
	var room := _tray_width() - (hit_dots.custom_minimum_size.x + 8.0 if dots else 0.0)
	var under := Ui.fit_text(hit_label, text, 17, 16, room) > room
	hit_row.vertical = under
	hit_row.add_theme_constant_override("separation", 0 if under else 8)
	hit_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if under else TextServer.AUTOWRAP_OFF
	hit_label.size_flags_horizontal = Control.SIZE_FILL if under else Control.SIZE_SHRINK_CENTER
	hit_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hit_dots.queue_redraw()


func _show_buttons(phase: String) -> void:
	var entry := phase == "value"
	value_row.visible = entry
	dice_row.visible = not entry
	var label := ""
	match phase:
		"throw":
			label = I18n.t("Throw")
		"choose":
			if flow.chosen >= 0:
				label = I18n.t("Move")
		"over":
			# After a win this button only shows the result: it never starts a game.
			label = I18n.t("See the result")
	action.text = label
	action.disabled = label == ""
	action.modulate.a = 0.0 if label == "" else 1.0
	action.mouse_filter = Control.MOUSE_FILTER_IGNORE if label == "" else Control.MOUSE_FILTER_STOP
	_fit_row()


## Shares the tray's last row between the dice and the button, whose word is much longer in
## some languages: the word is set smaller, and the dice closer, before anything breaks.
func _fit_row() -> void:
	const PADDING := 22.0
	var width := _tray_width()
	var others := who.custom_minimum_size.x + total.custom_minimum_size.x + 3.0 * 8.0
	var least := 4.0 * 27.0
	var need := Ui.fit_text(action, action.atr(action.text), 22, 16, width - others - least - PADDING)
	dice.custom_minimum_size.x = clampf(width - others - maxf(96.0, need + PADDING), least, 142.0)


## The status line is set a little smaller (never under 16 px) when its words, in a long
## language or with Larger text, would otherwise push the tray down past the screen.
func _fit_status() -> void:
	var grow := Display.LARGE_SCALE if Display.large_text else 1.0
	var width := _tray_width() - 18.0
	for b: Button in [skip_btn, hint_btn]:
		if b.visible:
			width -= b.get_combined_minimum_size().x + 6.0
	# What is left for the words once the header, the smallest board and the dice have theirs.
	var header := maxf(48.0, (_column.get_child(0) as Control).size.y)
	var slot := maxf(60.0, dice_row.get_combined_minimum_size().y)
	var room := size.y - 8.0 - header - board.custom_minimum_size.y - 12.0 - slot - 14.0
	if hit_row.visible:
		var tall := hit_label.get_theme_font("font").get_height(hit_label.get_theme_font_size("font_size"))
		room -= tall + (hit_dots.custom_minimum_size.y if hit_row.vertical and hit_dots.visible else 0.0) + 2.0
	var font := status.get_theme_font("font")
	var px := 19
	while px > 16:
		var high := font.get_multiline_string_size(status.text, HORIZONTAL_ALIGNMENT_CENTER, width, roundi(px * grow)).y
		if high + 6.0 <= room:
			break
		px -= 1
	status.set_meta(&"_display_px", px)
	status.add_theme_font_size_override("font_size", roundi(px * grow))


## A short line in place of the status until the turn moves on.
func say(line: String) -> void:
	_note = line
	status.text = line
	_fit_status()


# --- the person's touches --------------------------------------------------------------------

func _on_action() -> void:
	match flow.phase():
		"throw":
			flow.throw_app()
		"choose":
			flow.confirm()
		"over":
			summary_pressed.emit()


func _on_hint() -> void:
	var h := flow.hint()
	if not h.is_empty():
		Feedback.play("chime", self)
		say(I18n.t("Hint: this piece. Why? is under the ? button."))
		hinted.emit()


func _on_value(value: int) -> void:
	flow.throw_coins(value)


func _on_cell(side: int, pos: int) -> void:
	if flow.phase() != "choose":
		return
	var turn := flow.turn()
	var mine := side == turn or side == -1
	if not mine:
		flow.unchoose()
		return
	if flow.chosen >= 0 and (pos == flow.chosen or pos == flow.target_of(flow.chosen)):
		flow.confirm()
		return
	var can := flow.movable()
	if pos != Rules.OFF and can.has(pos):
		Feedback.play("tap", self)
		flow.choose(pos)
		return
	flow.unchoose()
	if pos != Rules.OFF and Rules.count_at(flow.state(), turn, pos) > 0:
		Feedback.play("error", self)
		say(I18n.t("That piece cannot move %d.") % flow.pending_throw())


# --- what happened ----------------------------------------------------------------------------

func _on_thrown(side: int, value: int, _events: Array) -> void:
	var index: int = (flow.state()["history"] as Array).size() - 1
	_shown_throw = index
	_who_side = side
	dice.show_faces(faces_of(index, side, value), not _still())
	Feedback.play("place" if value > 0 else "error", self)


func _on_moved(side: int, from: int, to: int, events: Array) -> void:
	var captured := -1
	var rosette := false
	for e: Dictionary in events:
		if str(e.get("type")) == "capture":
			captured = int(e.get("victim", -1))
		elif str(e.get("type")) == "rosette":
			rosette = true
	board.settle()
	if not _still():
		board.fly(side, from, to, captured)
	if rosette:
		board.open_rosette(side, to, not _still())
	Feedback.play("chime" if rosette or captured >= 0 or to == Rules.OFF else "place", self)
	var person := not (flow.level() >= 0 and side == 1)
	if person and int(flow.data["settings"].get("coach", 0)) == 0:
		coach_done.emit(false)


func _still() -> bool:
	return bool(flow.data["settings"].get("reduce_motion", false))
