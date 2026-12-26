extends RefCounted
## The sheets: help ("?"), menu, languages and the result. One at a time; opening a sheet
## moves focus into it and closing gives focus back.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Palette = preload("res://scripts/palette.gd")
const Save = preload("res://scripts/save.gd")
const Nudges = preload("res://scripts/nudges.gd")
const Tick = preload("res://scripts/tick.gd")
const HelpArt = preload("res://scripts/help_art.gd")
const Telemetry = preload("res://scripts/telemetry/telemetry.gd")
const LookBack = preload("res://scripts/look_back.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const I18n = preload("res://scripts/i18n.gd")

var host = null
var pal: Dictionary = {}
var help_root: Control = null
var help_return: Control = null
var resting := false  # the open sheet is the result, so closing it is a pause
var open_name := ""  # the node name of the open sheet, for Back
var confirm_return := ""  # the menu control to focus when a game is kept
## Opens a store link (the privacy policy, support). Tests replace it to capture the address.
var open_url: Callable = OS.shell_open


func _init(h) -> void:
	host = h
	pal = h.pal


func help_sheet() -> Control:
	return help_root


func close_sheets() -> void:
	var layer: Control = host.sheet_layer
	for c in layer.get_children():
		layer.remove_child(c)
		c.queue_free()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.scroll.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	help_root = null
	resting = false
	open_name = ""
	host._fit_page()  # Larger text may have been switched in the menu


func close_and_return() -> void:
	var back := help_return
	var pause := resting
	help_return = null
	close_sheets()
	if back != null and is_instance_valid(back) and back.is_inside_tree():
		back.grab_focus(not host.using_keys)
	if host.result_waiting:
		host.result_waiting = false
		show_result()
	elif pause:
		host.at_rest()


func _sheet(node_name: String, back: Control) -> VBoxContainer:
	close_sheets()
	help_return = back
	open_name = node_name
	var layer: Control = host.sheet_layer
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	# Keyboard focus stays inside the sheet.
	host.scroll.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	var dim := ColorRect.new()
	dim.color = pal["shade"]
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			close_and_return())
	layer.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.box(pal["ground"], 18, pal["soft"], 2, Color(0, 0, 0, 0.35), 18, Vector2(0, 6), Vector4(18, 16, 18, 16)))
	layer.add_child(panel)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.follow_focus = true
	panel.add_child(sc)
	var v := VBoxContainer.new()
	v.name = node_name
	v.add_theme_constant_override("separation", 12)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var inset := MarginContainer.new()  # keeps the scroll bar off the buttons
	inset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inset.add_theme_constant_override("margin_left" if host.is_layout_rtl() else "margin_right", 12)
	inset.add_child(v)
	sc.add_child(inset)
	# As tall as its content, up to the screen; no wider than is comfortable to read.
	var fit := func() -> void:
		if not is_instance_valid(panel) or not panel.is_inside_tree():
			return
		var room: Vector2 = layer.size - Vector2(20, 20)
		var width := minf(room.x, 560.0)
		var top: float = host.scroll.offset_top
		var height := minf(v.get_combined_minimum_size().y + 36.0, room.y - top)
		panel.size = Vector2(width, height)
		panel.position = Vector2((layer.size.x - width) / 2.0, layer.size.y - 10.0 - height + minf(0.0, host.scroll.offset_bottom))
	v.minimum_size_changed.connect(func() -> void: fit.call_deferred())
	layer.resized.connect(fit)
	panel.tree_exiting.connect(func() -> void:
		if layer.resized.is_connected(fit):
			layer.resized.disconnect(fit))
	fit.call_deferred()
	if not host.motion.reduced_motion and not host.instant:
		panel.modulate.a = 0.0
		host.create_tween().tween_property(panel, "modulate:a", 1.0, 0.16)
	return v


# ── parts ───────────────────────────────────────────────────────────────────
func _heading(v: Control, text: String, px: int = 20) -> Label:
	return Look.label(v, I18n.t(text), host.f_title, px, pal["ink"])


func _text(v: Control, text: String, px: int = 18) -> Label:
	return Look.label(v, text, host.f_ui, px, pal["ink"] if px >= 18 else pal["soft"])


func _button(parent: Node, text: String, action: Callable, primary: bool = false, on: bool = false) -> Button:
	var b: Button = host.pill(text, text, 0, primary or on)
	if on:
		b.icon = Tick.texture(pal["on_key"])
		b.add_theme_constant_override("h_separation", 8)
		b.accessibility_name = I18n.t("%s, selected") % text
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	# Side by side, whole words decide the width and the row wraps; alone, the text wraps.
	if not parent is HFlowContainer:
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(func() -> void:
		host.motion.press(b)
		action.call())
	parent.add_child(b)
	return b


func _row(v: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	return row


func _flow(v: Control) -> HFlowContainer:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	v.add_child(row)
	return row


func _switch(v: Control, node_name: String, text: String, on: bool, action: Callable) -> CheckButton:
	var b := CheckButton.new()
	b.name = node_name
	b.text = text
	b.accessibility_name = I18n.t(text)
	b.button_pressed = on
	b.add_theme_font_override("font", host.f_ui_bold)
	b.add_theme_font_size_override("font_size", 18)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, pal["ink"])
	var clear := Look.box(Color(0, 0, 0, 0), 8, Color(0, 0, 0, 0), 0, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(4, 4, 4, 4))
	for k in ["normal", "hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(k, clear)
	b.add_theme_stylebox_override("focus", Look.focus_ring(pal["ink"], 8))
	b.custom_minimum_size.y = 48
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Look.dress_switch(b, pal["key"], pal["soft"], pal["ground"])
	b.toggled.connect(action)
	v.add_child(b)
	return b


func _focus_later(b: Control, top: bool = false) -> void:
	host.focus_later(b, top)


# ── help ────────────────────────────────────────────────────────────────────
func open_help() -> void:
	var v := _sheet("HelpSheet", host.help_btn)
	help_root = v
	if host.why_text != "":
		_why(v)
	_heading(v, "How to play", 26)
	_step(v, "1", "Move one button to a neighbouring hole, or hop over one button into the hole behind it.", "hop")
	_step(v, "2", "From there you may hop again and again, in any direction. Nothing is taken off the star.", "chain")
	_step(v, "3", "First to fill the point across the star wins.", "goal")
	_heading(v, "Key")
	_key(v, "pearl", "Pearl, two crossed threads: your buttons")
	_key(v, "others", "Other shapes: the other players")
	_key(v, "lit", "Bright ring: a hole you can reach")
	_key(v, "number", "Thread with numbers: the path, landing by landing")
	_key(v, "left", "Coloured ring and thread: where a player came from since your turn")
	_key(v, "hem", "Bold pearl hem: the point to fill")
	_key(v, "tape", "Tape measure: how far each player has come")
	_key(v, "look", "Looking back: the pearl thread is your move, the gold one a hop that was open")
	_heading(v, "When a button is in the way")
	_text(v, I18n.t("A button that has reached the point across stays there. Someone else's button can sit in the hole you need. Once five of your buttons are in, or that point is full, or sixty rounds are over, yours may move or hop onto it and trade places."))
	if host.why_text == "":
		_why(v)
	var close := _button(v, I18n.t("Close"), close_and_return, true)
	close.name = "CloseButton"
	_focus_later(close, true)


func _why(v: Control) -> void:
	_heading(v, "Why?")
	var why := _text(v, host.why_text if host.why_text != "" else I18n.t("No hint used yet."))
	why.name = "WhyLabel"


func _art(kind: String, dims: Vector2) -> Control:
	var a := HelpArt.new()
	a.kind = kind
	a.pal = pal
	a.font = host.f_num
	a.custom_minimum_size = dims
	a.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return a


func _step(v: Control, number: String, text: String, kind: String) -> void:
	var row := _row(v)
	row.add_theme_constant_override("separation", 12)
	row.add_child(_art(kind, Vector2(96, 64)))
	var l := _text(row, number + ". " + I18n.t(text))
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _key(v: Control, kind: String, text: String) -> void:
	var row := _row(v)
	row.add_theme_constant_override("separation", 12)
	row.accessibility_name = I18n.t(text)
	row.add_to_group("help_key")
	row.add_child(_art(kind, Vector2(48, 44)))
	var l := _text(row, I18n.t(text))
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER


# ── menu ────────────────────────────────────────────────────────────────────
func open_menu(refocus: String = "") -> void:
	var v := _sheet("MenuSheet", host.menu_btn)
	_heading(v, "Menu", 26)
	_button(v, I18n.t("New game"), func() -> void: _new_game_asked("NewGame"), true).name = "NewGame"
	_heading(v, "Other players")
	var many := _flow(v)
	for n in R.SEATS:
		_button(many, str(n - 1), func() -> void: _ask({"n": n}, "Sides_%d" % n), false, host.data["n"] == n).name = "Sides_%d" % n
	_heading(v, "How well they play")
	var who := _flow(v)
	for level in AI.LEVELS:
		_button(who, I18n.t(Palette.LEVEL_NAMES[level]), func() -> void: _ask({"level": level}, "Level_" + level), false, host.data["level"] == level).name = "Level_" + level
	_text(v, I18n.t("Gentle misses long hops. Steady takes the move that gains most now. Sharp also plans its next one. Changing this starts a new game."), 16)
	_heading(v, "Length")
	var long := _flow(v)
	_button(long, I18n.t("Short game"), func() -> void: _ask({"short": true}, "Short"), false, host.data["short"]).name = "Short"
	_button(long, I18n.t("Full game"), func() -> void: _ask({"short": false}, "Full"), false, not host.data["short"]).name = "Full"
	_text(v, I18n.t("In a short game everyone's first moves are already made."), 16)
	_records(v)
	_settings(v)
	_heading(v, "Colours")
	var names := {"auto": "Automatic", "day": "Day", "dusk": "Dusk"}
	var looks: HFlowContainer = null
	for look in Palette.LOOKS:
		if look == "day":
			looks = _flow(v)
		_button(v if look == "auto" else looks, I18n.t(names[look]), func() -> void: _set_look(look), false, host.data["look"] == look).name = "Look_" + look
	_heading(v, "Language")
	_button(v, _language_label(), open_languages).name = "LanguageButton"
	_backup(v)
	# Said only by builds that can send them; the switch above appears in the same builds.
	var stats: Node = Telemetry.instance()
	if stats != null and stats.available():
		_text(v, I18n.t("No ads, no account. Plays offline. Sends anonymous usage statistics (you can switch this off)."), 16)
	_button(v, I18n.t("Privacy policy"), _open_link.bind(Palette.PRIVACY_URL)).name = "PrivacyButton"
	_button(v, I18n.t("Support"), _open_link.bind(Palette.SUPPORT_URL)).name = "SupportButton"
	var close := _button(v, I18n.t("Close"), close_and_return, true)
	close.name = "CloseButton"
	var target := v.find_child(refocus, true, false) if refocus != "" else null
	_focus_later(target if target != null else v.find_child("NewGame", true, false))


func _settings(v: Control) -> void:
	_heading(v, "Settings")
	_switch(v, "ReduceMotionToggle", "Reduce motion", host.motion.reduced_motion, func(on: bool) -> void:
		host.motion.reduced_motion = on
		host.persist())
	_switch(v, "TwiceToggle", "Tap twice to move", host.data["twice"], func(on: bool) -> void:
		host.data["twice"] = on
		host.persist())
	_switch(v, "FastToggle", "Show other players' moves at once", host.data["fast"], func(on: bool) -> void:
		host.data["fast"] = on
		host.persist())
	Feedback.attach_toggles(host)
	for n in ["FeedbackSoundToggle", "FeedbackVibrationToggle", "DisplayLargeTextToggle", "DisplayHighContrastToggle"]:
		var tb := v.find_child(n, true, false) as BaseButton
		if tb != null:
			tb.accessibility_name = I18n.t(tb.text)
			tb.accessibility_description = I18n.t(tb.accessibility_description)
	_nudge_switch(v)


## The store links open outside the game and leave the menu open behind them.
func _open_link(address: String) -> void:
	open_url.call(address)


## New game ends a game you have played in, so it asks first.
func _new_game_asked(refocus: String) -> void:
	if host.my_moves() == 0 or host.is_done():
		host.new_game()
	else:
		_confirm(host.new_game, refocus)


## Settings that need a new game ask before they end one you have played in.
func _ask(changes: Dictionary, refocus: String) -> void:
	if host.my_moves() == 0 or host.is_done() or changes.keys().all(func(k: String) -> bool: return host.data[k] == changes[k]):
		host.set_up(changes)
		return
	_confirm(func() -> void: host.set_up(changes), refocus)


func _confirm(action: Callable, refocus: String) -> void:
	var v := _sheet("ConfirmSheet", host.menu_btn)
	confirm_return = refocus
	_heading(v, "New game", 24)
	_text(v, I18n.t("This ends the game you are playing."))
	_button(v, I18n.t("New game"), action).name = "StartNew"
	var keep := _button(v, I18n.t("Keep what I have"), func() -> void: open_menu(refocus), true)
	keep.name = "KeepGame"
	_focus_later(keep)


## Android's Back: the open sheet goes back the way its own button does. False when none is open.
func back() -> bool:
	if host.sheet_layer.get_child_count() == 0:
		return false
	match open_name:
		"LanguageSheet":
			open_menu("LanguageButton")
		"ConfirmSheet":
			open_menu(confirm_return)
		"RestoreSheet":
			open_menu("BackupRestore")
		_:
			close_and_return()
	return true


func _records(v: Control) -> void:
	var lines: Array = []
	for level in AI.LEVELS:
		var r: Dictionary = host.data["records"].get(level, {})
		if not r.is_empty():
			lines.append(_record_line(level, r))
	if not lines.is_empty():
		_heading(v, "Your record")
		_text(v, "\n".join(lines))


func _record_line(level: String, r: Dictionary) -> String:
	return I18n.t("%s: you have won %d of %d.") % [I18n.t(Palette.LEVEL_NAMES[level]), r["won"], r["played"]]


## Shown only when the build can really send a local notification.
func _nudge_switch(v: Control) -> void:
	if not Nudges.available():
		return
	_switch(v, "NudgeToggle", "Remind me about an unfinished game", host.nudges.scheduler.consented, func(on: bool) -> void:
		host.nudges.scheduler.set_consent(on))


func _set_look(look: String) -> void:
	host.data["look"] = look
	host.persist()
	host.rebuild()
	host.sheets.open_menu("Look_" + look)


func _backup(v: Control) -> void:
	_heading(v, "Backup")
	var line := _text(v, I18n.t("Copy your game and record as text, or bring them back."), 16)
	line.name = "BackupLine"
	var row := _flow(v)
	_button(row, I18n.t("Copy"), func() -> void:
		if not DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
			return
		DisplayServer.clipboard_set(Save.backup(host.data))
		line.text = I18n.t("Copied. Paste it somewhere safe.")).name = "BackupCopy"
	_button(row, I18n.t("Restore"), func() -> void: confirm_restore(_clipboard())).name = "BackupRestore"


func _clipboard() -> String:
	return DisplayServer.clipboard_get() if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD) else ""


## Replacing a game cannot be undone, so say what will happen first.
func confirm_restore(text: String) -> void:
	if Save.restore(text).is_empty():
		var line := host.sheet_layer.find_child("BackupLine", true, false) as Label
		if line != null:
			line.text = I18n.t("No Hopstitch backup on the clipboard.")
		return
	var v := _sheet("RestoreSheet", host.menu_btn)
	_heading(v, "Restore this backup?", 24)
	_text(v, I18n.t("It replaces your current game, record and settings."))
	_button(v, I18n.t("Restore"), func() -> void:
		if host.adopt_backup(text):
			host.sheets.close_sheets()).name = "RestoreYes"
	var keep := _button(v, I18n.t("Keep what I have"), func() -> void: open_menu("BackupRestore"), true)
	_focus_later(keep)


# ── language ────────────────────────────────────────────────────────────────
func _language_label() -> String:
	if host.data["lang"] == "":
		return I18n.t("Device language") + " · " + I18n.name_of(TranslationServer.get_locale())
	return I18n.name_of(host.data["lang"])


func open_languages() -> void:
	I18n.attach_fallbacks([host.f_ui, host.f_ui_bold, host.f_title, host.f_num], true)
	var v := _sheet("LanguageSheet", host.menu_btn)
	_heading(v, "Language", 26)
	var chosen := _button(v, I18n.t("Device language"), func() -> void: _set_language(""), false, host.data["lang"] == "")
	for p in I18n.LANGS:
		var on: bool = host.data["lang"] == p[0]
		var b := _button(v, p[1], func() -> void: _set_language(p[0]), false, on)
		b.name = "Lang_" + p[0]
		if on:
			chosen = b
	_button(v, I18n.t("Close"), func() -> void: open_menu("LanguageButton"), true)
	_focus_later(chosen)


func _set_language(code: String) -> void:
	host.data["lang"] = code
	host.persist()
	host.rebuild()
	host.sheets.open_menu("LanguageButton")


# ── result ──────────────────────────────────────────────────────────────────
func show_result() -> void:
	if not R.is_over(host.st):
		return
	var v := _sheet("ResultSheet", host.menu_btn)
	host.result_pending = false
	host.walk_ui.refresh()
	resting = true
	Look.label(v, host.result_text(), host.f_title, 30, pal["ink"], HORIZONTAL_ALIGNMENT_CENTER)
	var order: Array = range(host.st["n"])
	order.sort_custom(func(a: int, b: int) -> bool: return R.home_count(host.st, a) > R.home_count(host.st, b) or (R.home_count(host.st, a) == R.home_count(host.st, b) and a < b))
	for side in order:
		var row := _row(v)
		row.accessibility_name = "%s: %d / 10" % [host.side_name(side), R.home_count(host.st, side)]
		row.add_child(_art("side%d" % R.start_of(host.st, side), Vector2(34, 34)))
		var who := Look.label(row, host.side_name(side), host.f_ui_bold, 18, pal["ink"])
		who.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var n := Look.label(row, "%d / 10" % R.home_count(host.st, side), host.f_num, 22, pal["ink"], HORIZONTAL_ALIGNMENT_RIGHT, false)
		n.size_flags_horizontal = Control.SIZE_SHRINK_END
	Look.label(v, I18n.t("Buttons in the point across"), host.f_ui, 16, pal["soft"], HORIZONTAL_ALIGNMENT_CENTER)
	var longest := LookBack.longest_hop(host.st, host.data["lead"])
	if longest > 1:
		Look.label(v, I18n.t("Your longest hop: %d") % longest, host.f_ui_bold, 18, pal["ink"], HORIZONTAL_ALIGNMENT_CENTER)
	var line := I18n.t("Practice games are not counted.")
	if not host.data["practice"]:
		line = _record_line(host.data["level"], host.data["records"].get(host.data["level"], {"won": 0, "played": 0}))
	Look.label(v, line, host.f_ui, 18, pal["soft"], HORIZONTAL_ALIGNMENT_CENTER)
	var again := _button(v, I18n.t("Play again"), func() -> void:
		close_sheets()
		host.at_rest()
		host.new_game(), true)
	again.name = "PlayAgain"
	var look := _button(v, I18n.t("Look back"), func() -> void:
		resting = false  # still busy with the game: no review request now
		close_and_return()
		host.walk_ui.begin())
	look.name = "LookBack"
	_focus_later(again)
	if host.st["winner"] == 0:
		host.motion.celebrate(host.fx_layer, host.star.get_global_rect().get_center(), Palette.FACE)
	else:
		Feedback.play("chime", host)
