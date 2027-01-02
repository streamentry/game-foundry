extends Control
## A page laid over the table: a title, a close button and one scrolling column. Each sheet of
## the game extends this and writes fill().

signal closed
## A new sheet or a rebuilt one is on screen.
signal shown

const P = preload("res://scripts/palette.gd")
const Ui = preload("res://scripts/ui.gd")
const I18n = preload("res://scripts/i18n.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")

var app: Control
var body: VBoxContainer
var scroll: ScrollContainer
var close_btn: Button
var heading: Label
var content: Control
## Under the scrolling column: what must stay in reach, such as "Start game". Empty in most sheets.
var footer: VBoxContainer


func _init(owner_app: Control = null) -> void:
	app = owner_app


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var back := ColorRect.new()
	back.name = "Backdrop"
	back.color = P.SHEET
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(back)
	content = Control.new()
	content.name = "Content"
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(content)
	# Not SafeArea.attach: a sheet is freed on closing, and the kit's connection would outlive
	# it. A connection to this node's own method ends with the node.
	SafeArea.apply(content)
	get_viewport().size_changed.connect(_inset)
	var column := VBoxContainer.new()
	column.name = "Column"
	column.add_theme_constant_override("separation", 8)
	content.add_child(column)
	var head := Ui.row(column, 10)
	head.name = "Head"
	heading = Ui.title(head, "", 26)
	heading.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close_btn = Ui.glyph_button(head, "close", I18n.t("Close"))
	close_btn.name = "CloseButton"
	close_btn.pressed.connect(close)
	scroll = ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	column.add_child(scroll)
	var bar := scroll.get_v_scroll_bar()
	var grab := StyleBoxFlat.new()
	grab.bg_color = Color(P.SHELL_SOFT, 0.55)
	grab.set_corner_radius_all(3)
	grab.content_margin_left = 3
	grab.content_margin_right = 3
	for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
		bar.add_theme_stylebox_override(state, grab)
	var track := StyleBoxEmpty.new()
	track.content_margin_left = 3
	track.content_margin_right = 3
	bar.add_theme_stylebox_override("scroll", track)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_left", 3)
	pad.add_theme_constant_override("margin_right", 12)
	pad.add_theme_constant_override("margin_bottom", 24)
	scroll.add_child(pad)
	body = VBoxContainer.new()
	body.name = "Body"
	body.add_theme_constant_override("separation", 10)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_child(body)
	var foot := MarginContainer.new()
	foot.add_theme_constant_override("margin_left", 3)
	foot.add_theme_constant_override("margin_right", 12)
	column.add_child(foot)
	footer = VBoxContainer.new()
	footer.name = "Footer"
	foot.add_child(footer)
	content.resized.connect(_fit)
	_fit()
	fill()
	shown.emit()


func _inset() -> void:
	SafeArea.apply(content)


func _fit() -> void:
	var column := content.get_node("Column") as Control
	var half := minf(content.size.x - 24.0, 520.0) / 2.0
	column.anchor_left = 0.5
	column.anchor_right = 0.5
	column.anchor_top = 0.0
	column.anchor_bottom = 1.0
	column.offset_left = -half
	column.offset_right = half
	column.offset_top = 8.0
	column.offset_bottom = -8.0


## Overridden by each sheet.
func fill() -> void:
	pass


func close() -> void:
	closed.emit()


## A short heading inside the sheet.
func section(value: String) -> Label:
	Ui.gap(body, 2)
	var l := Ui.title(body, value, 20)
	return l
