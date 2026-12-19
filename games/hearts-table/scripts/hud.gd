extends RefCounted
## Hearts Table heads-up display: header ("?" and Menu), four score plaques with
## this hand's haul, seat chips around the table, the hearts-broken badge, the
## pass arrow, the status line and the action row (Undo, Hint, main key). Builds
## once; render() only updates. Reads the host's state; changes it only through
## the host's methods.

const R = preload("res://scripts/rules.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Pips = preload("res://scripts/pips.gd")
const TableLayout = preload("res://scripts/table.gd")
const I18n = preload("res://scripts/i18n.gd")
const Display = preload("res://scripts/kit/display.gd")

const FELT := Color("#3A1D29")
const ON_FELT := Color("#F7ECEF")
const IVORY := Color("#FBF7EE")
const INK := Color("#2A1F24")
const ROSE := Color("#B3263F")
const KEY := Color("#E9A46A")
const KEY_EDGE := Color("#8A4A23")
const GOLD := Color("#F0C05A")
const GOLD_EDGE := Color("#9A7419")
const CHIP := Color("#55293A")
const CHIP_EDGE := Color("#7A4560")
const LEAD_EDGE := Color("#C99A2E")
const SHADOW := Color(0, 0, 0, 0.35)

var host = null
var built := false
var title_sub: Label
var help_btn: Button
var menu_btn: Button
var plaques: Array = []  # per seat {box, name, num, haul}
var chips: Array = [null, null, null, null]  # seats 1-3 {box, name}
var heart_badge: Control
var pass_arrow: Control
var status: Label
var undo_btn: Button
var hint_btn: Button
var key_btn: Button


func _init(h) -> void:
	host = h


func _ghost_button(text: String, a11y: String, w: float, max_w: float = 124.0) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = a11y
	b.custom_minimum_size = Vector2(w, 48)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# The button grows to fit its word (up to max_w), so "メニュー" never breaks mid-word;
	# anything longer wraps inside the button instead of widening the page.
	var fs := 18
	var text_w: float = (host.f_ui_bold as Font).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if text_w + 26.0 > max_w:
		fs = 16  # one step down, never below the 16 px floor
		text_w = (host.f_ui_bold as Font).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	b.custom_minimum_size.x = clampf(ceilf(text_w) + 26.0, w, maxf(w, max_w))
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Look.dress(b, {"normal": Look.box(Color(0, 0, 0, 0), 24, ON_FELT.darkened(0.25), 2),
		"hover": Look.box(CHIP, 24, ON_FELT, 2), "pressed": Look.box(GOLD, 24, GOLD_EDGE, 2),
		"disabled": Look.box(Color(0, 0, 0, 0), 24, ON_FELT.darkened(0.6), 2),
		"focus": Look.focus_ring(GOLD, 24), "ink": ON_FELT, "ink_disabled": ON_FELT.darkened(0.45)}, host.f_ui_bold, fs)
	return b


func build_header(page: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", -2)
	row.add_child(titles)
	var title := Look.label(titles, I18n.t("Hearts Table"), host.f_title, 28, ON_FELT)
	title.accessibility_name = I18n.t("Hearts Table")
	title_sub = Look.label(titles, "", host.f_ui, 16, ON_FELT.darkened(0.1))
	help_btn = _ghost_button("?", I18n.t("Help"), 48)
	help_btn.add_theme_font_override("font", host.f_title)
	help_btn.add_theme_font_size_override("font_size", 24)
	help_btn.pressed.connect(func() -> void:
		host.motion.press(help_btn)
		host.sheets.open_help())
	row.add_child(help_btn)
	menu_btn = _ghost_button(I18n.t("Menu"), I18n.t("Open menu"), 84, 136)
	menu_btn.pressed.connect(func() -> void:
		host.motion.press(menu_btn)
		host.sheets.open_menu())
	row.add_child(menu_btn)


func build_scores(page: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	page.add_child(row)
	for s in 4:
		var box := PanelContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_theme_stylebox_override("panel", _plaque_style(false))
		row.add_child(box)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", -2)
		box.add_child(v)
		var name_l := Look.label(v, host.seat_name(s), host.f_ui_bold, 16, INK, HORIZONTAL_ALIGNMENT_CENTER, false)
		# A long seat name in some languages ends in "…" rather than widening the row;
		# the score's spoken name always says it in full.
		name_l.clip_text = true
		name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name_l.custom_minimum_size.x = 1
		# The crescent floats in the name row's right corner, so showing it never moves the name.
		var moon := MoonMark.new()
		moon.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
		moon.offset_left = -18
		moon.offset_right = -2
		moon.offset_top = -8
		moon.offset_bottom = 8
		moon.accessibility_name = I18n.t("Moon: may shoot the moon")
		moon.visible = false
		name_l.add_child(moon)
		var num := Look.label(v, "0", host.f_num, 26, INK, HORIZONTAL_ALIGNMENT_CENTER, false)
		var haul := Pips.new()
		haul.ink = INK
		haul.rose = ROSE
		haul.font = host.f_ui_bold
		v.add_child(haul)
		plaques.append({"box": box, "name": name_l, "num": num, "haul": haul, "moon": moon})


## The lowest score wears a gold border and a thicker edge (shape, not colour alone).
func _plaque_style(leading: bool) -> StyleBox:
	return Look.box(IVORY, 12, LEAD_EDGE if leading else Color("#D9C9CF"), 3 if leading else 1, SHADOW, 6, Vector2(0, 3), Vector4(4, 4, 4, 2))


func build_table(table: Control) -> void:
	var felt := Panel.new()
	felt.add_theme_stylebox_override("panel", Look.box(Color("#4A2635"), 28, Color("#5E3445"), 2, Color(0, 0, 0, 0.25), 10, Vector2(0, 4)))
	felt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	felt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	table.add_child(felt)
	for s in [1, 2, 3]:
		var box := PanelContainer.new()
		box.add_theme_stylebox_override("panel", Look.box(CHIP, 12, CHIP_EDGE, 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(8, 6, 8, 6)))
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.custom_minimum_size = Vector2(TableLayout.CHIP_W, 0)
		table.add_child(box)
		var name_l := Look.label(box, host.seat_name(s), host.f_ui_bold, 16, ON_FELT, HORIZONTAL_ALIGNMENT_CENTER, false)
		# One line always: a name too long for its chip ends in "…" (the plaque names it too).
		name_l.clip_text = true
		name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name_l.custom_minimum_size.x = 1
		chips[s] = {"box": box, "name": name_l}
	heart_badge = HeartBadge.new()
	heart_badge.ink = ON_FELT
	heart_badge.lit = GOLD
	heart_badge.font = host.f_num
	heart_badge.size = Vector2(36, 36)
	table.add_child(heart_badge)
	pass_arrow = PassArrow.new()
	pass_arrow.ink = ON_FELT
	pass_arrow.lit = GOLD
	pass_arrow.size = Vector2(120, 120)
	table.add_child(pass_arrow)
	built = true


func build_status(page: VBoxContainer) -> void:
	status = Look.label(page, "", host.f_ui_bold, 18, ON_FELT, HORIZONTAL_ALIGNMENT_CENTER)
	status.custom_minimum_size.y = 30
	status.accessibility_name = I18n.t("Status")


func build_actions(page: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	undo_btn = _ghost_button(I18n.t("Undo"), I18n.t("Undo"), 84)
	undo_btn.pressed.connect(func() -> void:
		host.motion.press(undo_btn)
		host.undo())
	row.add_child(undo_btn)
	hint_btn = _ghost_button(I18n.t("Hint"), I18n.t("Hint"), 84)
	hint_btn.pressed.connect(func() -> void:
		host.motion.press(hint_btn)
		host.hint())
	row.add_child(hint_btn)
	key_btn = Button.new()
	key_btn.custom_minimum_size = Vector2(0, 52)
	key_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	key_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Look.dress(key_btn, {"normal": Look.key(KEY, 14, KEY_EDGE, 4), "hover": Look.key(KEY.lightened(0.08), 14, KEY_EDGE, 4),
		"pressed": Look.box(KEY_EDGE, 14, KEY_EDGE, 1), "disabled": Look.box(Color("#5A3443"), 14, Color("#5A3443"), 1),
		"focus": Look.focus_ring(ON_FELT, 14), "ink": INK, "ink_disabled": ON_FELT}, host.f_ui_bold, 20)
	key_btn.pressed.connect(func() -> void:
		host.motion.press(key_btn)
		_on_key())
	row.add_child(key_btn)


func _on_key() -> void:
	match host.phase:
		"pass":
			host.confirm_pass()
		"play":
			host.play_selected()
		"hand_end":
			host.next_hand()
		"finished":
			host.new_game()


func render() -> void:
	var phase: String = host.phase
	title_sub.text = I18n.t("Hand %d · to %d") % [host.hand_no, host.target]
	var lo := 999999
	for s in 4:
		lo = mini(lo, int(host.scores[s]))
	var anyone := false
	for s in 4:
		anyone = anyone or int(host.scores[s]) != 0
	# The moon crescent shows only while cards are in play, on the one seat that has every point so far.
	var moon_seat: int = R.moon_watch(host.won) if (phase == "play" or phase == "trick") else -1
	for s in 4:
		var p: Dictionary = plaques[s]
		var leading: bool = anyone and int(host.scores[s]) == lo
		var watched: bool = s == moon_seat
		(p["box"] as PanelContainer).add_theme_stylebox_override("panel", _plaque_style(leading))
		(p["num"] as Label).text = str(host.scores[s])
		(p["num"] as Label).accessibility_name = I18n.t("%s score %d%s%s") % [host.seat_name(s), host.scores[s],
			I18n.t(", lowest") if leading else "", I18n.t(", may shoot the moon") if watched else ""]
		(p["moon"] as Control).visible = watched
		(p["haul"] as Pips).set_state(host.hearts_taken(s), host.queen_taker == s)
	heart_badge.set_broken(host.broken)
	var passing: bool = phase == "pass"
	pass_arrow.visible = passing
	if passing:
		pass_arrow.set_dir(host.pass_dir)
	status.text = host.status_text()
	undo_btn.disabled = not host.can_undo()
	hint_btn.disabled = not ((phase == "pass" or phase == "play") and host.turn == 0)
	key_btn.disabled = false
	match phase:
		"pass":
			var n: int = host.pass_pick.size()
			key_btn.text = I18n.t("Pass %s") % R.pass_word(host.pass_dir) if n == R.PASS_COUNT else I18n.t("Pick %d more") % (R.PASS_COUNT - n)
			key_btn.disabled = n != R.PASS_COUNT
		"play", "trick":
			key_btn.text = I18n.t("Play")
			key_btn.disabled = phase != "play" or host.turn != 0 or host.selected < 0
		"hand_end":
			key_btn.text = I18n.t("Next hand")
		"finished":
			key_btn.text = I18n.t("New game")
	key_btn.accessibility_name = key_btn.text
	_fit_key_text()


## The key button keeps one line where it can: 20 px, then down to the 16 px floor; only
## then does a long translation wrap (two 16 px lines still fit the 52 px button).
func _fit_key_text() -> void:
	var room := key_btn.size.x - 28.0
	if room <= 0.0:
		return
	var f := host.f_ui_bold as Font
	# Larger text scales the 20 px base; the step-down works on the scaled size.
	var scale: float = Display.LARGE_SCALE if Display.large_text else 1.0
	var fs := int(round(20 * scale))
	while fs > 16 and f.get_string_size(key_btn.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
		fs -= 1
	key_btn.set_meta(&"_display_px", maxi(16, int(round(fs / scale))))
	key_btn.add_theme_font_size_override("font_size", fs)


## Round badge: a hollow heart before hearts are broken, a filled gold disc once they are.
class HeartBadge:
	extends Control
	var ink := Color.WHITE
	var lit := Color.YELLOW
	var font: Font = null
	var broken := false

	func set_broken(on: bool) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if on == broken and accessibility_name != "":
			return
		broken = on
		accessibility_name = I18n.t("Hearts broken") if on else I18n.t("Hearts not broken yet")
		tooltip_text = accessibility_name
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 2.0
		if broken:
			draw_circle(c, r, lit)
		draw_arc(c, r, 0, TAU, 32, lit if broken else ink, 2.0, true)
		var f: Font = font if font != null else get_theme_default_font()
		var gs := f.get_string_size("♥", HORIZONTAL_ALIGNMENT_LEFT, -1, 22)
		draw_string(f, c + Vector2(-gs.x * 0.5, 8), "♥", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("#2A1F24") if broken else Color(ink, 0.8))


## The passing direction as a drawn arrow from your seat toward the receiver;
## a hold hand draws a closed ring with a dot (nothing moves).
class PassArrow:
	extends Control
	var ink := Color.WHITE
	var lit := Color.YELLOW
	var dir := -1

	func set_dir(d: int) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if d == dir:
			return
		dir = d
		accessibility_name = I18n.t("Keep your cards this hand") if d == R.HOLD else I18n.t("Pass three cards to %s") % I18n.t(["West", "East", "North"][d])
		tooltip_text = accessibility_name
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 6.0
		draw_arc(c, r, 0, TAU, 40, Color(ink, 0.25), 2.0, true)
		if dir == R.HOLD:
			draw_arc(c, r * 0.5, 0, TAU, 32, lit, 4.0, true)
			draw_circle(c, 5.0, lit)
			return
		# From your seat (bottom) toward the receiver: left, right or across (top).
		var to: Vector2 = [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1)][dir]
		var start := c + Vector2(0, r * 0.65)
		var tip := c + to * r * 0.75
		var mid := c + Vector2(0, r * 0.1) if dir == R.ACROSS else c + Vector2(to.x * r * 0.15, r * 0.25)
		var pts := PackedVector2Array()
		for i in 13:
			var t := i / 12.0
			pts.append(start.lerp(mid, t).lerp(mid.lerp(tip, t), t))
		var back := (pts[10] - tip).normalized()
		var side := Vector2(-back.y, back.x)
		var head := r * 0.32
		# Stop the shaft where the head begins so the tip stays sharp.
		pts[12] = tip + back * head * 0.8
		draw_polyline(pts, lit, maxf(2.5, r * 0.11), true)
		draw_colored_polygon(PackedVector2Array([tip, tip + back * head + side * head * 0.62, tip + back * head - side * head * 0.62]), lit)


## Moon watch: a static crescent (PLUM fill, INK edge, 9.5:1 on IVORY). Drawn, never animated.
## It shows that one player has every point so far and may shoot the moon.
class MoonMark:
	extends Control
	var ink := Color("#2A1F24")
	var fill := Color("#6B2D3E")

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := minf(size.x, size.y) * 0.5 - 1.0
		if r <= 1.0:
			return
		# The bite is a circle of the same radius, offset to the right; the crescent is
		# the outer circle minus that bite, and the outline is traced around both arcs.
		var d := r * 0.55
		var c := size * 0.5 - Vector2((-r + d * 0.5) * 0.5, 0.0)
		var phi := acos(clampf(d * 0.5 / r, -1.0, 1.0))
		var pts := PackedVector2Array()
		for i in 25:
			var t := phi + (TAU - 2.0 * phi) * i / 24.0
			pts.append(c + Vector2(cos(t), sin(t)) * r)
		for i in 25:
			var t2 := PI + phi - 2.0 * phi * i / 24.0
			pts.append(c + Vector2(d, 0.0) + Vector2(cos(t2), sin(t2)) * r)
		draw_colored_polygon(pts, fill)
		pts.append(pts[0])
		draw_polyline(pts, ink, 1.5, true)
