extends PanelContainer
## Side-by-side reveal after a flower is found: the odd flower next to a usual one,
## with one sentence that names the difference. Visual only; game state lives in main.gd.

const Card = preload("res://scripts/bloom_card.gd")
const Describe = preload("res://scripts/describe.gd")

const SURFACE := Color("#FFFDF8")
const INK := Color("#3A1B2B")
const MUTED := Color("#6A4D5C")
const BORDER := Color("#DDC8C6")
const ACCENT := Color("#8A2F57")
const CARD_SIZE := Vector2(96, 96)
const APPEAR_SECONDS := 0.22

var odd_card: Card
var other_card: Card
var sentence: Label
var captions: Array = []


func _init() -> void:
    visible = false
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    var box := StyleBoxFlat.new()
    box.bg_color = SURFACE
    box.border_color = BORDER
    box.set_border_width_all(2)
    box.set_corner_radius_all(13)
    box.set_content_margin_all(12)
    add_theme_stylebox_override("panel", box)

    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 10)
    add_child(column)

    var row := HBoxContainer.new()
    row.alignment = BoxContainer.ALIGNMENT_CENTER
    row.add_theme_constant_override("separation", 24)
    column.add_child(row)
    odd_card = _slot(row, tr("The odd one"))
    other_card = _slot(row, tr("The others"))

    sentence = Label.new()
    sentence.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    sentence.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    sentence.add_theme_font_size_override("font_size", 16)
    sentence.add_theme_color_override("font_color", INK)
    # The status line under the grid already says this sentence (and screen readers read it
    # there), so the panel keeps it only for its accessibility name, not on screen.
    sentence.visible = false
    column.add_child(sentence)


## One card with its caption, centred in its own column.
func _slot(parent: Node, caption_text: String) -> Card:
    var slot := VBoxContainer.new()
    slot.alignment = BoxContainer.ALIGNMENT_CENTER
    slot.add_theme_constant_override("separation", 6)
    parent.add_child(slot)

    var card := Card.new()
    card.custom_minimum_size = CARD_SIZE
    card.disabled = true
    card.focus_mode = Control.FOCUS_NONE
    card.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _card_style(card)
    slot.add_child(card)

    var caption := Label.new()
    caption.text = caption_text
    caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    caption.add_theme_font_size_override("font_size", 16)
    caption.add_theme_color_override("font_color", MUTED)
    slot.add_child(caption)
    captions.append(caption)
    return card


func _card_style(button: Button) -> void:
    var normal := StyleBoxFlat.new()
    normal.bg_color = SURFACE
    normal.border_color = BORDER
    normal.set_border_width_all(2)
    normal.set_corner_radius_all(13)
    for state_name in ["normal", "hover", "pressed", "disabled"]:
        button.add_theme_stylebox_override(state_name, normal)
    var focus := StyleBoxFlat.new()
    focus.bg_color = Color.TRANSPARENT
    focus.border_color = ACCENT
    focus.set_border_width_all(3)
    focus.set_corner_radius_all(13)
    button.add_theme_stylebox_override("focus", focus)


## Shows the odd flower beside a usual one, and the sentence for the solved board.
func show_for(board: Dictionary) -> void:
    var cards: Array = board.get("cards", [])
    var answer: int = int(board.get("answer", -1))
    if cards.size() < 2 or answer < 0 or answer >= cards.size():
        clear()
        return
    var other: int = 0 if answer != 0 else 1
    odd_card.show_bloom(cards[answer], answer, false, true)
    other_card.show_bloom(cards[other], other, false, false)
    var text_value: String = str(Describe.difference(board)["text"])
    sentence.text = text_value
    accessibility_name = text_value
    visible = true


func clear() -> void:
    visible = false


## Gentle fade-in. With reduced motion (or outside the tree) it is applied at once.
func appear(instant: bool) -> void:
    if instant or not is_inside_tree():
        modulate.a = 1.0
        return
    modulate.a = 0.0
    var tw := create_tween()
    tw.tween_property(self, "modulate:a", 1.0, APPEAR_SECONDS) \
        .set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
