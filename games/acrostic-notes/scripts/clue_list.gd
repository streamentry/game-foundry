extends RefCounted
## The page's clue overview: one card per clue, each a single tap target that selects
## the clue. Presentation only; main.gd owns the answers, selection and rules.

const Look = preload("res://scripts/kit/skin.gd")

const CARD := Color("#FFFAF6")
const PLUM := Color("#3F2342")
const BLUSH := Color("#EBC9C0")
const SAGE := Color("#5E7A5A")
const RULE := Color("#D9C6C2")
const MUTED := Color("#6E5A6C")
const SHADOW := Color(0.25, 0.13, 0.26, 0.16)

var list: VBoxContainer
var motion  # Motion, shared with main.gd
var on_pick: Callable  # called with the clue index when a card is tapped
var f_serif: Font
var f_serif_bold: Font
var f_ui_bold: Font
## Public so main.gd can animate and shake them: one entry per clue.
var cards: Array = []
var cells: Array = []    # per clue: one PanelContainer per answer letter
var letters: Array = []  # per clue: one Label per answer letter
var states: Array = []   # per clue: "2 of 5" / "Complete" Label
var overlays: Array = []  # per clue: the full-card Button


func setup(container: VBoxContainer, shared_motion, fonts: Dictionary, pick_cb: Callable) -> void:
	list = container
	motion = shared_motion
	f_serif = fonts["serif"]
	f_serif_bold = fonts["serif_bold"]
	f_ui_bold = fonts["ui_bold"]
	on_pick = pick_cb


func build(p: Dictionary) -> void:
	for c in list.get_children():
		list.remove_child(c)
		c.queue_free()
	cards.clear()
	states.clear()
	overlays.clear()
	cells.clear()
	letters.clear()
	for i in p["items"].size():
		var item: Dictionary = p["items"][i]
		var n: int = item["answer"].length()
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_child(card)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 8)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(v)
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 10)
		head.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(head)
		var badge := Look.label(head, char(65 + i), f_serif_bold, 22, PLUM, HORIZONTAL_ALIGNMENT_CENTER, false)
		badge.custom_minimum_size = Vector2(22, 0)
		badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var text := Look.label(head, "%s (%d)" % [item["clue"], n], f_serif, 18, PLUM)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(row)
		var slot_cells: Array = []
		var slot_letters: Array = []
		for j in n:
			var cell := PanelContainer.new()
			cell.custom_minimum_size = Vector2(22, 44)
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(cell)
			var letter := Look.label(cell, "", f_serif, 24, PLUM, HORIZONTAL_ALIGNMENT_CENTER, false)
			letter.size_flags_vertical = Control.SIZE_SHRINK_END
			slot_cells.append(cell)
			slot_letters.append(letter)
		var state := Look.label(head, "", f_ui_bold, 16, PLUM, HORIZONTAL_ALIGNMENT_RIGHT, false)
		state.size_flags_horizontal = Control.SIZE_SHRINK_END
		state.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		# One tap target over the whole card; it selects the clue.
		var over := Button.new()
		over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var clear := Look.box(Color(0, 0, 0, 0), 12, Color(0, 0, 0, 0), 0)
		Look.dress(over, {"normal": clear, "hover": Look.box(Color(0.25, 0.13, 0.26, 0.05), 12, Color(0, 0, 0, 0), 0),
			"pressed": clear, "focus": Look.focus_ring(PLUM, 12)})
		over.pressed.connect(_pick_from_card.bind(i))
		card.add_child(over)
		cards.append(card)
		states.append(state)
		overlays.append(over)
		cells.append(slot_cells)
		letters.append(slot_letters)


## Draws every card from the current answers. `answers` is main's per-clue typed strings.
func render(p: Dictionary, answers: Array, selected: int, wrong: Dictionary, cursor: int = -1) -> void:
	for i in p["items"].size():
		var item: Dictionary = p["items"][i]
		var answer: String = item["answer"]
		var typed: String = answers[i]
		var is_done: bool = typed == answer
		var is_sel: bool = i == selected
		var edge := PLUM if is_sel else (SAGE if is_done else RULE)
		var width := 2 if (is_sel or is_done) else 1
		(cards[i] as PanelContainer).add_theme_stylebox_override("panel", Look.box(BLUSH if is_sel else CARD, 12, edge, width, SHADOW, 6, Vector2(0, 3), Vector4(14, 10, 14, 10)))
		var written := typed.length() - typed.count(" ")
		var status := "Done" if is_done else "%d/%d" % [written, answer.length()]
		(states[i] as Label).text = status
		(overlays[i] as Button).accessibility_name = "Clue %s: %s, %s" % [char(65 + i), item["clue"],
			"complete" if is_done else "%d of %d letters" % [written, answer.length()]]
		for j in answer.length():
			var cell: PanelContainer = cells[i][j]
			var letter: Label = letters[i][j]
			var ch := typed.substr(j, 1).strip_edges()
			var bad := wrong.has("%d:%d" % [i, j])
			letter.text = ch
			var box := _underline(PLUM if (ch != "" or bad) else MUTED, 4 if bad else 2)
			if is_sel and j == cursor:
				box.set_border_width_all(2)
				box.border_color = PLUM
			cell.add_theme_stylebox_override("panel", box)


func _pick_from_card(i: int) -> void:
	motion.press(cards[i])
	on_pick.call(i)


func _underline(edge: Color, width: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0, 0, 0, 0)
	s.border_color = edge
	s.border_width_bottom = width
	s.set_corner_radius_all(4)
	s.set_content_margin_all(0)
	return s
