extends RefCounted
## Sheets for Mancala Shore: the shore settings Menu (switches, the next game's
## neighbour and pit count, records, how to play) and the result card. Reads and
## writes game state only through `g` (main.gd); owns just the sheet nodes.

const P = preload("res://scripts/palette.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const AI = preload("res://scripts/ai.gd")
const HelpSheet = preload("res://scripts/help_sheet.gd")

var g: Control
var sheet_layer: Control
## True while the sheet on screen is the result card of the finished game.
var showing_result := false
var _return_focus: Control = null


func _init(owner: Control) -> void:
	g = owner


func close_all() -> void:
	showing_result = false
	for c in sheet_layer.get_children():
		sheet_layer.remove_child(c)
		c.queue_free()
	sheet_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var back := _return_focus
	_return_focus = null
	if back != null and is_instance_valid(back) and back.is_inside_tree():
		back.grab_focus()


func _on_dim_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		close_all()


func _sheet(bottom: bool, animate: bool = true) -> VBoxContainer:
	close_all()
	sheet_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(_on_dim_input)
	sheet_layer.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.box(P.TIDE_DEEP, 18, P.SAND_EDGE, 2, P.SHADOW, 24, Vector2(0, 8), Vector4(18, 18, 18, 18)))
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
		panel.custom_minimum_size = Vector2(minf(g.get_viewport_rect().size.x - 32, 420), 0)
	sheet_layer.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	if animate and not g.motion.reduced_motion and g.is_inside_tree():
		panel.modulate.a = 0.0
		g.create_tween().tween_property(panel, "modulate:a", 1.0, 0.18)
	return v


func _caps(parent: Node, text: String) -> Label:
	var l := Look.label(parent, text, g.f_ui_bold, 16, P.FOAM)
	l.uppercase = true
	return l


func _row(parent: Node) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	parent.add_child(h)
	return h


func _switch(parent: Node, text: String, on: bool, handler: Callable, node_name: String) -> CheckButton:
	var cb := CheckButton.new()
	cb.text = text
	cb.name = node_name
	cb.button_pressed = on
	cb.add_theme_font_override("font", g.f_ui_bold)
	cb.add_theme_font_size_override("font_size", 18)
	cb.add_theme_color_override("font_color", P.SHELL)
	cb.custom_minimum_size.y = 48
	Look.dress_switch(cb, P.SUN, Color("#4E7C80"), P.SHELL)
	cb.toggled.connect(handler)
	parent.add_child(cb)
	return cb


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
	Look.label(inner, "Shore settings", g.f_display, 30, P.SHELL)
	_switch(inner, "Reduce motion", g.motion.reduced_motion, g.set_reduced_motion, "ReduceMotionToggle")
	_switch(inner, "Show where the last stone lands", g.landing_preview_on(), g.set_landing_preview, "LandingPreviewToggle")
	Feedback.attach_toggles(g)
	_caps(inner, "Next game: opponent")
	var opp := _row(inner)
	for i in 3:
		g.btn(opp, AI.NAMES[i], g.choose_opponent.bind(i), "plain", g.next_opponent == i, 18)
	g.btn(inner, "Two players · one phone", g.choose_opponent.bind(3), "plain", g.next_opponent == 3, 18)
	_caps(inner, "Next game: stones per pit")
	var pits := _row(inner)
	g.btn(pits, "Classic · 4", g.choose_stones.bind(4), "plain", g.next_stones == 4, 18)
	g.btn(pits, "Quick · 3", g.choose_stones.bind(3), "plain", g.next_stones == 3, 18)
	Look.label(inner, "Opponent and pit count apply from the next game.", g.f_ui, 16, P.FOAM)
	g.btn(inner, "Start a new game", g.request_new_game, "primary", true, 20)
	_caps(inner, "Records")
	for i in 3:
		Look.label(inner, g.record_line(i), g.f_ui, 16, P.SHELL)
	_caps(inner, "How to play")
	Look.label(inner, P.HOW_TO, g.f_ui, 16, P.SHELL)
	g.btn(inner, "Replay tips", g.replay_tips, "plain", false, 18)
	Look.label(inner, P.PRIVACY, g.f_ui, 16, P.FOAM)
	g.btn(v, "Close", close_all, "plain", false, 18)


## The card after a finished game: a headline, the score, and one primary action.
func open_result(title: String, body: String, recap: String = "", next_opp: int = -1) -> void:
	var v := _sheet(true, not g.motion.reduced_motion)
	showing_result = true
	Look.label(v, title, g.f_display, 30, P.SHELL)
	Look.label(v, body, g.f_ui, 18, P.FOAM)
	if recap != "":
		Look.label(v, recap, g.f_ui, 18, P.SHELL)
	g.btn(v, "Play again", g.play_again, "primary", true, 20)
	if next_opp >= 0:
		g.btn(v, "Play %s next" % AI.NAMES[next_opp], g.play_next.bind(next_opp), "plain", false, 18)
	g.btn(v, "Look at the board", close_all, "plain", false, 18)


## The "?" help sheet: rules in three drawn steps, a key to every mark, and "Why?" for the
## last hint. `return_focus` is given focus again when the sheet closes.
func open_help(return_focus: Control = null) -> void:
	var v := _sheet(true, true)
	_return_focus = return_focus if is_instance_valid(return_focus) else null
	var sc := ScrollContainer.new()
	sc.name = "HelpScroll"
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(0, minf(g.get_viewport_rect().size.y * 0.7, 620.0))
	v.add_child(sc)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 10)
	sc.add_child(inner)
	HelpSheet.fill(inner, g, g.why_text())
	var close: Button = g.btn(v, "Close", close_all, "plain", false, 18)
	close.name = "HelpClose"
