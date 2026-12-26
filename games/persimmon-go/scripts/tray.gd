extends HBoxContainer
## The tray under the board: a bowl in each corner, each with its owner's name beneath it and its
## captures (a small stone of the taken colour and the number; the total while counting), and the
## sentence between them, with room for at least two lines.

const Bowl = preload("res://scripts/bowl.gd")
const Pip = preload("res://scripts/pip.gd")
const Words = preload("res://scripts/words.gd")
const I18n = preload("res://scripts/i18n.gd")
const Look = preload("res://scripts/kit/skin.gd")

const SENTENCE_LINES := 2
const BOWL_SMALL := 66.0
const BOWL_LARGE := 84.0
const LARGE_FROM := 400.0  # window width from which the bowls are larger

var host = null
var bowls: Array = []  # per side: {"bowl", "name", "number", "pip"}
var sentence: Label = null
var fonts := {}
var palette: Dictionary = {}


func setup(h, f_num: Font, f_ui: Font, f_ui_bold: Font, pal: Dictionary) -> void:
	host = h
	palette = pal
	add_theme_constant_override("separation", 10)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	alignment = BoxContainer.ALIGNMENT_CENTER
	fonts = {"num": f_num, "ui": f_ui, "bold": f_ui_bold}
	var bowl_px := BOWL_LARGE if h.get_viewport_rect().size.x >= LARGE_FROM else BOWL_SMALL
	for i in 2:
		var col := VBoxContainer.new()
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.add_theme_constant_override("separation", 2)
		col.custom_minimum_size = Vector2(bowl_px + 14.0, 0)
		add_child(col)
		var bowl := Bowl.new()
		bowl.custom_minimum_size = Vector2(bowl_px, bowl_px)
		bowl.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		bowl.palette = pal
		col.add_child(bowl)
		var name_label := Look.label(col, "", f_ui_bold, 16, pal["ink"], HORIZONTAL_ALIGNMENT_CENTER, false)
		name_label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 4)
		row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		col.add_child(row)
		var pip := Pip.new()
		pip.palette = pal
		pip.custom_minimum_size = Vector2(16, 16)
		row.add_child(pip)
		var num := Look.label(row, "0", f_num, 20, pal["ink"], HORIZONTAL_ALIGNMENT_LEFT, false)
		num.accessibility_live = AccessibilityServer.LIVE_OFF
		bowls.append({"bowl": bowl, "name": name_label, "number": num, "pip": pip, "box": col})
	sentence = Look.label(null, "", f_ui_bold, 17, pal["ink"], HORIZONTAL_ALIGNMENT_CENTER)
	sentence.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sentence.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sentence.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sentence.accessibility_live = AccessibilityServer.LIVE_POLITE
	sentence.name = "Sentence"
	add_child(sentence)
	move_child(sentence, 1)
	bowls[0]["box"].name = "BowlLeft"
	bowls[1]["box"].name = "BowlRight"


## The side whose bowl is on the left: you, or Black when two play on one phone.
static func left_side(two: bool, me: int) -> int:
	return 0 if two else me


func refresh(pal: Dictionary) -> void:
	if bowls.is_empty():
		return
	palette = pal
	var st: Dictionary = host.st
	var scoring: bool = host.show_score()
	var left := left_side(host.data["two"], host.my_side())
	for i in 2:
		var taker: int = left if i == 0 else 1 - left
		var entry: Dictionary = bowls[i]
		var b: Bowl = entry["bowl"]
		b.palette = pal
		b.heap_colour = taker + 1
		b.queue_redraw()
		var pip: Pip = entry["pip"]
		pip.palette = pal
		pip.stone = 2 - taker  # what this side took: the other colour's stones
		pip.visible = not scoring
		pip.queue_redraw()
		var nm: Label = entry["name"]
		nm.text = host.side_name(taker)
		nm.add_theme_color_override("font_color", pal["ink"])
		var num: Label = entry["number"]
		num.text = host.bowl_number(taker)
		num.add_theme_color_override("font_color", pal["ink"])
		b.accessibility_name = host.bowl_name(taker)
	sentence.text = Words.status(host)
	sentence.add_theme_color_override("font_color", pal["ink"])
	sentence.add_theme_font_override("font", fonts["bold"])
	sentence.custom_minimum_size.y = _two_lines_px()


## Height of the sentence's lines in the current language, so the board never moves.
func _two_lines_px() -> float:
	var font: Font = fonts["bold"]
	var px := sentence.get_theme_font_size("font_size")
	return ceilf(float(SENTENCE_LINES) * font.get_height(px) * 1.25)
