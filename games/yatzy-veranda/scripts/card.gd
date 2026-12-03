extends RefCounted
## The score card: upper faces on the left, lower boxes on the right. Each box is a
## row button of at least 48 px that scores when tapped. Shows the card that main.gd
## owns; it never changes rules.
##
## Preview and scored values never rely on colour alone: a preview is pencil, italic,
## regular weight with a leading "+" ("+10", "+0"); a scored value is bold ink with no
## sign, and a scored 0 carries a short dash underneath.

const Look = preload("res://scripts/kit/skin.gd")
const P = preload("res://scripts/palette.gd")
const R = preload("res://scripts/rules.gd")

## Short row labels so every name fits on one line in a 414 px column. The full name
## stays in each row's accessibility_name.
const SHORT := {
	"three_kind": "3 of a kind", "four_kind": "4 of a kind", "full_house": "Full house",
	"small_straight": "Sm. straight", "large_straight": "Lg. straight",
	"one_pair": "One pair", "two_pairs": "Two pairs",
}
const SCORE_COLUMN := 40.0
const DASH_WIDTH := 14.0

var g: Control
var panel: PanelContainer
var style := -1
var rows: Dictionary = {}
var values: Dictionary = {}
var bars: Dictionary = {}
var dashes: Dictionary = {}
var progress: Label
var bonus_line: Label
var extra_line: Label
var f_ui: Font
var f_ui_bold: Font
var f_num: Font
var f_preview: Font


func _init(owner: Control) -> void:
	g = owner


func build(parent: VBoxContainer, card_style: int) -> void:
	f_ui = g.f_ui
	f_ui_bold = g.f_ui_bold
	f_num = g.f_num
	f_preview = _italic_regular()
	panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.box(P.CARD, 18, Color(0.31, 0.2, 0.1, 0.22), 1,
		P.SHADOW, 10, Vector2(0, 4), Vector4(8, 8, 8, 10)))
	parent.add_child(panel)
	_build_style(card_style)


## Regular weight with a slight slant: the preview face.
func _italic_regular() -> Font:
	var fv := Look.font(P.FONT_UI, 400) as FontVariation
	if fv != null:
		fv.variation_transform = Transform2D(Vector2(1, 0), Vector2(-0.2, 1), Vector2.ZERO)
	return fv if fv != null else f_ui


func set_style(card_style: int) -> void:
	if card_style == style:
		return
	for c in panel.get_children():
		panel.remove_child(c)
		c.queue_free()
	rows.clear()
	values.clear()
	bars.clear()
	dashes.clear()
	_build_style(card_style)


func _build_style(card_style: int) -> void:
	style = card_style
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 8)
	panel.add_child(cols)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 3)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(left)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 3)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right)
	Look.label(left, "Upper", f_ui_bold, 16, P.PENCIL)
	Look.label(right, "Lower", f_ui_bold, 16, P.PENCIL)
	for b in R.FACES:
		_row(left, b)
	progress = Look.label(left, "", f_ui, 16, P.INK)
	bonus_line = Look.label(left, "", f_ui_bold, 16, P.SAGE)
	var lower: Array = R.CLASSIC_LOWER if style == R.CLASSIC else R.NORDIC_LOWER
	for b in lower:
		_row(right, b)
	extra_line = Look.label(right, "", f_ui_bold, 16, P.SAGE)


func _short_name(box: String) -> String:
	return String(SHORT.get(box, R.box_name(box)))


func _row(parent: Container, box: String) -> void:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 48)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_ALL
	b.text = ""
	var ring := Look.focus_ring(P.INK, 10)
	var pad := Vector4(6, 4, 6, 4)
	Look.dress(b, {
		"normal": Look.box(P.CARD, 10, Color(0.31, 0.2, 0.1, 0.16), 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad),
		"hover": Look.box(P.CARD_ALT, 10, Color(0.31, 0.2, 0.1, 0.3), 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad),
		"pressed": Look.box(P.CARD_ALT, 10, P.TERRACOTTA, 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad),
		"disabled": Look.box(P.LINEN, 10, Color(0.31, 0.2, 0.1, 0.12), 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad),
		"focus": ring,
		"ink": P.INK,
		"ink_disabled": P.PENCIL,
	})
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 8
	h.offset_right = -8
	h.add_theme_constant_override("separation", 4)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	# Wraps only when the column is too narrow (Larger text); at 414 wide every name fits on one line.
	var name_label := Look.label(h, _short_name(box), f_ui_bold, 16, P.INK)
	name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(SCORE_COLUMN, 0)
	column.size_flags_horizontal = Control.SIZE_SHRINK_END
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	column.add_theme_constant_override("separation", 0)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(column)
	var value := Look.label(column, "", f_num, 20, P.PENCIL, HORIZONTAL_ALIGNMENT_RIGHT, false)
	value.clip_text = true
	var dash := ColorRect.new()
	dash.color = P.INK
	dash.custom_minimum_size = Vector2(DASH_WIDTH, 2)
	dash.size_flags_horizontal = Control.SIZE_SHRINK_END
	dash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dash.visible = false
	column.add_child(dash)
	var bar := ColorRect.new()
	bar.color = P.TERRACOTTA
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.visible = false
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = -3
	b.add_child(bar)
	b.pressed.connect(g._on_box.bind(box))
	parent.add_child(b)
	rows[box] = b
	values[box] = value
	bars[box] = bar
	dashes[box] = dash


func row(box: String) -> Button:
	return rows.get(box)


## Draws the card for `card`. `live` means the player may score now with `dice`.
func render(card: Dictionary, dice: Array, live: bool) -> void:
	if rows.is_empty():
		return
	var legal: Array = R.legal_boxes(style, dice, card) if live else []
	var best := _best(card, dice, legal)
	for box in rows:
		_render_row(String(box), card, dice, legal, best, live)
	_render_summary(card)


func _best(card: Dictionary, dice: Array, legal: Array) -> String:
	var pick := ""
	var top := 0
	for b in legal:
		var gain := R.gain(style, String(b), dice, card)
		if gain > top:
			top = gain
			pick = String(b)
	return pick


## Scored: bold ink, no sign (a scored 0 also gets a dash underneath).
func _show_scored(value: Label, dash: ColorRect, points: int) -> void:
	value.text = str(points)
	value.add_theme_font_override("font", f_num)
	value.add_theme_color_override("font_color", P.INK)
	dash.visible = points == 0


## Preview: pencil, italic, regular weight, with a leading "+".
func _show_preview(value: Label, dash: ColorRect, points: int) -> void:
	value.text = "+%d" % points
	value.add_theme_font_override("font", f_preview)
	value.add_theme_color_override("font_color", P.PENCIL)
	dash.visible = false


func _render_row(box: String, card: Dictionary, dice: Array, legal: Array, best: String, live: bool) -> void:
	var btn: Button = rows[box]
	var value: Label = values[box]
	var bar: ColorRect = bars[box]
	var dash: ColorRect = dashes[box]
	var label := R.box_name(box)
	bar.visible = false
	dash.visible = false
	btn.disabled = false
	if card.has(box):
		_show_scored(value, dash, int(card[box]))
		btn.accessibility_name = "%s, scored %d" % [label, int(card[box])]
		return
	if dice.size() != 5:
		value.text = ""
		btn.accessibility_name = "%s, roll first" % label
		btn.disabled = not live
		return
	if legal.has(box):
		var gain := R.gain(style, box, dice, card)
		_show_preview(value, dash, gain)
		btn.accessibility_name = "%s, scores %d now" % [label, gain]
		bar.visible = box == best and gain > 0
		btn.disabled = not live
		return
	value.text = ""
	btn.disabled = true
	btn.accessibility_name = "%s, not allowed now" % label


func _render_summary(card: Dictionary) -> void:
	var up := R.upper_sum(card)
	var bonus := R.upper_bonus(style, card)
	var target: int = R.UPPER_TARGET
	progress.text = "Upper %d of %d" % [mini(up, target), target]
	var amount: int = R.UPPER_BONUS[style]
	if bonus > 0:
		bonus_line.text = "Bonus +%d earned" % amount
	else:
		bonus_line.text = "Bonus +%d on track" % amount if up >= target - 12 else "Bonus +%d, needs %d more" % [amount, target - up]
	extra_line.text = ""
	if style == R.CLASSIC:
		var n := int(card.get(R.EXTRA, 0))
		extra_line.text = "Extra Yatzy +%d × %d" % [R.EXTRA_BONUS, n] if n > 0 else ""
	extra_line.visible = not extra_line.text.is_empty()
