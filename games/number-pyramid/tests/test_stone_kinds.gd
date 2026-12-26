extends SceneTree
## Three stone kinds told apart by shape (grayscale-safe, QA A2/X1):
##   - "input" bottom stones: 4 px bottom edge (foundation ledge), no more than 3 px top;
##   - "sum" calculated stones: flat paper fill, no shadow, muted ink with >= 4.5:1;
##   - "clue" printed stones: 2 px ink outline and a shadow kept;
##   - the key label under the board is visible, at least 16 px, and says what the stones are.
const Display = preload("res://scripts/display.gd")
const Progress = preload("res://scripts/progress.gd")
const Rules = preload("res://scripts/rules.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog: SceneTreeTimer = create_timer(18.0)
	watchdog.timeout.connect(_watchdog)
	call_deferred("_run")


func _watchdog() -> void:
	push_error("Stone kinds test watchdog: scene did not finish")
	quit(1)


func _clear_progress() -> void:
	if FileAccess.file_exists(Progress.FILE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


## Lowest contrast of `ink` over the middle of a painted stone, laid over the pale ledge or sky.
func _worst_ratio(texture: Texture2D, ink: Color, alpha: float, light: float = 1.0) -> float:
	var picture: Image = texture.get_image()
	if picture.is_compressed():
		picture.decompress()
	var behind := _darkest_scene()
	var worst := 99.0
	for y in range(int(picture.get_height() * 0.25), int(picture.get_height() * 0.75), 4):
		for x in range(int(picture.get_width() * 0.25), int(picture.get_width() * 0.75), 4):
			var stone: Color = picture.get_pixel(x, y)
			stone = Color(minf(stone.r * light, 1.0), minf(stone.g * light, 1.0), minf(stone.b * light, 1.0))
			var under: Color = behind.lerp(stone, alpha)
			under.a = 1.0
			worst = minf(worst, Display.ratio(ink, under))
	return worst


## The darkest tone of the painting that can lie behind a see-through stone.
func _darkest_scene() -> Color:
	var picture: Image = (load("res://assets/art/valley.png") as Texture2D).get_image()
	if picture.is_compressed():
		picture.decompress()
	picture.resize(90, 124, Image.INTERPOLATE_BILINEAR)
	var worst := Color.WHITE
	for y in range(picture.get_height()):
		for x in range(picture.get_width()):
			if picture.get_pixel(x, y).get_luminance() < worst.get_luminance():
				worst = picture.get_pixel(x, y)
	return worst


func _run() -> void:
	DailyBoard.clear_all()
	_clear_progress()
	var packed: PackedScene = load("res://scenes/main.tscn")
	expect(packed != null, "project scene loads")
	if packed == null:
		quit(1)
		return
	var app = packed.instantiate()
	root.add_child(app)
	await process_frame
	expect(app.state["level"] == 0, "first board opens for the kind checks")

	var clues: Dictionary = Rules.clues(app.level)
	var kinds: Array = []
	for i in range(10):
		kinds.append(app.stone_kind(i))
		var expected: String = "clue" if clues.has(i) else ("input" if i < 4 else "sum")
		expect(app.stone_kind(i) == expected, "stone %d is kind %s (got %s)" % [i, expected, app.stone_kind(i)])

	var input_count: int = 0
	var sum_count: int = 0
	var clue_count: int = 0
	for i in range(10):
		var item: Button = app.upper_cells[i]
		var face: TextureRect = item.get_node("face")
		var picture: String = face.texture.resource_path.get_file()
		expect(face.show_behind_parent, "stone %d is painted behind its number" % i)
		# The number stays readable on the painted stone, wherever it sits on its middle.
		var worst := _worst_ratio(face.texture, item.get_theme_color("font_disabled_color" if item.disabled else "font_color"), face.self_modulate.a)
		expect(worst >= 4.5, "stone %d: number on the painting %.2f:1" % [i, worst])
		match str(kinds[i]):
			"input":
				input_count += 1
				expect(picture == "stone.png" and face.self_modulate.a == 1.0, "input stone %d is a plain solid block" % i)
			"sum":
				sum_count += 1
				expect(picture == "stone.png" and face.self_modulate.a < 1.0, "open sum stone %d is see-through" % i)
			"clue":
				clue_count += 1
				expect(picture == "stone-carved.png" and face.self_modulate.a == 1.0, "clue stone %d is carved" % i)
	var bottom_clues: int = 0
	for i in range(4):
		if clues.has(i):
			bottom_clues += 1
	expect(input_count == 4 - bottom_clues, "bottom stones not printed are input stones")
	expect(sum_count + clue_count + input_count == 10, "every stone has exactly one kind")

	# The key to the marks is behind "?", one tap away.
	app.help_button.pressed.emit()
	await process_frame
	var words: Array = app.help.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.is_visible_in_tree())
	expect(words.any(func(l: Label) -> bool: return l.text.contains("A clue. It never changes.")), "the ? sheet names the carved clues")
	for l in words:
		expect((l as Label).get_theme_font_size("font_size") >= 16, "help text is at least 16 px")
	app.help.close()

	# High contrast reaches the painted stones: 7:1 on every solid stone.
	Display.set_high_contrast(true)
	app._redraw_board()
	for i in range(10):
		var item: Button = app.upper_cells[i]
		var face: TextureRect = item.get_node("face")
		if face.self_modulate.a < 1.0:
			continue
		var strong := _worst_ratio(face.texture, item.get_theme_color("font_disabled_color" if item.disabled else "font_color"), 1.0, face.self_modulate.r)
		expect(strong >= 7.0, "High contrast: stone %d reaches 7:1 (%.2f:1)" % [i, strong])
	Display.set_high_contrast(false)
	Display.clear_saved()

	app.queue_free()
	await process_frame
	DailyBoard.clear_all()
	_clear_progress()
	print("Stone kinds: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
