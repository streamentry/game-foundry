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
const PAPER := Color("#F7EDDA")
const INK_MUTED := Color("#6B4A33")
const ACCENT := Color("#A65A2A")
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


func _normal_box(item: Button) -> StyleBoxFlat:
	return item.get_theme_stylebox("normal") as StyleBoxFlat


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
		var box: StyleBoxFlat = _normal_box(item)
		expect(box != null, "stone %d has a normal stylebox" % i)
		if box == null:
			continue
		match str(kinds[i]):
			"input":
				input_count += 1
				expect(box.border_width_bottom == 4, "input stone %d has a 4 px bottom ledge" % i)
				expect(box.border_width_top <= 3, "input stone %d keeps a slim top edge" % i)
			"sum":
				sum_count += 1
				expect(box.shadow_size == 0, "sum stone %d has no shadow" % i)
				expect(box.bg_color == PAPER, "sum stone %d is paper coloured" % i)
				expect(item.get_theme_color("font_color") == INK_MUTED, "sum stone %d uses muted ink" % i)
				expect(item.get_theme_color("font_disabled_color") == INK_MUTED, "sum stone %d keeps muted ink when disabled" % i)
				expect(Display.ratio(INK_MUTED, PAPER) >= 4.5, "sum stone digits reach 4.5:1 on paper")
			"clue":
				clue_count += 1
				expect(box.border_width_left >= 2, "clue stone %d has a 2 px outline" % i)
				expect(box.shadow_size > 0, "clue stone %d keeps its shadow" % i)
	var bottom_clues: int = 0
	for i in range(4):
		if clues.has(i):
			bottom_clues += 1
	expect(input_count == 4 - bottom_clues, "bottom stones not printed are input stones")
	expect(sum_count + clue_count + input_count == 10, "every stone has exactly one kind")

	var key: Label = app.key_label
	expect(key != null, "key label exists")
	if key != null:
		expect(key.is_visible_in_tree(), "key label is visible")
		expect(key.get_theme_font_size("font_size") >= 16, "key label is at least 16 px")
		expect(key.text.contains("Outlined stones are printed clues"), "key label names the outlined clues")

	app.queue_free()
	await process_frame
	DailyBoard.clear_all()
	_clear_progress()
	print("Stone kinds: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
