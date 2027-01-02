extends Control
## What lies over the table: the rules and key, the settings, the choice of a new tray and the end
## of a full one. One sheet at a time. Presses are ignored for a moment after a sheet opens, so that
## a second tap meant for the table cannot choose anything here.

const Palette = preload("res://scripts/palette.gd")
const ButtonArt = preload("res://scripts/button_art.gd")
const Tray = preload("res://scripts/tray.gd")
const I18n = preload("res://scripts/i18n.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Display = preload("res://scripts/kit/display.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")

const GUARD_MS := 400

var app  # the main screen
var kind := ""  # "", "help", "settings", "new", "over"
var column: VBoxContainer
var footer: VBoxContainer  # stays in sight below whatever scrolls
var _panel: PanelContainer
var _scroll: ScrollContainer
var _opened := 0
var _return_to: Control


func _init(owner_screen) -> void:
	app = owner_screen
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	gui_input.connect(_outside)


## A tap beside the panel closes the sheet, except at the end of a tray.
func _outside(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT \
			and kind != "" and kind != "over" and not guarded():
		close()


func is_open() -> bool:
	return kind != ""


func guarded() -> bool:
	return not app.instant and Time.get_ticks_msec() - _opened < GUARD_MS


func close() -> void:
	if kind == "":
		return
	kind = ""
	for c in get_children():
		remove_child(c)
		c.queue_free()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	app.frame.visible = true
	if is_instance_valid(_return_to) and _return_to.is_inside_tree():
		_return_to.grab_focus()


func _open(new_kind: String) -> void:
	var back := _return_to if kind != "" else get_viewport().gui_get_focus_owner()
	close()
	_return_to = back
	kind = new_kind
	_opened = Time.get_ticks_msec()
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.07, 0.12, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	add_child(margin)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", Look.box(Palette.SHEET, 16, Palette.BRASS, 2, Color(0, 0, 0, 0.3), 12, Vector2(0, 4), Vector4(14, 12, 14, 12)))
	_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	margin.add_child(_panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 10)
	_panel.add_child(stack)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	stack.add_child(_scroll)
	footer = VBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	stack.add_child(footer)
	column = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 10)
	_scroll.add_child(column)
	# A drag that starts on a switch or a button must still scroll the sheet.
	column.child_entered_tree.connect(func(node: Node) -> void:
		if node is BaseButton:
			(node as BaseButton).mouse_filter = Control.MOUSE_FILTER_PASS)
	column.minimum_size_changed.connect(_fit)
	footer.minimum_size_changed.connect(_fit)
	_fit.call_deferred()


## As tall as its content, up to the screen; then it scrolls.
func _fit() -> void:
	if kind == "" or not is_instance_valid(column):
		return
	var room: float = size.y - 24.0 - 28.0 - footer.get_combined_minimum_size().y - 10.0
	_scroll.custom_minimum_size.y = minf(column.get_combined_minimum_size().y, room)


func _title(text: String) -> Label:
	var l: Label = app.label(text, app.f_title, 24, Palette.INK)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(l)
	return l


func _line(text: String, size_px: int = 17, color: Color = Palette.INK) -> Label:
	var l: Label = app.label(text, app.f_ui, size_px, color)
	column.add_child(l)
	return l


func _button(text: String, action: Callable, main: bool = false, into: Control = null) -> Button:
	var b: Button = app.key_button(text, main)
	b.pressed.connect(func() -> void:
		if not guarded():
			Feedback.play("tap", self)
			action.call())
	(into if into != null else column).add_child(b)
	return b


func _focus(button: Control) -> void:
	(func() -> void:
		if is_instance_valid(button) and button.is_inside_tree():
			button.grab_focus()).call_deferred()


# --- rules and key ---

func help(why: String) -> void:
	_open("help")
	_title(I18n.t("How to play"))
	if why != "":
		_line(I18n.t("Why that hint?"), 19).add_theme_font_override("font", app.f_bold)
		_line(why)
	_step(0, I18n.t("Tap a button, then a marked square. It slides along free squares only."))
	_step(1, I18n.t("Line up five of one kind, across, down or slanting, and they are sewn onto your card."))
	_step(2, I18n.t("A move that sews nothing brings three more buttons, on the chalk marks."))
	_line(I18n.t("The game ends when no square is free. A card holds 20 buttons."))
	_line(I18n.t("The buttons"), 19).add_theme_font_override("font", app.f_bold)
	var shown: int = Tray.TRAYS[int(app.data["tray"]["size"])]
	for k in shown:
		_key_row(k, I18n.t(Palette.NAMES[k]))
	_picture_row("mark", I18n.t("Chalk mark: a button comes here"))
	_picture_row("dot", I18n.t("Dot: the picked button can go here"))
	_picture_row("stitch", I18n.t("Stitched border: the hint"))
	if why == "":
		_line(I18n.t("Why that hint?"), 19).add_theme_font_override("font", app.f_bold)
		_line(I18n.t("Press Hint on the table, then read why here."))
	var ways := HBoxContainer.new()
	ways.add_theme_constant_override("separation", 8)
	footer.add_child(ways)
	var to_settings := _button(I18n.t("Settings"), func() -> void:
		app.settings_note = ""
		settings(), false, ways)
	var out := _button(I18n.t("Close"), close, true, ways)
	for b in [to_settings, out]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_focus(out)


func _step(which: int, text: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var art := Control.new()
	art.custom_minimum_size = Vector2(86, 40)
	art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	art.draw.connect(func() -> void: _draw_step(art, which))
	row.add_child(art)
	var l: Label = app.label(text, app.f_ui, 17, Palette.INK)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	column.add_child(row)


func _draw_step(art: Control, which: int) -> void:
	var mid := art.size.y / 2.0
	if which == 0:
		ButtonArt.draw(art, 0, Vector2(14, mid), 13)
		for i in 3:
			art.draw_circle(Vector2(36 + i * 11, mid), 2.5, Palette.INK, true, -1.0, true)
		art.draw_arc(Vector2(76, mid), 9, 0, TAU, 24, Palette.THREAD, 2.0, true)
	elif which == 1:
		for i in 5:
			ButtonArt.draw(art, 2, Vector2(9 + i * 17, mid), 8)
		art.draw_line(Vector2(4, mid), Vector2(82, mid), Palette.THREAD, 2.0, true)
	else:
		for i in 3:
			var at := Vector2(14 + i * 29, mid)
			for k in 8:
				art.draw_arc(at, 12, TAU * k / 8.0, TAU * k / 8.0 + TAU / 16.0, 4, Palette.INK, 1.5, true)
			ButtonArt.draw(art, [1, 3, 4][i], at, 7)


func _key_row(k: int, text: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var art := Control.new()
	art.custom_minimum_size = Vector2(34, 32)
	art.draw.connect(func() -> void: ButtonArt.draw(art, k, art.size / 2.0, 13))
	row.add_child(art)
	var l: Label = app.label(text, app.f_ui, 17, Palette.INK)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	column.add_child(row)


func _picture_row(which: String, text: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var art := Control.new()
	art.custom_minimum_size = Vector2(34, 34)
	art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	art.draw.connect(func() -> void:
		var at := art.size / 2.0
		if which == "dot":
			art.draw_circle(at, 5, Palette.INK, true, -1.0, true)
		elif which == "mark":
			for k in 8:
				art.draw_arc(at, 13, TAU * k / 8.0, TAU * k / 8.0 + TAU / 16.0, 4, Palette.INK, 1.5, true)
			ButtonArt.draw(art, 3, at, 7)
		else:
			for side in 4:
				var a := at + Vector2.from_angle(PI / 2.0 * side + PI / 4.0) * 17
				var b := at + Vector2.from_angle(PI / 2.0 * side + 3.0 * PI / 4.0) * 17
				for k in 3:
					art.draw_line(a.lerp(b, (k + 0.15) / 3.0), a.lerp(b, (k + 0.7) / 3.0), Palette.THREAD, 3.0, true))
	row.add_child(art)
	var l: Label = app.label(text, app.f_ui, 16, Palette.INK)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	column.add_child(row)


# --- settings ---

func settings() -> void:
	_open("settings")
	_title(I18n.t("Settings"))
	var still := CheckButton.new()
	still.text = "Reduce motion"
	still.button_pressed = app.data["still"]
	_style_toggle(still)
	still.toggled.connect(app.set_still)
	column.add_child(still)
	# Sound, vibration, larger text and high contrast come after it, and the statistics switch after those.
	Feedback.attach_toggles(self)
	_line(I18n.t("Language"))
	var pick := OptionButton.new()
	pick.custom_minimum_size.y = 44
	pick.add_theme_font_override("font", app.f_ui)
	pick.add_theme_font_size_override("font_size", 17)
	pick.accessibility_name = I18n.t("Language")
	pick.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	pick.add_item(I18n.t("Device language"))
	var chosen := 0
	for i in I18n.LANGS.size():
		pick.add_item(I18n.LANGS[i][1])
		if I18n.LANGS[i][0] == app.data["lang"]:
			chosen = i + 1
	pick.select(chosen)
	pick.item_selected.connect(func(i: int) -> void:
		app.set_language("" if i == 0 else String(I18n.LANGS[i - 1][0])))
	var face := Look.box(Palette.LINEN, 10, Palette.INK, 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(12, 6, 12, 6))
	for state in ["normal", "hover", "pressed"]:
		pick.add_theme_stylebox_override(state, face)
	pick.add_theme_stylebox_override("focus", Look.box(Color(0, 0, 0, 0), 10, Palette.THREAD, 3))
	for item in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		pick.add_theme_color_override(item, Palette.INK)
	for item in ["arrow_normal", "arrow_hover", "arrow_pressed"]:
		pick.add_theme_color_override(item, Palette.INK)
	pick.add_theme_constant_override("modulate_arrow", 1)
	pick.get_popup().add_theme_font_override("font", app.f_ui)
	column.add_child(pick)
	_button(I18n.t("Copy a backup"), app.copy_backup)
	_button(I18n.t("Restore from the clipboard"), app.restore_backup)
	_line("Fraunces, Atkinson Hyperlegible, Source Sans 3, Noto Sans: SIL Open Font License.", 13, Palette.SHEET_SOFT).auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	if app.settings_note != "":
		var note: Label = app.label(app.settings_note, app.f_bold, 16, Palette.INK)
		note.name = "Note"
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		footer.add_child(note)
	_focus(_button(I18n.t("Close"), close, true, footer))


func _style_toggle(t: CheckButton) -> void:
	t.custom_minimum_size.y = 44
	t.add_theme_font_override("font", app.f_ui)
	t.add_theme_font_size_override("font_size", 17)
	for item in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color", "font_focus_color"]:
		t.add_theme_color_override(item, Palette.INK)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


# --- a new tray ---

func new_tray(wide_enough: bool) -> void:
	_open("new")
	_title(I18n.t("New tray"))
	var tray: Dictionary = app.data["tray"]
	if int(tray["moves"]) > 0 and not tray["over"]:
		_line(I18n.t("The tray you are playing will be cleared."), 16, Palette.SHEET_SOFT)
	var first: Button = null
	var names := {7: "Small: 7 by 7, five kinds", 8: "Wide: 8 by 8, six kinds", 9: "Classic: 9 by 9, seven kinds"}
	for n in [7, 8, 9]:
		var b := _button(I18n.t(names[n]), app.start_tray.bind(n, false), n == 8)
		if n == 8:
			first = b
		var best: Dictionary = app.data["best"][str(n)]
		if n == 9 and not wide_enough:
			b.disabled = true
			_line(I18n.t("Needs a wider screen, such as a tablet."), 14, Palette.SHEET_SOFT)
		elif int(best["own"]) > 0 or int(best["helped"]) > 0:
			_line(I18n.t("Best on your own: %d. With take-backs: %d.") % [int(best["own"]), int(best["helped"])], 14, Palette.SHEET_SOFT)
	_button(I18n.t("Today's tray"), app.start_tray.bind(8, true))
	_line(I18n.t("The same buttons for everyone today."), 14, Palette.SHEET_SOFT)
	_button(I18n.t("Keep playing"), close, false, footer)
	_focus(first)


# --- a full tray ---

func over() -> void:
	_open("over")
	var tray: Dictionary = app.data["tray"]
	_title(I18n.t("The tray is full."))
	var sum := _line(I18n.t("%d points, %d buttons sewn.") % [int(tray["score"]), int(tray["sewn"])], 19)
	sum.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var again := _button(I18n.t("New tray"), app.on_new, true)
	if not app.data["back"].is_empty():
		_button(I18n.t("Take back"), func() -> void:
			close()
			app.on_take_back())
	_focus(again)
