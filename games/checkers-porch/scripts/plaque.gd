extends RefCounted
## A player's plaque: name and temperament, pieces on the board, and the count taken.
## On short screens (compact) it collapses to one line: "June · Gentle · took 1".
const P = preload("res://scripts/palette.gd")
const Look = preload("res://scripts/kit/skin.gd")

var panel: PanelContainer
var title: Label
var sub: Label
var taken: Label


func build(page: Control, f_display: Font, f_ui: Font, f_ui_bold: Font) -> void:
	panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.box(P.HAINT_DEEP, 16, P.EDGE, 1, P.SHADOW, 10, Vector2(0, 4), Vector4(14, 10, 14, 10)))
	page.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(left)
	title = Look.label(left, "", f_display, 24, P.IVORY)
	sub = Look.label(left, "", f_ui, 16, P.MIST)
	taken = Look.label(row, "", f_ui_bold, 16, P.LANTERN, HORIZONTAL_ALIGNMENT_RIGHT, false)
	taken.size_flags_horizontal = Control.SIZE_SHRINK_END


## head is the name, detail the temperament or colour; on_board and taken_count feed the copy.
func show_text(head: String, detail: String, on_board: int, taken_count: int, compact: bool) -> void:
	sub.visible = not compact
	taken.visible = not compact
	if compact:
		title.text = "%s · %s · took %d" % [head, detail, taken_count]
		return
	title.text = "%s · %s" % [head, detail]
	sub.text = "%d piece%s on the board" % [on_board, "" if on_board == 1 else "s"]
	taken.text = "Took %d" % taken_count if head != "You" else "You took %d" % taken_count
