extends RefCounted
## Sheets for Ledger: the Pages chooser, the Menu (ledger book, how to play, settings)
## and the balanced summary card. Reads and writes state through `g` (main.gd); owns
## only sheet nodes.
const P = preload("res://scripts/palette.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Book = preload("res://scripts/book.gd")
const MonthStrip = preload("res://scripts/month_strip.gd")
const HelpSheet = preload("res://scripts/help_sheet.gd")

var g: Control
var sheet_layer: Control


func _init(owner: Control) -> void:
	g = owner


func close_all() -> void:
	for c in sheet_layer.get_children():
		sheet_layer.remove_child(c)
		c.queue_free()
	sheet_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _on_dim_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		close_all()


func _sheet(bottom: bool, animate: bool = true) -> VBoxContainer:
	close_all()
	sheet_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(P.NAVY, 0.38)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(_on_dim_input)
	sheet_layer.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.box(P.SHEET, 16, P.LEDGER, 2, P.SHADOW, 22, Vector2(0, 8), Vector4(18, 18, 18, 18)))
	if bottom:
		panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
		panel.offset_left = 10
		panel.offset_right = -10
		panel.offset_bottom = -10
	else:
		panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
		panel.grow_vertical = Control.GROW_DIRECTION_BOTH
		panel.custom_minimum_size = Vector2(minf(g.get_viewport_rect().size.x - 32, 400), 0)
	sheet_layer.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	if animate and not g.reduced_motion and g.is_inside_tree():
		panel.modulate.a = 0.0
		g.create_tween().tween_property(panel, "modulate:a", 1.0, 0.18)
	return v


func _caps(parent: Node, text: String) -> Label:
	var l := Look.label(parent, text, g.f_ui_bold, 16, P.GREY_INK)
	l.uppercase = true
	return l


## Choose today's page, resume an unfinished practice page, or start a new practice page.
func open_pages(animate: bool = true) -> void:
	var v := _sheet(true, animate)
	Look.label(v, "Choose a page", g.f_serif_bold, 28, P.NAVY)
	var today_text := "Today's page · %s" % P.DIFFICULTY_NAMES[g.daily_difficulty()]
	g.btn(v, today_text, _run.bind("open_today"), "primary" if g.is_daily_page() else "plain", false, 18)
	if g.resumable_practice():
		g.btn(v, "Keep going · %s practice" % P.DIFFICULTY_NAMES[g.last_practice_difficulty()],
			_run.bind("resume_practice"), "plain", false, 18)
	_caps(v, "New practice page")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	for d in P.DIFFICULTY_NAMES.size():
		g.btn(row, P.DIFFICULTY_NAMES[d], _new_practice.bind(d), "plain", false, 17)
	g.btn(v, "Close", close_all, "plain", false, 18)


func open_menu(animate: bool = true) -> void:
	var v := _sheet(true, animate)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(0, minf(g.get_viewport_rect().size.y * 0.72, 620.0))
	v.add_child(sc)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 12)
	sc.add_child(inner)
	Look.label(inner, "Ledger", g.f_serif_bold, 28, P.NAVY)
	_caps(inner, "The ledger book")
	var book: Array = g.ledger
	Look.label(inner, "Balanced pages: Gentle %d · Standard %d · Tough %d" % [book[0], book[1], book[2]],
		g.f_ui_bold, 17, P.NAVY)
	for line in _ribbon_lines():
		Look.label(inner, line, g.f_ui, 17, P.NAVY)
	_month_section(inner)
	_caps(inner, "How to play")
	Look.label(inner, P.HOW_TO, g.f_ui, 17, P.NAVY)
	g.btn(inner, "Replay tips", _run.bind("replay_tips"), "plain", false, 17)
	_caps(inner, "Settings")
	var rm := CheckButton.new()
	rm.text = "Reduce motion"
	rm.name = "ReduceMotionToggle"
	rm.button_pressed = g.reduced_motion
	rm.add_theme_font_override("font", g.f_ui_bold)
	rm.add_theme_font_size_override("font_size", 18)
	rm.add_theme_color_override("font_color", P.NAVY)
	rm.custom_minimum_size.y = 48
	Look.dress_switch(rm, P.LEDGER, P.GREY_INK, P.SHEET)
	rm.toggled.connect(g.set_reduced_motion)
	inner.add_child(rm)
	Feedback.attach_toggles(g)
	if not g.is_done():
		g.btn(inner, "Clear this page", _run.bind("clear_page"), "plain", false, 17)
	Look.label(inner, P.PRIVACY, g.f_ui, 16, P.GREY_INK)
	g.btn(v, "Close", close_all, "plain", false, 18)


## The "?" sheet: rules in three drawn steps, a key to every mark, and the last hint's
## reason. Closing it returns focus to the "?" button.
func open_help(animate: bool = true) -> void:
	var v := _sheet(true, animate)
	var sc := ScrollContainer.new()
	sc.name = "HelpScroll"
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(0, minf(g.get_viewport_rect().size.y * 0.72, 620.0))
	v.add_child(sc)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 12)
	sc.add_child(inner)
	HelpSheet.fill(inner, g, g.last_why)
	var close: Button = g.btn(v, "Close", close_help, "plain", false, 18)
	close.name = "HelpClose"
	close.grab_focus()


func close_help() -> void:
	close_all()
	if g.help_btn != null and g.help_btn.is_visible_in_tree():
		g.help_btn.grab_focus()


## The card that follows a balanced page. The stamp has already played on the sheet.
func open_summary(animate: bool = true) -> void:
	# Bottom sheet, so the BALANCED stamp on the page stays visible above it.
	var v := _sheet(true, animate)
	v.name = "SummaryCard"
	Look.label(v, "Page balanced", g.f_serif_bold, 30, P.NAVY)
	var help := "with help" if g.helped else "no help"
	Look.label(v, "%s · %s" % [P.DIFFICULTY_NAMES[g.puzzle_difficulty()], help], g.f_ui_bold, 18, P.NAVY)
	if g.ribbon_earned > 0:
		_ribbon_row(v, g.ribbon_earned)
	var book: Array = g.ledger
	Look.label(v, "Ledger book: Gentle %d · Standard %d · Tough %d" % [book[0], book[1], book[2]], g.f_ui, 16, P.GREY_INK)
	g.btn(v, "Next page", _run.bind("next_page"), "primary", true, 20)
	g.btn(v, "Keep this page", close_all, "plain", false, 18)


## The ribbon tab and its line, shown on the page that crossed a milestone.
func _ribbon_row(v: Node, milestone: int) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	var tab := Control.new()
	tab.custom_minimum_size = Vector2(22, 30)
	tab.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	tab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tab.draw.connect(_draw_ribbon.bind(tab))
	row.add_child(tab)
	var line := Look.label(row, "Your ledger book reaches %d balanced pages. A new ribbon." % milestone,
		g.f_ui_bold, 17, P.NAVY)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL


## A LEDGER tab with a V-cut bottom.
func _draw_ribbon(tab: Control) -> void:
	var w := tab.size.x
	var h := tab.size.y
	tab.draw_colored_polygon(PackedVector2Array([
		Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(w * 0.5, h * 0.72), Vector2(0, h),
	]), P.LEDGER)


## Ribbon status for the menu's ledger book, as lines of text.
func _ribbon_lines() -> Array:
	var total: int = Book.total(g.ledger)
	if total == 0:
		return ["Your first ribbon comes at 10 balanced pages."]
	var out: Array = []
	var earned: Array = Book.earned(total)
	if not earned.is_empty():
		var names := PackedStringArray()
		for m in earned:
			names.append(str(m))
		out.append("Ribbons: " + " · ".join(names))
	var next := Book.next_milestone(total)
	if next < 0:
		out.append("Every ribbon is in the book.")
	else:
		out.append("Next ribbon at %d pages · %d to go" % [next, next - total])
	return out


## Today's pages this month: a caps heading, one square per day, and the count.
func _month_section(inner: VBoxContainer) -> void:
	var today := Time.get_date_dict_from_system()
	var year := int(today["year"])
	var month := int(today["month"])
	var days_in := Book.days_in_month(year, month)
	var ticks: Array = g.book_month_days()
	_caps(inner, "Today's pages this month")
	var strip := MonthStrip.new()
	strip.days_in = days_in
	strip.ticked = ticks
	strip.today = int(today["day"])
	strip.font = g.f_ui
	strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.accessibility_name = "Today's pages balanced this month: %d of %d days" % [ticks.size(), days_in]
	inner.add_child(strip)
	strip.refresh()
	Look.label(inner, "Today's pages balanced this month: %d" % ticks.size(), g.f_ui, 17, P.NAVY)


func _run(method: String) -> void:
	close_all()
	g.call(method)


func _new_practice(d: int) -> void:
	close_all()
	g.new_practice(d)
