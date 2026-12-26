extends Control
## The pages over the game: "?" (rules, key, last hint) and Menu (journey, today's board, switches),
## with two pages behind the Menu: the lane map and the languages. One is open at a time; Back goes
## one page back, and closing puts focus back where it was.
signal closed
signal ladder_chosen(index: int)
signal language_chosen(code: String)

const Look = preload("res://scripts/look.gd")
const HelpIcon = preload("res://scripts/help_icon.gd")
const SafeArea = preload("res://scripts/safe_area.gd")
const TouchScroll = preload("res://scripts/touch_scroll.gd")
const I18n = preload("res://scripts/i18n.gd")
const LaneMap = preload("res://scripts/lane_map.gd")
const BestClimbs = preload("res://scripts/best_climbs.gd")
const Milestones = preload("res://scripts/milestones.gd")
const Factory = preload("res://scripts/level_factory.gd")
const PRIVACY_URL := "https://runlumi.app/games/privacy/"
const SUPPORT_URL := "https://runlumi.app/games/word-ladder-lane/"
const STEPS := [
	["tile", "Tap the letter you want to change."],
	["wheel", "Turn the wheel to a new letter."],
	["climb", "Press Climb. Any word in the game's list takes you one rung up."],
]
const KEY := [
	["flag", "The goal. Get there before the free rungs run out."],
	["rung", "A bare rung is a step you can still take."],
	["plank", "A plank is a word you have climbed. START is at the foot."],
	["changed", "A red plate marks the letter that changed."],
	["match", "A light plate on the goal: this letter already fits."],
]

var help: Control
var menu: Control
var map_page: Control
var languages: Control
var lane_map: LaneMap
var language_buttons: Dictionary = {}   ## locale (or "") -> Button, while the list is open
var current_language := ""
## Opens a web address; tests replace it.
var open_url: Callable = OS.shell_open
var why_label: Label
var chapter_label: Label
var badge_label: Label
var daily_label: Label
var previous_button: Button
var next_button: Button
var daily_button: Button
var restart_button: Button
var map_button: Button
var language_button: Button
var share_button: Button
var reduce_toggle: CheckButton
var _back_to: Control


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false


func _ready() -> void:
	help = _sheet("How to climb")
	var column := help.find_child("Column", true, false) as VBoxContainer
	for step in STEPS:
		column.add_child(_line(step[0], step[1], "step"))
	column.add_child(_heading("On the ladder"))
	for mark in KEY:
		column.add_child(_line(mark[0], mark[1], "key"))
	column.add_child(_heading("Why?"))
	why_label = Look.label("", 18, Look.SURFACE_ALT)
	why_label.name = "WhyLabel"
	column.add_child(why_label)
	column.add_child(Look.label("The ladders use English words. A word may stand on a ladder once.", 16, Look.SURFACE_ALT))
	column.add_child(Look.label("Keyboard: arrows choose, letter keys change, Enter climbs, Backspace undoes.", 16, Look.SURFACE_ALT))

	menu = _sheet("Menu")
	column = menu.find_child("Column", true, false) as VBoxContainer
	chapter_label = Look.label("", 18, Look.SURFACE, Look.BOLD)
	badge_label = Look.label("", 16, Look.SURFACE_ALT)
	daily_label = Look.label("", 16, Look.SURFACE_ALT)
	column.add_child(chapter_label)
	column.add_child(badge_label)
	map_button = _entry(column, "All ladders")
	restart_button = _entry(column, "Start this ladder again")
	previous_button = _entry(column, "Previous ladder")
	next_button = _entry(column, "Next ladder")
	daily_button = _entry(column, "Today's board")
	daily_button.accessibility_description = tr("Plays the same board as everyone today. Does not change your progress.")
	column.add_child(daily_label)
	share_button = _entry(column, "Copy challenge")
	column.add_child(_heading("Settings"))
	reduce_toggle = CheckButton.new()
	reduce_toggle.text = "Reduce motion"
	reduce_toggle.accessibility_name = tr("Reduce motion")
	reduce_toggle.custom_minimum_size = Vector2(0, 50)
	reduce_toggle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	reduce_toggle.add_theme_font_size_override("font_size", 18)
	Look.ink(reduce_toggle, Look.SURFACE)
	reduce_toggle.add_theme_stylebox_override("focus", Look.plate(Color.TRANSPARENT, 8, 3, Look.ACCENT))
	reduce_toggle.add_theme_icon_override("checked", preload("res://assets/art/switch-on.svg"))
	reduce_toggle.add_theme_icon_override("unchecked", preload("res://assets/art/switch-off.svg"))
	column.add_child(reduce_toggle)
	language_button = _entry(column, "Language")
	language_button.pressed.connect(open_languages)
	_entry(column, "Privacy policy").pressed.connect(func() -> void: open_url.call(PRIVACY_URL))
	_entry(column, "Help and contact").pressed.connect(func() -> void: open_url.call(SUPPORT_URL))
	column.add_child(Look.label("No ads, no account. Plays offline. Sends anonymous usage statistics (you can switch this off).", 16, Look.SURFACE_ALT))
	map_page = _sheet("All ladders")
	column = map_page.find_child("Column", true, false) as VBoxContainer
	column.add_child(Look.label("A star marks a ladder climbed in the fewest steps.", 16, Look.SURFACE_ALT))
	lane_map = LaneMap.new()
	lane_map.ladder_chosen.connect(func(index: int) -> void: ladder_chosen.emit(index))
	column.add_child(lane_map)
	languages = _sheet("Language")


func _entry(column: VBoxContainer, text: String, variant := "tool") -> Button:
	var item := Look.button(text, func() -> void: pass, variant)
	item.alignment = HORIZONTAL_ALIGNMENT_LEFT
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var box := (item.get_theme_stylebox(state) as StyleBoxFlat).duplicate() as StyleBoxFlat
		box.content_margin_left = 16
		box.content_margin_right = 16
		item.add_theme_stylebox_override(state, box)
	column.add_child(item)
	return item


func _heading(text: String) -> Label:
	var item := Look.label(text, 22, Look.SURFACE, Look.SERIF)
	return item


func _line(kind: String, text: String, group: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.add_child(HelpIcon.new(kind))
	var words := Look.label(text, 18)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(words)
	row.accessibility_name = tr(text)
	row.name = "%s_%s" % [group, kind]
	return row


func _sheet(title: String) -> Control:
	var page := ColorRect.new()
	page.color = Look.GROUND
	page.mouse_filter = Control.MOUSE_FILTER_STOP
	page.visible = false
	add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var inside := Control.new()
	inside.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(inside)
	inside.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	SafeArea.attach(inside)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.follow_focus = true
	TouchScroll.attach(scroll)
	inside.add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.name = "Margin"
	scroll.add_child(margin)
	var fit := func() -> void:
		var side := maxi(20, int((scroll.size.x - 560.0) / 2.0))   # a readable column on a tablet
		for token in [["margin_left", side], ["margin_right", side], ["margin_top", 12], ["margin_bottom", 28]]:
			margin.add_theme_constant_override(token[0], token[1])
	scroll.resized.connect(fit)
	fit.call()
	var column := VBoxContainer.new()
	column.name = "Column"
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)
	var head := HBoxContainer.new()
	var name_label := Look.label(title, 26, Look.SURFACE, Look.SERIF)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(name_label)
	var close_button := Look.button("Back", back, "primary")
	close_button.name = "Close"
	close_button.autowrap_mode = TextServer.AUTOWRAP_OFF
	close_button.custom_minimum_size = Vector2(96, 50)
	head.add_child(close_button)
	column.add_child(head)
	return page


func is_open() -> bool:
	return visible


func open(page: Control, from: Control) -> void:
	_back_to = from
	visible = true
	_show_page(page)
	(page.find_child("Close", true, false) as Button).grab_focus(true)


func _show_page(page: Control) -> void:
	for each in [help, menu, map_page, languages]:
		(each as Control).visible = each == page
	for scroll in page.find_children("*", "ScrollContainer", true, false):
		(scroll as ScrollContainer).scroll_vertical = 0


## The journey, opened at the ladder the player stands on.
func open_map(current: int, unlocked: int) -> void:
	var pars := PackedInt32Array()
	for ladder in Factory.LADDERS:
		pars.append(int(ladder["par"]))
	Milestones.solved_count()   # loads the shared record that `_solved` holds
	lane_map.show_map(current, unlocked, Factory.COUNT, Milestones._solved, pars, BestClimbs.steps_for)
	_show_page(map_page)
	_go_to(map_page, lane_map.current_button())


## Every language in its own words. The list needs fonts for every script, so it is built when opened.
func open_languages() -> void:
	I18n.attach_fallbacks([I18n.BODY, Look.BOLD, Look.SERIF], true)
	var column := languages.find_child("Column", true, false) as VBoxContainer
	for old in language_buttons.values():
		column.remove_child(old)
		old.queue_free()
	language_buttons.clear()
	_add_language(column, "", I18n.t("Device language"))
	for pair in I18n.offered():
		_add_language(column, pair[0], pair[1])
	_show_page(languages)
	_go_to(languages, language_buttons[current_language])


func _add_language(column: VBoxContainer, code: String, caption: String) -> void:
	var on := code == current_language
	var item := _entry(column, caption, "primary" if on else "tool")
	item.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED   # a language keeps its own name
	item.accessibility_name = caption
	if on:
		item.text = "•  " + caption
		item.accessibility_description = I18n.t("Selected")
	item.pressed.connect(func() -> void: language_chosen.emit(code))
	language_buttons[code] = item


## Focus on `item`, scrolled into the middle of its page once the page has its size.
func _go_to(page: Control, item: Control) -> void:
	item.grab_focus(true)
	await get_tree().process_frame
	if not is_instance_valid(item) or not item.is_visible_in_tree():
		return
	var scroll := page.find_children("*", "ScrollContainer", true, false)[0] as ScrollContainer
	var middle := item.get_global_rect().get_center().y - scroll.get_global_rect().get_center().y
	scroll.scroll_vertical += int(middle)


## One page back: the map and the languages belong to the Menu.
func back() -> void:
	if map_page.visible or languages.visible:
		var from := map_button if map_page.visible else language_button
		_show_page(menu)
		from.grab_focus(true)
	else:
		close()


func close() -> void:
	if not visible:
		return
	visible = false
	for each in [help, menu, map_page, languages]:
		(each as Control).visible = false
	closed.emit()
	if is_instance_valid(_back_to) and _back_to.is_visible_in_tree():
		_back_to.grab_focus(true)
