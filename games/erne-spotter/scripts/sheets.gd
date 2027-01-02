extends RefCounted
## The sheets that lie over the corner: how to play, settings, the field guide and the list shown
## when a corner closes. One at a time; each has a round close button and can be left with Back.

const Words = preload("res://scripts/words.gd")
const Spotter = preload("res://scripts/spotter.gd")
const Save = preload("res://scripts/save.gd")
const Palette = preload("res://scripts/palette.gd")
const MarkButton = preload("res://scripts/mark_button.gd")
const ErneArt = preload("res://scripts/erne_art.gd")
const I18n = preload("res://scripts/i18n.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Display = preload("res://scripts/kit/display.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Telemetry = preload("res://scripts/telemetry/telemetry.gd")
const CrossPromo = preload("res://scripts/foundry/cross_promo.gd")

const SLUG := "erne-spotter"

var host  # main.gd
var layer: Control
var content: VBoxContainer
var footer: VBoxContainer  # below the scroll, so its button is always in view
var scroll: ScrollContainer
var kind := ""  # "help", "settings", "guide", "habitat", "language", "done", or ""
var habitat := ""


func _init(main) -> void:
	host = main


func is_open() -> bool:
	return kind != ""


func close() -> void:
	var was := kind
	_drop()
	if was == "done" or host.corner.done():
		host.next_corner()  # never leave a finished corner with no way on
	else:
		host.after_sheet()


func back() -> void:
	match kind:
		"habitat":
			open_guide()
		"language":
			open_settings()
		_:
			close()


## After the screen was rebuilt (a turn of the phone): the same sheet again.
func reopen(which: String, results: Array) -> void:
	match which:
		"done":
			open_done(results)
		"help":
			open_help()
		"settings":
			open_settings()
		"language":
			open_language()
		"guide":
			open_guide()
		"habitat":
			open_habitat(habitat)


func _drop() -> void:
	kind = ""
	content = null
	footer = null
	scroll = null
	if is_instance_valid(layer):
		layer.get_parent().remove_child(layer)
		layer.queue_free()
	layer = null


# ── frame ───────────────────────────────────────────────────────────────────
func _open(next_kind: String, title: String, tabs: Array = []) -> void:
	_drop()
	kind = next_kind
	var pal: Dictionary = host.pal
	layer = Control.new()
	layer.name = "Sheet"
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	host.sheet_root.add_child(layer)
	var dim := ColorRect.new()
	dim.color = pal["bg"]
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var pad := MarginContainer.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		pad.add_theme_constant_override("margin_" + side, 12)
	for side in ["top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 8)
	layer.add_child(pad)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	pad.add_child(column)
	var head := HBoxContainer.new()
	column.add_child(head)
	var label := _label(head, title, host.f_title, 24, pal["ink"])
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var shut: Button = host.icon_button("close", "Close")
	shut.name = "CloseButton"
	shut.pressed.connect(func() -> void:
		if host.awake():
			close())
	head.add_child(shut)
	if not tabs.is_empty():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		column.add_child(row)
		for tab in tabs:
			var b := _button(row, tab[0], tab[1] == next_kind)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.pressed.connect(tab[2])
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 8)
	scroll.add_child(content)
	footer = VBoxContainer.new()
	column.add_child(footer)
	host.mute_for_a_moment()


func _finish() -> void:
	Display.apply(layer)
	if not host.instant:
		_veil()


## Takes the taps of the first moment, so the second tap of a double tap lands on nothing.
func _veil() -> void:
	var veil := Control.new()
	veil.name = "Veil"
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(veil)
	host.get_tree().create_timer(host.GUARD_MS / 1000.0).timeout.connect(func() -> void:
		if is_instance_valid(veil):
			veil.queue_free())


func _label(parent: Node, text: String, font: Font, px: int, colour: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", colour)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(l)
	return l


func _button(parent: Node, text: String, chosen: bool = false) -> Button:
	var pal: Dictionary = host.pal
	var b := Button.new()
	b.text = text
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size = Vector2(48, 48)
	var fill: Color = pal["accent"] if chosen else pal["panel"]
	var ink: Color = pal["accent_ink"] if chosen else pal["ink"]
	Look.dress(b, {"normal": Look.box(fill, 10, pal["key_edge"], 1), "hover": Look.box(fill, 10, pal["ink"], 2),
		"pressed": Look.box(fill, 10, pal["ink"], 2), "focus": Look.focus_ring(pal["ink"], 10)}, host.f_bold, 17)
	for item in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color", &"font_hover_pressed_color"]:
		b.add_theme_color_override(item, ink)
	parent.add_child(b)
	return b


func _card(parent: Node) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", Look.box(host.pal["panel"], 12, host.pal["key_edge"], 1))
	parent.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	panel.add_child(v)
	return v


## A square drawn like the ones in the grid, for the pictures and the key of marks.
func _sample(parent: Node, letter: String, fill: Color, mark: String, ring: bool = false) -> void:
	var pal: Dictionary = host.pal
	var b := MarkButton.new()
	b.disabled = true
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.custom_minimum_size = Vector2(40, 40)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var ink: Color = Palette.DARK_ON_CURSOR if fill == pal["cursor"] else pal["ink"]
	var box := Look.box(fill, 6, pal["edge"], 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4.ZERO)
	b.add_theme_stylebox_override("disabled", box)
	b.add_theme_stylebox_override("normal", box)
	b.add_theme_font_override("font", host.f_title)
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_color_override("font_disabled_color", ink)
	b.add_theme_color_override("font_color", ink)
	b.text = letter
	b.set_mark(mark, ink, ring)
	parent.add_child(b)


func _row(parent: Node) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(row)
	return row


func _tabs() -> Array:
	return [["How to play", "help", func() -> void: open_help()], ["Settings", "settings", func() -> void: open_settings()]]


# ── how to play ─────────────────────────────────────────────────────────────
func open_help() -> void:
	_open("help", "Help", _tabs())
	var pal: Dictionary = host.pal
	var steps := [
		["Tap a square and type the word the clue describes.", func(r: HBoxContainer) -> void:
			for letter in ["E", "R", "N"]:
				_sample(r, letter, pal["word"], "")
			_sample(r, "", pal["cursor"], "", true)],
		["Stuck? The eye shows one letter.", func(r: HBoxContainer) -> void:
			_sample(r, "", pal["panel"], "peek")
			_sample(r, "E", pal["word"], "peeked")],
		["Words you needed help with come back sooner.", func(r: HBoxContainer) -> void:
			for letter in ["E", "R", "N", "E"]:
				_sample(r, letter, pal["found"], "found")],
	]
	for i in steps.size():
		var card := _card(content)
		var row := _row(card)
		row.layout_direction = Control.LAYOUT_DIRECTION_LTR  # squares spell English words
		steps[i][1].call(row)
		_label(card, steps[i][0], host.f_ui, 18, pal["ink"])
	_label(content, "Tap a shared square again to change direction.", host.f_ui, 18, pal["ink"])
	_label(content, "Marks", host.f_bold, 19, pal["ink"])
	var marks := _card(content)
	for key in [["E", pal["cursor"], "", true, "The next letter goes here"], ["E", pal["found"], "found", false, "Found"],
			["E", pal["cell"], "peeked", false, "Shown by a peek"], ["E", pal["word"], "wrong", false, "Not right yet"]]:
		var row := _row(marks)
		_sample(row, key[0], key[1], key[2], key[3])
		var text := _label(row, key[4], host.f_ui, 17, pal["ink"])
		text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for key in [["guide", "Field guide"], ["erase", "Erase"], ["peek", "Peek: show one letter"]]:
		var row := _row(marks)
		_sample(row, "", pal["panel"], key[0])
		var text := _label(row, key[1], host.f_ui, 17, pal["ink"])
		text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_label(content, "Why?", host.f_bold, 19, pal["ink"])
	var why := _card(content)
	var word: String = host.last_word
	if word == "":
		_label(why, "Peek or find a word and its note shows here.", host.f_ui, 17, pal["ink"])
	elif _still_open(word):
		# Peeked but not solved: the clue and the group, never the answer.
		var clue := _label(why, Words.clue(word), host.f_ui, 18, pal["ink"])
		clue.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		clue.text_direction = Control.TEXT_DIRECTION_LTR
		_label(why, I18n.t("%d letters · %s") % [word.length(), I18n.t(Words.HABITATS[Words.habitat(word)])], host.f_ui, 16, pal["sub"])
	else:
		_word_block(why, word, "")
	_label(content, "The words and clues are in English.", host.f_ui, 16, pal["sub"])
	_finish()


func _still_open(word: String) -> bool:
	return host.corner.words.any(func(w: Dictionary) -> bool: return w["word"] == word and not w["found"])


func _word_block(parent: Node, word: String, tag: String) -> void:
	var pal: Dictionary = host.pal
	var top := _row(parent)
	var name := _label(top, word, host.f_title, 22, pal["ink"])
	name.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	if tag != "":
		var t := _label(top, tag, host.f_bold, 16, pal["accent"])
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var clue := _label(parent, Words.clue(word), host.f_ui, 17, pal["ink"])
	clue.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	clue.text_direction = Control.TEXT_DIRECTION_LTR
	if Words.note(word) != "":
		var note := _label(parent, Words.note(word), host.f_ui, 16, pal["sub"])
		note.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		note.text_direction = Control.TEXT_DIRECTION_LTR


# ── settings ────────────────────────────────────────────────────────────────
func open_settings() -> void:
	_open("settings", "Settings", _tabs())
	Display.load_settings()
	Feedback.load_settings()
	var card := _card(content)
	_switch(card, "SoundToggle", "Sound", Feedback.sound_on, func(on: bool) -> void:
		Feedback.set_sound(on))
	_switch(card, "VibrationToggle", "Vibration", Feedback.haptics_on, func(on: bool) -> void:
		Feedback.set_haptics(on))
	_switch(card, "MotionToggle", "Reduce motion", host.motion.reduced_motion, func(on: bool) -> void:
		host.motion.reduced_motion = on
		host.persist())
	_switch(card, "LargeTextToggle", "Larger text", Display.large_text, func(on: bool) -> void:
		Display.set_large_text(on))
	_switch(card, "HighContrastToggle", "High contrast", Display.high_contrast, func(on: bool) -> void:
		Display.set_high_contrast(on)
		host.refresh())
	var night := _switch(card, "NightToggle", "Night colours", host.data["look"] == "night", func(on: bool) -> void:
		host.data["look"] = "night" if on else "day"
		host.persist()
		host.rebuild()
		open_settings())
	# The statistics switch (in builds that can send) copies the switch above; the privacy link
	# follows it in every build.
	Telemetry.switch_after(night)
	var language := _button(content, "")
	language.name = "LanguageButton"
	language.text = "%s: %s" % [I18n.t("Language"), I18n.name_of(TranslationServer.get_locale()) if host.data["lang"] != "" else I18n.t("Device language")]
	language.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	language.pressed.connect(func() -> void: open_language())
	var copy := _button(content, "Copy backup")
	copy.name = "CopyBackup"
	copy.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(Save.backup(host.data))
		copy.text = "Backup copied.")
	var restore := _button(content, "Restore from clipboard")
	restore.name = "RestoreBackup"
	var waiting := [""]  # the backup the first press found, until the second press takes it
	restore.pressed.connect(func() -> void:
		if not host.awake():
			return
		if waiting[0] == "":
			var text: String = host.clipboard.call()
			if Save.restore(text).is_empty():
				restore.text = "That is not an Erne Spotter backup."
			else:
				waiting[0] = text
				restore.text = "Press again to replace your notebook."
				host.mute_for_a_moment()
		elif host.adopt_backup(waiting[0]):
			open_settings()
			(content.find_child("RestoreBackup", false, false) as Button).text = "Restored.")
	var notes := _button(content, "Copy field notes")
	notes.name = "CopyNotes"
	notes.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(Save.notes_text(host.data, [I18n.t("Met"), I18n.t("Spotted"), I18n.t("Known")]))
		notes.text = "Notes copied.")
	var others := CrossPromo.recommendations_for(SLUG)
	if not others.is_empty():
		_label(content, "More quiet games", host.f_bold, 19, host.pal["ink"])
		for other in others:
			var b := _button(content, other["name"])
			b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			var url: String = other["url"]
			b.name = "Game_%s" % other["slug"]
			b.pressed.connect(func() -> void: host.open_url.call(url))
	_finish()


func _switch(parent: Node, node_name: String, text: String, on: bool, changed: Callable) -> CheckButton:
	var pal: Dictionary = host.pal
	var b := CheckButton.new()
	b.name = node_name
	b.text = text
	b.button_pressed = on
	b.custom_minimum_size = Vector2(48, 48)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_font_override("font", host.f_ui)
	b.add_theme_font_size_override("font_size", 18)
	Look.dress_switch(b, pal["accent"], pal["key_edge"])
	for item in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color", &"font_hover_pressed_color"]:
		b.add_theme_color_override(item, pal["ink"])
	b.toggled.connect(changed)
	parent.add_child(b)
	return b


# ── language ────────────────────────────────────────────────────────────────
func open_language() -> void:
	_open("language", "Language")
	I18n.attach_fallbacks([host.f_ui, host.f_bold, host.f_title], true)
	var choices: Array = [["", I18n.t("Device language")]]
	choices.append_array(I18n.LANGS)
	for choice in choices:
		var b := _button(content, choice[1], host.data["lang"] == choice[0])
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		var lang: String = choice[0]
		b.pressed.connect(func() -> void:
			host.data["lang"] = lang
			host.persist()
			host.rebuild()
			open_settings())
	_finish()


# ── field guide ─────────────────────────────────────────────────────────────
func open_guide() -> void:
	_open("guide", "Field guide")
	var pal: Dictionary = host.pal
	var records: Dictionary = host.data["records"]
	_label(content, I18n.t("Met %d of %d · known %d") % [Spotter.met(records), Words.count(), Spotter.known(records)], host.f_bold, 18, pal["ink"])
	for key in Words.habitats():
		var list := Words.in_habitat(key)
		var met := list.filter(func(w: String) -> bool: return records.has(w)).size()
		var b := _button(content, "%s\n%s" % [I18n.t(Words.HABITATS[key]), I18n.t("%d of %d met") % [met, list.size()]])
		b.name = "Habitat_" + key
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		b.custom_minimum_size.y = 72
		_progress_bar(b, met, list.size())
		b.pressed.connect(open_habitat.bind(key))
	_finish()


## A thin bar along the foot of a field-guide button: the share of the habitat met.
func _progress_bar(b: Button, met: int, total: int) -> void:
	var track: Color = host.pal["edge"]
	var bar := Control.new()
	bar.name = "Progress"
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_left = 12.0
	bar.offset_right = -12.0
	bar.offset_top = -12.0
	bar.offset_bottom = -6.0
	bar.draw.connect(func() -> void:
		var whole := Rect2(Vector2.ZERO, bar.size)
		bar.draw_style_box(Look.box(track, 3), whole)
		var share := clampf(float(met) / maxf(1.0, float(total)), 0.0, 1.0)
		if share <= 0.0:
			return
		# The fill is the button's own ink, so High contrast darkens or lightens it with the text.
		var w := whole.size.x * share
		var at := Vector2(whole.size.x - w, 0.0) if bar.is_layout_rtl() else Vector2.ZERO
		bar.draw_style_box(Look.box(b.get_theme_color("font_color"), 3), Rect2(at, Vector2(w, whole.size.y))))
	b.add_child(bar)


func level_name(records: Dictionary, word: String) -> String:
	if not records.has(word):
		return I18n.t("Not met yet")
	if Spotter.level(records, word) >= Spotter.KNOWN:
		return I18n.t("Known")
	return I18n.t("Spotted") if int(records[word]["clean"]) > 0 else I18n.t("Met")


func open_habitat(key: String) -> void:
	habitat = key
	_open("habitat", Words.HABITATS[key])
	var pal: Dictionary = host.pal
	var records: Dictionary = host.data["records"]
	var back_button := _button(content, "Back")
	back_button.name = "BackButton"
	back_button.pressed.connect(func() -> void: open_guide())
	var list := Words.in_habitat(key)
	var met := list.filter(func(w: String) -> bool: return records.has(w))
	met.sort()
	for word in met:
		_word_block(_card(content), word, level_name(records, word))
	# Words not met keep their answers to themselves: only the length shows.
	var hidden := list.size() - met.size()
	if hidden > 0:
		_label(content, "%s: %d" % [I18n.t("Not met yet"), hidden], host.f_ui, 17, pal["sub"])
	_finish()


# ── a finished corner ───────────────────────────────────────────────────────
func open_done(results: Array) -> void:
	_open("done", I18n.t("Corner %d done") % int(host.data["corner"]))
	var pal: Dictionary = host.pal
	var bird := ErneArt.new()
	bird.line = pal["ink"]
	bird.custom_minimum_size = Vector2(225, 105)  # 1.5 times its drawn size; it scrolls with the list
	bird.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	content.add_child(bird)
	var tags := {Spotter.CLEAN: "Spotted", Spotter.MISSED: "Back soon", Spotter.PASSED: "Filled by crossings"}
	for result in results:
		_word_block(_card(content), result[0], I18n.t(tags[result[1]]))
	var next := _button(footer, "Next corner", true)
	next.name = "NextCorner"
	next.custom_minimum_size.y = 56
	next.pressed.connect(func() -> void:
		if host.awake():
			close())
	_finish()
