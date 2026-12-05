extends "res://scripts/page.gd"
## Stage select: sixty stages in a grid. Stage 1 is open; each win opens the next
## stage at the same pace. Locked stages are disabled but still named.

const Stages = preload("res://scripts/stages.gd")
const Progress = preload("res://scripts/progress.gd")
const Milestones = preload("res://scripts/milestones.gd")
const TILE_WIDTH: float = 112.0
const TILE_HEIGHT: float = 72.0
const GRID_SEPARATION: int = 10

var _summary: Label
var _grid: GridContainer
var _tiles: Array = []


func build() -> void:
	add_text("Choose a stage", "title")
	_summary = add_text("")
	_grid = GridContainer.new()
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", GRID_SEPARATION)
	_grid.add_theme_constant_override("v_separation", GRID_SEPARATION)
	column.add_child(_grid)
	for index in range(1, Stages.STAGE_COUNT + 1):
		var tile: Button = make_button("", _open_stage.bind(index), "")
		tile.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		tile.custom_minimum_size = Vector2(TILE_WIDTH, TILE_HEIGHT)
		_grid.add_child(tile)
		_tiles.append(tile)
	add_button("Back", func() -> void: app.open("play"), "Back to the stage you were playing")
	resized.connect(_fit_columns)


func show_page() -> void:
	var pace: String = app.current_pace()
	var data: Dictionary = app.progress
	for i in range(_tiles.size()):
		var index: int = i + 1
		var tile: Button = _tiles[i]
		var open: bool = Progress.is_unlocked(data, pace, index)
		var won: bool = Progress.is_won(data, pace, index)
		var status: String = "Won" if won else ("Open" if open else "Locked")
		tile.text = "%d\n%s" % [index, status]
		tile.disabled = not open
		tile.accessibility_name = "Stage %d, %s, %s, %s pace" % [
			index, Stages.stage_name(index), status.to_lower(), pace,
		]
	var lines: PackedStringArray = PackedStringArray(["%s pace. %d of %d stages won." % [
		app.pace_name(), Progress.won_count(data, pace), Stages.STAGE_COUNT,
	]])
	for line in [Milestones.badges_text(Stages.STAGE_COUNT), Milestones.next_text(Stages.STAGE_COUNT)]:
		if line != "":
			lines.append(line)
	for index in range(1, Stages.STAGE_COUNT + 1):
		if Progress.is_unlocked(data, pace, index) and not Progress.is_won(data, pace, index):
			lines.append("Up next: stage %d, %s." % [index, Stages.stage_name(index)])
			break
	_summary.text = "\n".join(lines)
	_fit_columns()


func _fit_columns() -> void:
	if _grid == null:
		return
	var usable: float = maxf(TILE_WIDTH, size.x - 2.0 * MARGIN)
	_grid.columns = clampi(int(usable / (TILE_WIDTH + GRID_SEPARATION)), 1, 8)


func _open_stage(index: int) -> void:
	app.open_stage(index)
