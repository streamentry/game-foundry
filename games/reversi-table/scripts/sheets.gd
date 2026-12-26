extends RefCounted
## Sheets for Reversi Table: the Menu (opponent, two players, table settings, how to play), the
## new-game confirmation, the "?" help sheet and the result card. Reads and writes game state
## through `g` (main.gd); owns only sheet nodes.

const P = preload("res://scripts/palette.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const HelpSheet = preload("res://scripts/help_sheet.gd")
const T = preload("res://scripts/i18n.gd")
const Words = preload("res://scripts/words.gd")
const Save = preload("res://scripts/save.gd")
const Nudges = preload("res://scripts/nudges.gd")
const Tick = preload("res://scripts/tick.gd")
const Telemetry = preload("res://scripts/telemetry/telemetry.gd")

var g: Control
var sheet_layer: Control
## The open sheet is the result, so closing it is the pause where a review may be asked for.
var _resting := false
## The control that had focus when the help sheet opened; closing any sheet gives it back.
var _return_focus: Control = null
## Opens a store link (the privacy policy, support). Tests replace it to capture the address.
var open_url: Callable = OS.shell_open

func _init(owner: Control) -> void:
	g = owner


## A plain or primary key-style button with a 48 px minimum and an 18 px label.
static func make_button(parent: Node, text: String, cb: Callable, primary: bool, min_size: Vector2, font: Font) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var states: Dictionary
	if primary:
		states = {"normal": Look.key(P.PERSIMMON, 14, P.BONE, 3),
			"hover": Look.key(Color("#F08F5C"), 14, P.BONE, 3),
			"pressed": Look.key(Color("#D06C36"), 14, P.BONE, 1),
			"disabled": Look.box(P.EDGE, 14, P.EDGE, 1),
			"focus": Look.focus_ring(P.LAMP, 14), "ink": P.INK, "ink_disabled": P.SMOKE}
	else:
		states = {"normal": Look.key(P.WALNUT_DEEP, 14, P.EDGE, 2),
			"hover": Look.key(Color("#34291F"), 14, P.EDGE, 2),
			"pressed": Look.key(Color("#1A1411"), 14, P.EDGE, 1),
			"disabled": Look.box(P.WALNUT, 14, P.EDGE, 1),
			"focus": Look.focus_ring(P.LAMP, 14), "ink": P.BONE, "ink_disabled": Color("#9C8F80")}
	Look.dress(b, states, font, 18)
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # callers pass translated words
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


## Puts keyboard focus in the sheet; the ring shows only for people who use keys.
func _focus(b: Button) -> void:
	b.grab_focus(not g.using_keys)


## A full-width button whose words may wrap; `on` marks the current choice with a tick.
func _button(parent: Node, text: String, cb: Callable, primary: bool = false, on: bool = false) -> Button:
	var b := make_button(parent, text, cb, primary or on, Vector2(0, 48), g.f_ui_bold)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if on:
		b.icon = Tick.texture(P.INK)
		b.accessibility_name = T.t("%s, selected") % text
	return b


## Buttons side by side; a row of long words wraps to the next line instead of breaking them.
func _flow(parent: Node) -> HFlowContainer:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	parent.add_child(row)
	return row


## The scrolling body of a tall sheet.
func _body(v: VBoxContainer, tallest: float) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.follow_focus = true
	sc.custom_minimum_size = Vector2(0, minf(g.get_viewport_rect().size.y * 0.72, tallest))
	v.add_child(sc)
	var inset := MarginContainer.new()  # keeps the scroll bar off the text and buttons
	inset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inset.add_theme_constant_override("margin_left" if g.is_layout_rtl() else "margin_right", 14)
	sc.add_child(inset)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 12)
	inset.add_child(inner)
	return inner


func _text(parent: Node, text: String, px: int = 16, colour: Color = P.SMOKE) -> Label:
	return Look.label(parent, text, g.f_ui, px, colour)


func _clear() -> void:
	for c in sheet_layer.get_children():
		sheet_layer.remove_child(c)
		c.queue_free()
	sheet_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.scroll.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED


## Closes the open sheet, whichever way it was closed (a button, a tap outside, Android's Back):
## focus returns to the control that opened the help, a result that waited is shown, and the
## end of a read result is the pause where the store may ask for a review.
func close_all() -> void:
	_clear()
	var rested := _resting
	_resting = false
	var back := _return_focus
	_return_focus = null
	if back != null and is_instance_valid(back) and back.is_visible_in_tree():
		back.grab_focus(not g.using_keys)
	g.render()  # Larger text may have been switched while the sheet was open
	if g.result_waiting:
		g.result_waiting = false
		g.show_result_now()
	elif rested:
		g.at_rest()

func _on_dim_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		close_all()

func _sheet(bottom: bool, animate: bool = true) -> VBoxContainer:
	_clear()
	_resting = false
	sheet_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	g.scroll.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED  # keys stay inside the sheet
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.5)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(_on_dim_input)
	sheet_layer.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.box(P.WALNUT_DEEP, 18, P.EDGE, 1, P.SHADOW, 24, Vector2(0, 8), Vector4(18, 18, 18, 18)))
	if bottom:
		panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
		panel.offset_left = 8
		panel.offset_right = -8
		panel.offset_bottom = -8
	else:
		panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
		panel.grow_vertical = Control.GROW_DIRECTION_BOTH
		panel.custom_minimum_size = Vector2(minf(g.get_viewport_rect().size.x - 32, 420), 0)
	sheet_layer.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	if animate and not g.reduced_motion and g.is_inside_tree():
		panel.modulate.a = 0.0
		g.create_tween().tween_property(panel, "modulate:a", 1.0, 0.18)
	return v

func _caps(parent: Node, text: String) -> void:
	var l := Look.label(parent, T.t(text), g.f_ui_bold, 16, P.LAMP)
	l.uppercase = true

func _switch(parent: Node, node_name: String, text: String, on: bool, on_toggled: Callable) -> CheckButton:
	var sw := CheckButton.new()
	sw.text = text  # an English key: the kit finds its switches by it, and Godot translates it
	sw.accessibility_name = T.t(text)
	sw.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sw.name = node_name
	sw.button_pressed = on
	sw.add_theme_font_override("font", g.f_ui_bold)
	sw.add_theme_font_size_override("font_size", 18)
	sw.add_theme_color_override("font_color", P.BONE)
	sw.custom_minimum_size.y = 48
	Look.dress_switch(sw, P.PERSIMMON, P.SWITCH_OFF, P.BONE)
	sw.toggled.connect(on_toggled)
	parent.add_child(sw)
	return sw

func open_menu(animate: bool = true, show: String = "") -> void:
	var v := _sheet(true, animate)
	var inner := _body(v, 640.0)
	Look.label(inner, T.t("Menu"), g.f_display, 30, P.BONE)
	var first := _button(inner, T.t("New game"), g._on_new_game, true)
	first.name = "NewGame"
	_focus(first)
	_caps(inner, "Opponent")
	var row := _flow(inner)
	for i in 3:
		var on: bool = not g.next_two and g.next_opponent == i
		var b := make_button(row, P.NEIGHBOURS[i], g.pick_neighbour.bind(i), on, Vector2(0, 48), g.f_ui_bold)
		b.name = "Neighbour%d" % i
		b.accessibility_name = "%s, %s" % [P.NEIGHBOURS[i], T.t(P.TEMPERAMENTS[i])]
	_text(inner, T.t("Iris is gentle, Marek is steady, Odile is sharp."))
	_button(inner, T.t("Two players, one phone"), g.pick_two_player, false, g.next_two).name = "TwoPlayers"
	_text(inner, T.t("Changes start with your next game."))
	_records(inner)
	_caps(inner, "Settings")
	_switch(inner, "ShowLegalToggle", "Show legal moves", g.legal_dots, g.set_legal_dots)
	_switch(inner, "ShowArrowsToggle", "Show arrows on hints", g.flip_arrows, g.set_flip_arrows)
	_switch(inner, "ReduceMotionToggle", "Reduce motion", g.reduced_motion, g.set_reduced_motion)
	# Sound, Vibration, Larger text, High contrast and the telemetry switch follow the motion switch.
	Feedback.attach_toggles(g)
	for n in ["FeedbackSoundToggle", "FeedbackVibrationToggle", "DisplayLargeTextToggle", "DisplayHighContrastToggle"]:
		var kit := inner.find_child(n, true, false) as BaseButton
		if kit != null:
			kit.accessibility_name = T.t(kit.text)
			kit.accessibility_description = T.t(kit.accessibility_description)
	if Nudges.available():  # shown only when the build can really send a reminder
		_switch(inner, "NudgeToggle", "Remind me about an unfinished game", g.nudges.scheduler.consented, g.nudges.scheduler.set_consent)
	_caps(inner, "Language")
	_button(inner, _language_label(), open_languages).name = "LanguageButton"
	_backup(inner)
	_caps(inner, "How to play")
	_button(inner, T.t("Show the first tips again"), g.replay_tips)
	var stats: Node = Telemetry.instance()
	_text(inner, T.t(P.NO_ADS) if stats != null and stats.available() else T.t("No ads, no account. Plays offline."))
	_button(inner, T.t("Privacy policy"), _open_link.bind(P.PRIVACY_URL)).name = "PrivacyButton"
	_button(inner, T.t("Support"), _open_link.bind(P.SUPPORT_URL)).name = "SupportButton"
	var close := _button(v, T.t("Close"), close_all)
	close.name = "MenuClose"
	if show != "":
		_reveal.call_deferred(inner.find_child(show, true, false))


## The menu's store links open in the browser and leave the menu open behind them.
func _open_link(address: String) -> void:
	open_url.call(address)


## Scrolls a reopened menu back to the control that was used.
func _reveal(c: Control) -> void:
	if not is_instance_valid(c) or not c.is_inside_tree():
		return
	await g.get_tree().process_frame
	if is_instance_valid(c) and c.is_inside_tree():
		(c.get_parent().get_parent().get_parent() as ScrollContainer).ensure_control_visible(c)


## Won, drawn and lost against each neighbour played so far. No streaks and no rating.
func _records(parent: Node) -> void:
	var lines: Array = []
	for i in 3:
		if g.records.has(str(i)):
			lines.append(record_line(i))
	if g.two_played > 0:
		lines.append(T.t("Two-player games finished: %d.") % g.two_played)
	if lines.is_empty():
		return
	_caps(parent, "Finished games")
	_text(parent, "\n".join(lines), 17, P.BONE).name = "RecordLines"


func record_line(level: int) -> String:
	var r: Dictionary = g.records.get(str(level), {"played": 0, "won": 0, "drawn": 0})
	return T.t("Against %s: won %d of %d, drawn %d.") % [P.name_of(level), r["won"], r["played"], r["drawn"]]


func _backup(parent: Node) -> void:
	_caps(parent, "Backup")
	var line := _text(parent, T.t("Copy your game, finished games and settings as text, or bring them back."))
	line.name = "BackupLine"
	var row := _flow(parent)
	make_button(row, T.t("Copy"), func() -> void:
		if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
			DisplayServer.clipboard_set(Save.backup(g.state()))
			line.text = T.t("Copied. Paste it somewhere safe."), false, Vector2(0, 48), g.f_ui_bold).name = "BackupCopy"
	make_button(row, T.t("Restore"), func() -> void: confirm_restore(_clipboard()), false, Vector2(0, 48), g.f_ui_bold).name = "BackupRestore"


func _clipboard() -> String:
	return DisplayServer.clipboard_get() if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD) else ""


## Restoring cannot be undone, so it says first what will be replaced.
func confirm_restore(text: String) -> void:
	if Save.restore(text).is_empty():
		var line := sheet_layer.find_child("BackupLine", true, false) as Label
		if line != null:
			line.text = T.t("There is no Reversi Table backup on the clipboard.")
		return
	var v := _sheet(false, true)
	Look.label(v, T.t("Restore this backup?"), g.f_display, 24, P.BONE)
	_text(v, T.t("It replaces your game, your finished games and your settings."), 18, P.BONE)
	_button(v, T.t("Restore"), func() -> void:
		if g.adopt_backup(text):
			g.sheets.close_all(), true).name = "RestoreYes"
	_focus(_button(v, T.t("Keep what I have"), open_menu.bind(false, "BackupRestore")))


func _language_label() -> String:
	if g.lang == "":
		return "%s · %s" % [T.t("Device language"), T.name_of(TranslationServer.get_locale())]
	return T.name_of(g.lang)


func open_languages() -> void:
	T.attach_fallbacks([g.f_ui, g.f_ui_bold, g.f_display], true)
	var v := _sheet(true, false)
	var inner := _body(v, 640.0)
	Look.label(inner, T.t("Language"), g.f_display, 30, P.BONE)
	var chosen := _button(inner, T.t("Device language"), _pick_language.bind(""), false, g.lang == "")
	for p in T.LANGS:
		var b := _button(inner, p[1], _pick_language.bind(p[0]), false, g.lang == p[0])
		b.name = "Lang_" + p[0]
		if g.lang == p[0]:
			chosen = b
	_button(v, T.t("Close"), open_menu.bind(false, "LanguageButton"))
	_focus(chosen)
	_reveal.call_deferred(chosen)


func _pick_language(code: String) -> void:
	g.set_language(code)  # rebuilds the screen, and with it these sheets
	g.sheets.open_menu(false, "LanguageButton")


func confirm_new_game() -> void:
	var v := _sheet(false, true)
	Look.label(v, T.t(P.NEW_GAME_CONFIRM), g.f_ui, 18, P.BONE)
	_button(v, T.t("Start new game"), g.new_game_confirmed, true)
	_focus(_button(v, T.t("Keep playing"), close_all))


## The "?" help sheet: how to play, the key for the board's marks and the last hint's "Why?".
## return_focus is the control that had focus before the sheet opened.
func show_help(why_text: String, return_focus: Control) -> void:
	var v := _sheet(false, true)
	_return_focus = return_focus if is_instance_valid(return_focus) else null
	HelpSheet.fill(_body(v, 560.0), g, why_text)
	var close := _button(v, T.t("Close"), close_all, true)
	close.name = "HelpClose"
	close.accessibility_name = T.t("Close")
	_focus(close)


## Result card. res is "ink", "bone" or "draw"; ink and bone are the final disc counts.
func show_result(res: String, ink: int, bone: int) -> void:
	var v := _sheet(false, true)
	_resting = true
	var head := T.t("A draw")
	if g.two_player and res != "draw":
		head = T.t("%s won") % Words.side(1 if res == "ink" else -1)
	elif res == "ink":
		head = T.t("You won")
	elif res == "bone":
		head = T.t("%s won") % P.name_of(g.opponent)
	Look.label(v, "%s %d–%d" % [head, maxi(ink, bone), mini(ink, bone)], g.f_display, 30, P.BONE)
	_text(v, T.t(P.VARIANT), 18)
	if not g.two_player:
		_text(v, record_line(g.opponent), 18, P.BONE).name = "RecordLine"
	_focus(_button(v, T.t("Play again"), g.new_game_confirmed, true))
	_button(v, T.t("See the board"), close_all)
	_button(v, T.t("Choose an opponent"), open_menu.bind(false))
