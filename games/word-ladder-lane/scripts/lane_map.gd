extends VBoxContainer
## The journey as one winding lane (Menu sheet): a plank per chapter, ten stones in two rows, one path.
signal ladder_chosen(index: int)

const Look = preload("res://scripts/look.gd")
const Chapters = preload("res://scripts/chapters.gd")
const STONE := 52.0
const STONE_CURRENT := 56.0
const ROW_PITCH := 76.0
const COLUMNS := 5
const WAVE := 7.0
const PATH_WIDTH := 18.0
const NAME_KEYS := {"closed": "Ladder %d, not open yet", "open": "Ladder %d", "climbed": "Ladder %d, climbed", "best": "Ladder %d, shortest climb"}

var _stones: Array[Button] = []
var _lanes: Array[Control] = []
var _tallies: Array[Label] = []
var _count := 0
var _current := -1
var _unlocked := 0
var _solved := {}
var _pars := PackedInt32Array()
var _best := Callable()
var drawn_path := PackedVector2Array()   ## what _draw used last; a test compares it with the stones

## The tick or the star drawn at a stone's corner, with _draw (no font glyphs).
class StoneMark extends Control:
	var kind := ""

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if kind == "tick":
			draw_polyline(PackedVector2Array([Vector2(w * 0.63, h * 0.75), Vector2(w * 0.73, h * 0.85), Vector2(w * 0.88, h * 0.65)]), Look.INK, 3.0, true)
		elif kind == "star":
			var centre := Vector2(w * 0.73, h * 0.27)
			var points := PackedVector2Array()
			for i in 10:
				var radius := 7.5 if i % 2 == 0 else 3.2
				points.append(centre + Vector2.from_angle(-PI / 2.0 + i * PI / 5.0) * radius)
			draw_colored_polygon(points, Look.ACCENT)
			points.append(points[0])
			draw_polyline(points, Look.INK, 1.5, true)

func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 22)
	resized.connect(queue_redraw)

func _ready() -> void:
	if not _stones.is_empty():
		_link_focus()

## Builds the lane the first time (or when the count changes); afterwards only updates it.
func show_map(current: int, unlocked: int, count: int, solved: Dictionary, pars: PackedInt32Array, best: Callable) -> void:
	if count != _count:
		_build(count)
	_current = current
	_unlocked = unlocked
	_solved = solved
	_pars = pars
	_best = best
	for index in _count:
		_paint(index)
	for chapter in _lanes.size():
		_place(chapter)
		_tally(chapter)
	queue_redraw()

## The stone of the ladder being played, for scrolling to and for focus.
func current_button() -> Button:
	return _stones[_current] if _current >= 0 and _current < _stones.size() else null

## Creates every plank, lane and stone for `count` ladders.
func _build(count: int) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_stones.clear()
	_lanes.clear()
	_tallies.clear()
	_count = count
	for chapter in ceili(float(count) / Chapters.SIZE):
		var block := VBoxContainer.new()
		block.add_theme_constant_override("separation", 8)
		block.item_rect_changed.connect(queue_redraw)   # also when it only moves: the path must follow
		add_child(block)
		block.add_child(_plank(chapter))
		var lane := Control.new()
		lane.layout_direction = Control.LAYOUT_DIRECTION_LTR
		lane.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lane.custom_minimum_size = Vector2(0, ROW_PITCH * 2.0)
		lane.resized.connect(_place.bind(chapter))
		lane.item_rect_changed.connect(queue_redraw)
		block.add_child(lane)
		_lanes.append(lane)
		for k in mini(Chapters.SIZE, count - chapter * Chapters.SIZE):
			var stone := _stone(chapter * Chapters.SIZE + k)
			lane.add_child(stone)
			_stones.append(stone)
	if is_inside_tree():
		_link_focus()

## The signpost: chapter name in serif on the left, "n of 10" climbed on the right.
func _plank(chapter: int) -> PanelContainer:
	var plank := PanelContainer.new()
	plank.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := Look.plate(Look.SIGN, 5, 2, Look.RAIL)
	box.set_content_margin_all(10.0)
	box.shadow_size = 3
	box.shadow_offset = Vector2(0, 2)
	plank.add_theme_stylebox_override("panel", box)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 12)
	plank.add_child(row)
	var title := Look.label(tr(str(Chapters.NAMES[chapter])), 20, Look.SURFACE, Look.SERIF)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	var tally := Look.label("", 16, Look.SURFACE_ALT)
	tally.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(tally)
	_tallies.append(tally)
	return plank

func _stone(index: int) -> Button:
	var stone := Button.new()
	stone.text = str(index + 1)
	stone.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	stone.autowrap_mode = TextServer.AUTOWRAP_OFF
	stone.add_theme_font_override("font", Look.SERIF)
	stone.add_theme_font_size_override("font_size", 20)
	stone.custom_minimum_size = Vector2.ONE * STONE
	stone.add_child(StoneMark.new())
	stone.pressed.connect(_choose.bind(index))
	return stone

## Gives one stone its state: shape, plate, text, mark and accessible name.
func _paint(index: int) -> void:
	var stone := _stones[index]
	var climbed := _solved.has(str(index))
	var steps := int(_best.call(index)) if climbed and _best.is_valid() else 0
	var par := _pars[index] if index < _pars.size() else 0
	var kind := "closed"
	if index < _unlocked:
		kind = "open"
		if climbed:
			kind = "best" if steps > 0 and steps <= par else "climbed"
	var current := index == _current
	_style(stone, kind, current)
	var mark := stone.get_child(0) as StoneMark
	mark.kind = "star" if kind == "best" else ("tick" if kind == "climbed" else "")
	mark.queue_redraw()
	stone.disabled = kind == "closed"
	stone.accessibility_name = tr(NAME_KEYS[kind]) % (index + 1)
	stone.accessibility_description = tr("You are here") if current else ""

## Plate, edge and text of a stone. A closed stone is darker, with a thin edge and faint text;
## the current ladder has a thicker mustard ring and a larger size.
func _style(stone: Button, kind: String, current: bool) -> void:
	var closed := kind == "closed"
	var fill := Look.TOOL.darkened(0.3) if closed else (Look.TOOL if kind == "open" else Look.SURFACE)
	var text := Look.TEXT_OFF if closed else (Look.SURFACE if kind == "open" else Look.INK)
	var edge := Color(Look.TEXT_OFF, 0.5) if closed else Look.RAIL
	var width := 1 if closed else (2 if kind == "open" else 0)
	if current:
		edge = Look.ACCENT
		width = 4
	var side := STONE_CURRENT if current else STONE
	var radius := int(side / 2.0)
	var off := Look.plate(fill, radius, width, edge)
	var pressed := Look.plate(fill.darkened(0.12), radius, width, edge)
	Look.faces(stone, off, pressed, off, Look.ACCENT, radius)
	Look.ink(stone, text, Look.TEXT_OFF)
	stone.custom_minimum_size = Vector2.ONE * side

## Positions the stones of one chapter: two rows of five, the second row running back, and a
## gentle wave across the whole journey.
func _place(chapter: int) -> void:
	if chapter >= _lanes.size():
		return   # a lane from before a rebuild may still report a resize
	var column := _lanes[chapter].size.x / COLUMNS
	for k in mini(Chapters.SIZE, _stones.size() - chapter * Chapters.SIZE):
		var index := chapter * Chapters.SIZE + k
		var cell := _cell(k)
		var stone := _stones[index]
		var side := stone.custom_minimum_size.x
		var centre := Vector2((cell.x + 0.5) * column, ROW_PITCH * (cell.y + 0.5) + _wave(index))
		stone.size = Vector2.ONE * side
		stone.position = centre - Vector2.ONE * side / 2.0
	queue_redraw()

func _tally(chapter: int) -> void:
	var done := 0
	for k in Chapters.SIZE:
		done += int(_solved.has(str(chapter * Chapters.SIZE + k)))
	_tallies[chapter].text = tr("%d of %d") % [done, Chapters.SIZE]

func _choose(index: int) -> void:
	if index < _unlocked:
		ladder_chosen.emit(index)

## The cream path through every stone, drawn under the stones and planks.
func _draw() -> void:
	var origin := get_global_position()
	var points := PackedVector2Array()
	for stone in _stones:
		var lane := stone.get_parent() as Control
		points.append(lane.get_global_position() - origin + stone.position + stone.size / 2.0)
	drawn_path = points
	if points.size() < 2:
		return
	var band := Look.GROUND.lerp(Look.SKY, 0.22)
	draw_polyline(points, band, PATH_WIDTH, true)
	for point in points:
		draw_circle(point, PATH_WIDTH / 2.0, band)

## Arrow keys reach every stone: left and right along a row, up and down between the rows,
## and from the foot of one chapter to the head of the next. Tab follows the journey.
func _link_focus() -> void:
	for index in _stones.size():
		var stone := _stones[index]
		_point(stone, "focus_next", index + 1)
		_point(stone, "focus_previous", index - 1)
		_point(stone, "focus_neighbor_left", _neighbour(index, -1, 0))
		_point(stone, "focus_neighbor_right", _neighbour(index, 1, 0))
		_point(stone, "focus_neighbor_top", _neighbour(index, 0, -1))
		_point(stone, "focus_neighbor_bottom", _neighbour(index, 0, 1))

func _point(stone: Button, property: String, target: int) -> void:
	var there := _stones[target] if target >= 0 and target < _stones.size() else stone
	stone.set(property, stone.get_path_to(there) if there != stone else NodePath())

## The stone next to `index` by (dx, dy) on the lane, or -1 at its edge.
func _neighbour(index: int, dx: int, dy: int) -> int:
	var k := index % Chapters.SIZE
	var cell := _cell(k)
	var col := cell.x + dx
	var row := cell.y + dy
	if col >= 0 and col < COLUMNS and row >= 0 and row < 2:
		return index - k + _slot(row, col)
	if dy == 1 and cell == Vector2i(0, 1):
		return index + 1
	if dy == -1 and cell == Vector2i(0, 0):
		return index - 1
	return -1

## Column and row on screen for ladder k of a chapter; row 1 runs right to left.
static func _cell(k: int) -> Vector2i:
	var row := k / COLUMNS
	var col := k % COLUMNS
	return Vector2i(COLUMNS - 1 - col if row == 1 else col, row)

static func _slot(row: int, col: int) -> int:
	return row * COLUMNS + (col if row == 0 else COLUMNS - 1 - col)
## A slow wave, at most WAVE pixels up or down.
static func _wave(index: int) -> float:
	return roundf(sin(index * 0.75) * WAVE)
