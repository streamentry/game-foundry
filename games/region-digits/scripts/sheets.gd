extends Control
## What lies over the bench: the shelf of panels, the rules with their key, and the settings. One
## sheet of paper at a time, the whole screen, with a way out in the same corner.

const Palette = preload("res://scripts/palette.gd")
const Signs = preload("res://scripts/signs.gd")
const Shelf = preload("res://scripts/shelf.gd")
const Save = preload("res://scripts/save.gd")
const I18n = preload("res://scripts/i18n.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const VENEERS := preload("res://assets/veneers.jpg")
const GUARD_MS := 350
const PER_ROW := 6

var app  # the main screen
var kind := ""  # "", "help", "shelf", "settings"
var column: VBoxContainer
var close_button: Button
var drawer := 0
var _opened := 0
var _return_to: Control


func _init(owner_screen) -> void:
	app = owner_screen
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func is_open() -> bool:
	return kind != ""


## A second tap meant for the bench must not choose anything here.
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
	app.ground.color = Palette.FELT
	app.refresh()
	if is_instance_valid(_return_to) and _return_to.is_inside_tree():
		_return_to.grab_focus()


func _open(new_kind: String, heading: String) -> void:
	var back := _return_to if kind != "" else get_viewport().gui_get_focus_owner()
	close()
	_return_to = back
	kind = new_kind
	_opened = Time.get_ticks_msec()
	mouse_filter = Control.MOUSE_FILTER_STOP
	app.frame.visible = false
	# The whole screen turns to paper, under the notch and the home bar as well.
	app.ground.color = Palette.PAPER
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	var side := maxi(16, int((app.size.x - 620.0) / 2.0))
	for s in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + s, side)
	margin.add_theme_constant_override("margin_top", 10)
	add_child(margin)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 8)
	margin.add_child(stack)
	var top := HBoxContainer.new()
	stack.add_child(top)
	var title: Label = app.label(heading, app.f_title, 27, Palette.INK)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(title)
	close_button = app.sign_button("close", "Close", Vector2(48, 48))
	close_button.pressed.connect(func() -> void:
		if not guarded():
			close())
	top.add_child(close_button)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(scroll)
	column = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 12)
	# A little air between the paper's text and the scroll bar.
	var air := MarginContainer.new()
	air.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	air.add_theme_constant_override("margin_right", 8)
	scroll.add_child(air)
	air.add_child(column)
	# A drag that starts on a button must still scroll the sheet.
	column.child_entered_tree.connect(_let_drags_through)
	(func() -> void:
		if is_instance_valid(close_button) and close_button.is_inside_tree():
			close_button.grab_focus()).call_deferred()


func _let_drags_through(node: Node) -> void:
	if node is BaseButton:
		(node as BaseButton).mouse_filter = Control.MOUSE_FILTER_PASS


func _text(words: String, px: int = 17, bold: bool = false, color: Color = Palette.INK) -> Label:
	var l: Label = app.label(words, app.f_bold if bold else app.f_ui, px, color)
	column.add_child(l)
	return l


func _button(words: String, action: Callable, main: bool = false) -> Button:
	var b: Button = app.key_button(words, main)
	b.pressed.connect(func() -> void:
		if not guarded():
			action.call())
	column.add_child(b)
	return b


func _foot() -> void:
	var gap := Control.new()
	gap.custom_minimum_size.y = 16
	column.add_child(gap)


# --- the shelf ---

func shelf(which: int) -> void:
	drawer = which
	_open("shelf", I18n.t("Panels"))
	var today: String = app.today_key()
	var daily := _button(I18n.t("Today's panel"), app.open_panel.bind(today), true)
	if Save.state_of(app.data, today) == "done":
		daily.draw.connect(func() -> void: Signs.draw(daily, "tick", Vector2(28, daily.size.y / 2.0), 11, Palette.PAPER))
		daily.accessibility_name = I18n.t("Today's panel") + ", " + I18n.t("finished")
	var earlier := Save.open_daily(app.data, today)
	if earlier != "":
		_button(I18n.t("Panel of %s") % earlier.trim_prefix("day-"), app.open_panel.bind(earlier))
	var woods := GridContainer.new()
	woods.columns = 2 if Display.large_text else 3  # longer names need the room
	woods.add_theme_constant_override("h_separation", 8)
	woods.add_theme_constant_override("v_separation", 8)
	column.add_child(woods)
	for k in Shelf.DRAWERS:
		woods.add_child(_wood_button(k))
	var panels := GridContainer.new()
	panels.columns = PER_ROW
	panels.add_theme_constant_override("h_separation", 6)
	panels.add_theme_constant_override("v_separation", 6)
	column.add_child(panels)
	for n in Shelf.PER_DRAWER:
		panels.add_child(_panel_button(n))
	if app.bench.begun():
		_button(I18n.t("Start %s over") % app.place_name(), app.start_over)
	_foot()


func _wood_button(k: int) -> Button:
	var b: Button = app.key_button("", false)
	var done := Save.done_in(app.data, k)
	b.custom_minimum_size = Vector2(0, 66)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.text = "%s\n\u2066%d / %d\u2069" % [I18n.t(Shelf.WOODS[k]), done, Shelf.PER_DRAWER]
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.add_theme_font_size_override("font_size", 16)
	var face := StyleBoxTexture.new()
	face.texture = VENEERS
	face.region_rect = Rect2(Vector2(k % 3, k / 3) * 512.0 + Vector2(60, 60), Vector2(300, 180))
	for state in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(state, face)
	b.draw.connect(func() -> void:
		var edge := Rect2(Vector2.ZERO, b.size)
		b.draw_rect(edge.grow(-0.5), Color(Palette.WALNUT, 0.6), false, 1.0)
		if k == drawer:
			b.draw_rect(edge.grow(-2.5), Palette.INK, false, 5.0)
			b.draw_rect(edge.grow(-2.5), Palette.BRASS_LIGHT, false, 2.4))
	b.pressed.connect(func() -> void:
		if not guarded():
			Feedback.play("tap", self)
			shelf(k))
	return b


## A small square of the drawer's wood: pale when untouched, polished with a tick when finished.
func _panel_button(n: int) -> Button:
	var key := Shelf.key_of(drawer, n)
	var state := Save.state_of(app.data, key)
	var b: Button = app.key_button(str(n + 1), false)
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.custom_minimum_size = Vector2(44, 52)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.clip_text = true
	var fill := Palette.BOXWOOD if state == "done" else Palette.PAPER
	var edge := Palette.BRASS if state == "done" else Color(Palette.INK_SOFT, 0.55)
	for s in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(s, Look.box(fill, 6, edge, 2 if state == "done" else 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(2, 2, 2, 12 if state != "raw" else 2)))
	b.draw.connect(func() -> void:
		var foot := Vector2(b.size.x / 2.0, b.size.y - 11)
		if state == "done":
			Signs.draw(b, "tick", foot, 7.5, Palette.RED)
		elif state == "begun":
			for k in 3:
				b.draw_circle(foot + Vector2((k - 1) * 8, 0), 2.2, Palette.INK, true, -1.0, true)
		if key == app.data["at"]:
			b.draw_rect(Rect2(Vector2(2, 2), b.size - Vector2(4, 4)), Palette.INK, false, 2.5))
	var spoken := I18n.t("Panel %d") % (n + 1)
	b.accessibility_name = spoken + ("" if state == "raw" else ", " + I18n.t("finished" if state == "done" else "begun"))
	b.pressed.connect(func() -> void:
		if not guarded():
			app.open_panel(key))
	return b


# --- rules and key ---

func help() -> void:
	_open("help", I18n.t("How to play"))
	if app.why != "":
		_text(I18n.t("Why that hint?"), 20, true)
		_text(app.why)
	_picture("piece", I18n.t("A piece of three squares holds 1, 2 and 3. A piece of five holds 1 to 5."), 92)
	_picture("apart", I18n.t("Equal digits never touch, not even at a corner."), 92)
	_picture("polish", I18n.t("A finished piece is polished. Polish every piece."), 92)
	_text(I18n.t("Signs"), 20, true)
	_picture("inlay", I18n.t("Inlaid: this digit was there from the start"))
	_picture("crack", I18n.t("Zigzag: this digit breaks a rule"))
	_picture("frame", I18n.t("Frame: the square you chose, or the hint's"))
	_picture("dashes", I18n.t("Dashes and letters: the squares that prove the hint"))
	_picture("ring", I18n.t("Ring: the same digit as the one you chose"))
	_picture("undo", I18n.t("Undo"))
	_picture("erase", I18n.t("Erase"))
	_picture("notes", I18n.t("Notes: small digits for what could fit"))
	_picture("hint", I18n.t("Hint: where to look, then the digit"))
	_picture("drawers", I18n.t("Panels: 180 in six drawers, and one for today"))
	if app.why == "":
		_text(I18n.t("Why that hint?"), 20, true)
		_text(I18n.t("Ask for a hint, then come here to read why."))
	_button(I18n.t("Settings"), func() -> void:
		app.settings_note = ""
		settings())
	_foot()


func _picture(which: String, words: String, wide: int = 48) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var art := Control.new()
	art.layout_direction = Control.LAYOUT_DIRECTION_LTR
	art.custom_minimum_size = Vector2(wide, 64 if wide > 48 else 42)
	art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	art.draw.connect(func() -> void: _draw_picture(art, which))
	row.add_child(art)
	var l: Label = app.label(words, app.f_ui, 17, Palette.INK)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(l)
	column.add_child(row)


func _square(art: Control, at: Vector2, side: float, wood: int, digit: String, pale: bool = false) -> void:
	art.draw_texture_rect_region(VENEERS, Rect2(at, Vector2(side, side)), Rect2(Vector2(wood % 3, wood / 3) * 512.0 + Vector2(40, 40), Vector2(90, 90)), Color.WHITE if pale else Palette.POLISH)
	if pale:
		art.draw_rect(Rect2(at, Vector2(side, side)), Palette.VEIL)
	art.draw_rect(Rect2(at, Vector2(side, side)), Color(Palette.WALNUT, 0.5), false, 1.0)
	if digit != "":
		var px := int(side * 0.62)
		var wide: float = app.f_bold.get_string_size(digit, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		art.draw_string(app.f_bold, at + Vector2((side - wide) / 2.0, side / 2.0 + px * 0.36), digit, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Palette.INK)


func _draw_picture(art: Control, which: String) -> void:
	var mid := art.size / 2.0
	match which:
		"piece":
			for k in 3:
				_square(art, Vector2([8, 8, 36][k], [4, 32, 32][k]), 28, 1, str(k + 1), true)
			art.draw_polyline(PackedVector2Array([Vector2(8, 4), Vector2(36, 4), Vector2(36, 32), Vector2(64, 32), Vector2(64, 60), Vector2(8, 60), Vector2(8, 4)]), Palette.WALNUT, 3.0)
		"apart":
			for k in 4:
				_square(art, Vector2(18 + (k % 2) * 28, 4 + (k / 2) * 28), 28, [0, 3][k % 2], ["2", "", "", "2"][k], true)
			Signs.crack(art, Vector2(23, 28), 18)
			Signs.crack(art, Vector2(51, 56), 18)
		"polish":
			_square(art, Vector2(4, 12), 40, 1, "1", true)
			_square(art, Vector2(50, 12), 40, 1, "1")
			for k in 2:
				art.draw_line(Vector2(54 + k * 6, 26), Vector2(64 + k * 6, 16), Color(1, 0.97, 0.86, 0.75), 2.5, true)
		"inlay":
			_square(art, mid - Vector2(19, 19), 38, 0, "", true)
			Signs.inlay(art, mid, 14)
			art.draw_string(app.f_bold, mid + Vector2(-6, 7), "4", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Palette.INK)
		"crack":
			_square(art, mid - Vector2(19, 19), 38, 0, "3", true)
			Signs.crack(art, mid + Vector2(-11, 13), 22)
		"frame":
			_square(art, mid - Vector2(19, 19), 38, 0, "", true)
			art.draw_rect(Rect2(mid - Vector2(16, 16), Vector2(32, 32)), Palette.INK, false, 5.0)
			art.draw_rect(Rect2(mid - Vector2(16, 16), Vector2(32, 32)), Palette.BRASS_LIGHT, false, 2.6)
		"dashes":
			_square(art, mid - Vector2(19, 19), 38, 0, "", true)
			Signs.dashes(art, Rect2(mid - Vector2(15, 15), Vector2(30, 30)), Palette.INK, 2.5)
		"ring":
			_square(art, mid - Vector2(19, 19), 38, 0, "5", true)
			art.draw_arc(mid, 16, 0, TAU, 40, Palette.INK, 1.8, true)
		_:
			Signs.draw(art, which, mid, 14, Palette.INK)


# --- settings ---

func settings() -> void:
	_open("settings", I18n.t("Settings"))
	if app.settings_note != "":
		_text(app.settings_note, 17, true).name = "Note"
	var still := CheckButton.new()
	still.text = "Reduce motion"
	still.button_pressed = app.data["still"]
	still.custom_minimum_size.y = 46
	still.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	still.add_theme_font_override("font", app.f_ui)
	still.add_theme_font_size_override("font_size", 17)
	for item in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color", "font_focus_color"]:
		still.add_theme_color_override(item, Palette.INK)
	for side in ["", "_mirrored"]:
		still.add_theme_icon_override("checked" + side, _switch(true, side != ""))
		still.add_theme_icon_override("unchecked" + side, _switch(false, side != ""))
	still.toggled.connect(app.set_still)
	column.add_child(still)
	# Sound, vibration, larger text and high contrast come after it, then the statistics switch.
	Feedback.attach_toggles(self)
	_text(I18n.t("Language"), 17, true)
	column.add_child(_languages())
	_button(I18n.t("Copy a backup"), app.copy_backup)
	_button(I18n.t("Restore from the clipboard"), app.restore_backup)
	_text("GFS Didot, Commissioner, Noto Sans: SIL Open Font License.", 16, false, Palette.INK_SOFT).auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_foot()


## A switch whose state shows by fill and by side, not by a shade of gray.
static func _switch(on: bool, mirrored: bool) -> Texture2D:
	var x := 33 if on != mirrored else 15
	var ink := "#" + Palette.INK.to_html(false)
	var svg := "<svg xmlns='http://www.w3.org/2000/svg' width='48' height='28'><rect x='2' y='2' width='44' height='24' rx='12' fill='%s' stroke='%s' stroke-width='2'/><circle cx='%d' cy='14' r='8' fill='%s'/></svg>" \
		% [("#" + Palette.WALNUT.to_html(false)) if on else "none", ink, x, ("#" + Palette.BRASS_LIGHT.to_html(false)) if on else ink]
	var image := Image.new()
	image.load_svg_from_string(svg, 3.0)
	var out := ImageTexture.create_from_image(image)
	out.set_size_override(Vector2i(48, 28))
	return out


func _languages() -> OptionButton:
	var pick := OptionButton.new()
	pick.custom_minimum_size.y = 48
	pick.fit_to_longest_item = false
	pick.add_theme_font_override("font", app.f_ui)
	pick.add_theme_font_size_override("font_size", 17)
	pick.accessibility_name = I18n.t("Language")
	pick.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	pick.add_item(I18n.t("Device language"))
	var now := 0
	for i in I18n.LANGS.size():
		pick.add_item(I18n.LANGS[i][1])
		if I18n.LANGS[i][0] == app.data["lang"]:
			now = i + 1
	pick.select(now)
	pick.item_selected.connect(func(i: int) -> void:
		app.set_language("" if i == 0 else String(I18n.LANGS[i - 1][0])))
	app.dress(pick, Palette.BOXWOOD, Palette.INK)
	pick.add_theme_constant_override("modulate_arrow", 1)
	pick.get_popup().add_theme_font_override("font", app.f_ui)
	pick.get_popup().add_theme_font_size_override("font_size", 18)
	return pick
