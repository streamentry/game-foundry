extends RefCounted
## Sheets for Pinochle Parlor: the Menu, the melds explainer and the deal summary.
## Each sheet is built fresh when opened. Actions come from main.gd through setup().

const Look = preload("res://scripts/kit/skin.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")

const NAVY_LIFT := Color("#222D4E")
const NAVY_DEEP := Color("#0F1528")
const BRASS := Color("#D3AE63")
const BRASS_EDGE := Color("#8A6D32")
const IVORY := Color("#F1E9D6")
const MUTED := Color("#CFC6B0")
const INK := Color("#1A1A24")
const EDGE := Color("#5E6A8F")
const HOW_TO := "Two-hand practice against the Parlor Host. Melds score once, when the deal starts. Then take 24 tricks. While cards remain in the stock you need not follow suit. Once the stock is empty you must follow suit, beat the lead if you can, and otherwise trump. Ace 11, ten 10, king 4, queen 3, jack 2, nine 0. The last trick adds 10."

var host: Control
var layer: Control
var fonts: Dictionary = {}
var motion = null
var actions: Dictionary = {}


func setup(main: Control, sheet_layer: Control, f: Dictionary, anim, acts: Dictionary) -> void:
	host = main
	layer = sheet_layer
	fonts = f
	motion = anim
	actions = acts


func close() -> void:
	for c in layer.get_children():
		layer.remove_child(c)
		c.queue_free()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE


## A key-shaped button in the Pinochle look. Brass is the primary action.
static func key_button(parent: Node, text: String, cb: Callable, primary: bool, f: Font, anim) -> Button:
	var fill := BRASS if primary else NAVY_LIFT
	var ink := INK if primary else IVORY
	var edge := BRASS_EDGE if primary else EDGE
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 52)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Look.dress(b, {
		"normal": Look.key(fill, 12, edge, 3),
		"hover": Look.key(fill.lightened(0.08), 12, edge, 3),
		"pressed": Look.box(fill.darkened(0.12), 12, edge, 1),
		"disabled": Look.box(NAVY_DEEP, 12, MUTED.darkened(0.25), 1),
		"focus": Look.focus_ring(BRASS, 12),
		"ink": ink, "ink_disabled": MUTED}, f, 18)
	b.pressed.connect(func() -> void:
		anim.press(b)
		cb.call())
	parent.add_child(b)
	return b


func menu(four: bool) -> void:
	var v := _open(true, 560.0)
	Look.label(v, "Pinochle Parlor", fonts["display"], 30, IVORY)
	Look.label(v, HOW_TO, fonts["ui"], 18, IVORY)
	var rm := _switch("Reduce motion", motion.reduced_motion, "ReduceMotionToggle")
	rm.toggled.connect(func(on: bool) -> void:
		actions["reduced"].call(on))
	v.add_child(rm)
	var fc := _switch("Four-colour suits", four, "FourColorToggle")
	fc.toggled.connect(func(on: bool) -> void:
		actions["four"].call(on))
	v.add_child(fc)
	Feedback.attach_toggles(host)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	key_button(row, "New deal", actions["restart"], false, fonts["bold"], motion)
	key_button(row, "Replay tips", actions["tips"], false, fonts["bold"], motion)
	Look.label(v, "No ads, no account. Plays offline. Sends anonymous usage statistics (you can switch this off).", fonts["ui"], 16, MUTED)
	key_button(v, "Close", close, false, fonts["bold"], motion)


func melds(lines: Array, total: int, pending: bool) -> void:
	var v := _open(true, 0.0)
	Look.label(v, "Your melds", fonts["display"], 30, IVORY)
	if lines.is_empty():
		Look.label(v, "No melds this deal.", fonts["ui"], 18, IVORY)
	for line in lines:
		Look.label(v, "• " + String(line), fonts["bold"], 18, IVORY)
	Look.label(v, "Melds score once, when the deal starts. Each one is counted from the cards you were dealt: a trump run, marriages (king and queen of a suit), arounds (all four of one rank), a pinochle (queen of spades and jack of diamonds) and the trump nine.", fonts["ui"], 17, MUTED)
	if pending:
		key_button(v, ("Score melds · %d" % total) if total > 0 else "Start play", actions["score"], true, fonts["bold"], motion)
	else:
		key_button(v, "Close", close, true, fonts["bold"], motion)


## Deal summary: a stamp, the score lines and the primary next action.
func summary(stamp_text: String, stamp_color: Color, title: String, lines: Array) -> void:
	var v := _open(false, 0.0)
	var st := PanelContainer.new()
	st.add_theme_stylebox_override("panel", Look.box(Color(0, 0, 0, 0), 8, stamp_color, 4,
		Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(16, 6, 16, 6)))
	st.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(st)
	var stamp := Look.label(st, stamp_text, fonts["display"], 40, stamp_color, HORIZONTAL_ALIGNMENT_CENTER, false)
	stamp.accessibility_name = stamp_text
	Look.label(v, title, fonts["display"], 26, IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	for line in lines:
		Look.label(v, String(line), fonts["ui"], 18, IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	key_button(row, "Close", close, false, fonts["bold"], motion)
	var nx := key_button(row, "Next deal", actions["next"], true, fonts["bold"], motion)
	nx.grab_focus.call_deferred()
	st.resized.connect(func() -> void:
		st.pivot_offset = st.size / 2.0)
	if not motion.reduced_motion and host.is_inside_tree():
		st.modulate.a = 0.0
		st.scale = Vector2(1.6, 1.6)
		st.rotation_degrees = -10.0
		var tw := host.create_tween().set_parallel(true)
		tw.tween_property(st, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.12)
		tw.tween_property(st, "rotation_degrees", -4.0, 0.32).set_delay(0.12)
		tw.tween_property(st, "modulate:a", 1.0, 0.12).set_delay(0.12)
	else:
		st.rotation_degrees = -4.0


func _switch(text: String, on: bool, node_name: String) -> CheckButton:
	var cb := CheckButton.new()
	cb.text = text
	cb.name = node_name
	cb.button_pressed = on
	cb.add_theme_font_override("font", fonts["bold"])
	cb.add_theme_font_size_override("font_size", 18)
	cb.add_theme_color_override("font_color", IVORY)
	cb.custom_minimum_size.y = 48
	Look.dress_switch(cb, BRASS, EDGE, NAVY_DEEP)
	return cb


## Bottom or centred sheet over a dimmed layer. Tapping the dim closes it.
## A non-zero scroll_h wraps the content in a scroll area for large text.
func _open(bottom: bool, scroll_h: float) -> VBoxContainer:
	close()
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.04, 0.09, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			close())
	layer.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.box(NAVY_LIFT, 18, BRASS, 2,
		Color(0, 0, 0, 0.45), 24, Vector2(0, 8), Vector4(20, 20, 20, 20)))
	var inset: float = SafeArea.insets(host.get_viewport())["bottom"]
	if bottom:
		panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
		panel.offset_left = 10.0
		panel.offset_right = -10.0
		panel.offset_bottom = -(10.0 + inset)
	else:
		panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
		panel.grow_vertical = Control.GROW_DIRECTION_BOTH
		panel.custom_minimum_size = Vector2(minf(host.size.x - 32.0, 380.0), 0.0)
	layer.add_child(panel)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 12)
	if scroll_h > 0.0:
		var sc := ScrollContainer.new()
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.custom_minimum_size = Vector2(0, minf(scroll_h, host.size.y * 0.72))
		panel.add_child(sc)
		sc.add_child(inner)
	else:
		panel.add_child(inner)
	if not motion.reduced_motion and host.is_inside_tree():
		panel.modulate.a = 0.0
		var tw := host.create_tween()
		tw.tween_property(panel, "modulate:a", 1.0, 0.18)
	return inner
