extends PanelContainer
## The 4x4 board: renders tiles and turns pointer drags into swipe directions.
## Tiles ignore the mouse so every drag lands on this panel.
signal swipe_requested(direction: String)

const Catalog = preload("res://scripts/catalog.gd")
const CELL_SIZE: Vector2 = Vector2(88, 88)
const SEPARATION: int = 6
const SWIPE_MIN: float = 40.0

var reduce_motion: bool = false
var _tiles: Array = []
var _labels: Array = []
var _styles: Dictionary = {}
var _pressing: bool = false
var _press_at: Vector2 = Vector2.ZERO


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var frame: StyleBoxFlat = StyleBoxFlat.new()
	frame.bg_color = Catalog.PANEL
	frame.border_color = Catalog.EDGE
	frame.set_border_width_all(1)
	frame.set_corner_radius_all(16)
	frame.set_content_margin_all(6)
	add_theme_stylebox_override("panel", frame)


func build() -> void:
	var grid: GridContainer = GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", SEPARATION)
	grid.add_theme_constant_override("v_separation", SEPARATION)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(grid)
	for i in range(16):
		var tile: PanelContainer = PanelContainer.new()
		tile.custom_minimum_size = CELL_SIZE
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var box: VBoxContainer = VBoxContainer.new()
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		box.add_theme_constant_override("separation", 2)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(box)
		var name_label: Label = _tile_label(true)
		var info_label: Label = _tile_label(false)
		box.add_child(name_label)
		box.add_child(info_label)
		grid.add_child(tile)
		_tiles.append(tile)
		_labels.append([name_label, info_label])


func tile_count() -> int:
	return _tiles.size()


## Shows cells. previous is the last rendered board, used to pop tiles that changed.
func render(cells: Array, previous: Array, animate: bool) -> void:
	for i in range(_tiles.size()):
		var code: int = int(cells[i])
		var tile: PanelContainer = _tiles[i]
		var name_label: Label = _labels[i][0]
		var info_label: Label = _labels[i][1]
		tile.add_theme_stylebox_override("panel", _style_for(code))
		name_label.text = Catalog.name_of(code)
		info_label.text = ("%s %s" % [Catalog.glyph_of(code), Catalog.tier_text(code)]).strip_edges()
		var ink: Color = Catalog.ink_of(code)
		name_label.add_theme_color_override("font_color", ink)
		info_label.add_theme_color_override("font_color", ink)
		tile.accessibility_name = "Square %d, %s" % [i + 1,
			"empty" if code == Catalog.EMPTY else "%s %s" % [Catalog.name_of(code), Catalog.tier_text(code)]]
		var was: int = int(previous[i]) if i < previous.size() else -1
		if animate and not reduce_motion and code != Catalog.EMPTY and was != code:
			_pop(tile)


## Tiny shake for a swipe that could not move anything.
func nudge() -> void:
	if reduce_motion or not is_inside_tree():
		return
	modulate = Color(1.0, 0.82, 0.7)
	var tw: Tween = create_tween()
	tw.tween_property(self, "modulate", Color.WHITE, 0.2)


## Maps a drag vector to a direction, or "" when it is too short.
static func direction_for(delta: Vector2, threshold: float = SWIPE_MIN) -> String:
	var ax: float = absf(delta.x)
	var ay: float = absf(delta.y)
	if maxf(ax, ay) < threshold:
		return ""
	if ax > ay:
		return "right" if delta.x > 0.0 else "left"
	return "down" if delta.y > 0.0 else "up"


func handle_pointer(event: InputEvent) -> void:
	if not (event is InputEventMouseButton):
		return
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button.button_index != MOUSE_BUTTON_LEFT:
		return
	if button.pressed:
		_pressing = true
		_press_at = button.position
	elif _pressing:
		_pressing = false
		var dir: String = direction_for(button.position - _press_at)
		if dir != "":
			swipe_requested.emit(dir)
	accept_event()


func _gui_input(event: InputEvent) -> void:
	handle_pointer(event)


func _tile_label(is_name: bool) -> Label:
	var label: Label = Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 16)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if is_name:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size = Vector2(80, 0)
	return label


func _style_for(code: int) -> StyleBoxFlat:
	if _styles.has(code):
		return _styles[code]
	var shape: StyleBoxFlat = StyleBoxFlat.new()
	shape.bg_color = Catalog.fill_of(code)
	shape.set_corner_radius_all(10)
	shape.set_content_margin_all(4)
	if not Catalog.is_tier(code) and code != Catalog.EMPTY:
		shape.border_color = Catalog.BRASS
		shape.set_border_width_all(3)
	_styles[code] = shape
	return shape


func _pop(tile: PanelContainer) -> void:
	if not tile.is_inside_tree():
		return
	tile.pivot_offset = tile.size * 0.5
	tile.scale = Vector2(0.84, 0.84)
	var tw: Tween = tile.create_tween()
	tw.tween_property(tile, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
