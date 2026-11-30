extends VBoxContainer
## Course list: every course as a button with its state in words. Locked
## courses are disabled. Built in code; main.gd refreshes it after progress changes.

const Courses = preload("res://scripts/courses.gd")
const Copy = preload("res://scripts/copy.gd")

signal course_chosen(level: int)

const MIN_COLUMN_WIDTH: float = 200.0

var grid: GridContainer


func _init() -> void:
	add_theme_constant_override("separation", 10)
	var heading := Label.new()
	heading.theme_type_variation = &"TitleLabel"
	heading.text = Copy.COURSE_TITLE
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(heading)
	var help := Label.new()
	help.text = Copy.COURSE_HELP
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(help)
	grid = GridContainer.new()
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	add_child(grid)


## Columns follow the width the page offers: one on a narrow phone, more when wide.
func fit_to_width(width: float) -> void:
	grid.columns = maxi(1, floori(width / MIN_COLUMN_WIDTH))


func refresh(progress: Dictionary) -> void:
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	var unlocked: int = int(progress["unlocked"])
	for level in range(Courses.COUNT):
		var course: Dictionary = Courses.make(level)
		var state: String = "Locked"
		if level < unlocked - 1:
			state = "Cleared"
		elif level < unlocked:
			state = "Open"
		var button := Button.new()
		button.text = "%d. %s\n%s" % [level + 1, String(course["name"]), state]
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.custom_minimum_size = Vector2(0.0, 64.0)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.accessibility_name = "Course %d, %s, %s" % [level + 1, String(course["name"]), state.to_lower()]
		button.disabled = state == "Locked"
		button.pressed.connect(_on_pressed.bind(level))
		grid.add_child(button)


func _on_pressed(level: int) -> void:
	course_chosen.emit(level)

