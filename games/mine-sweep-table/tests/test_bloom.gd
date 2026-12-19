extends SceneTree
const I18n = preload("res://scripts/i18n.gd")
## The field blooms: on a won board every mine (flagged or still hidden) draws as a paper flower and
## is named "cleared"; no safe square blooms. Animated, the flowers grow from 0.2 to exactly 1.0 and
## are at rest after about 0.6 s; with Reduce motion they are at rest at once. A new board clears
## them, a lost board never shows them, and game state does not wait for the tweens.
const R = preload("res://scripts/rules.gd")
const Cell = preload("res://scripts/cell.gd")
const SAVE := "user://mine_sweep_v1.json"
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	# English assertions hold on any machine language (the locale gate sets its own).
	I18n.forced_device = "en"
	TranslationServer.set_locale("en")
	var watchdog := create_timer(120.0)
	watchdog.timeout.connect(func() -> void:
		push_error("bloom watchdog")
		quit(1))
	call_deferred("_run")


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


## Waits about `seconds` of real time, so tweens driven by the frame clock can finish.
func _wait_real(seconds: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(seconds * 1000.0):
		await process_frame


func _clean_save() -> void:
	for p in [SAVE, SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


## Plays through the game's own methods: the first dig, then hints, until the board is won or stuck.
func _win(scene: Node) -> bool:
	var guard := 0
	while scene.st["phase"] != "won" and guard < 600:
		guard += 1
		if scene.st["phase"] == "ready":
			scene.tap_cell(scene.qa_first_cell())
		elif scene.st["phase"] == "play":
			scene.hint()
		else:
			break
	return scene.st["phase"] == "won"


func _any_bloom(scene: Node) -> bool:
	for i in R.size(scene.st):
		var c: Cell = scene.board.cell(i)
		if c.bloom or c.bloom_scale != 1.0:
			return true
	return false


func _run() -> void:
	_clean_save()
	root.size = Vector2i(375, 667)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	await _settle(5)

	# A won board, instant: every mine blooms at rest, named as cleared, no safe square blooms.
	scene.qa_reset(4242, 0)
	await _settle()
	expect(_win(scene), "the board can be won with hints")
	await _settle()
	var mines: Array = scene.st["mines"]
	expect(mines.size() > 0, "the won board has mines")
	var mine_set := {}
	for m in mines:
		mine_set[int(m)] = true
	var all_bloom := true
	var all_rest := true
	var all_cleared := true
	for m in mines:
		var c: Cell = scene.board.cell(int(m))
		all_bloom = all_bloom and c.bloom
		all_rest = all_rest and c.bloom_scale == 1.0
		all_cleared = all_cleared and c.accessibility_name.contains("cleared")
	expect(all_bloom, "every mine on a won board blooms")
	expect(all_rest, "instant blooms rest at exactly 1.0")
	expect(all_cleared, "every mine on a won board is named cleared")
	var stray := false
	for i in R.size(scene.st):
		if not mine_set.has(i) and (scene.board.cell(i).bloom or scene.board.cell(i).accessibility_name.contains("cleared")):
			stray = true
	expect(not stray, "no safe square blooms or is named cleared")
	var m0: int = int(mines[0])
	var cols: int = int(scene.st["w"])
	expect(scene.board.cell(m0).accessibility_name == "Row %d, column %d, mine, cleared" % [m0 / cols + 1, m0 % cols + 1],
		"a cleared mine is named in the whole-sentence format")

	# An animated win: the flowers grow from 0.2 and settle at exactly 1.0 within about 1.2 s.
	scene.qa_reset(5151, 0)
	scene.instant = false
	scene.reduced_motion = false
	scene.motion.reduced_motion = false
	await _settle()
	expect(_win(scene), "a second board can be won with animation on")
	var growing := false
	for m in scene.st["mines"]:
		if scene.board.cell(int(m)).bloom_scale < 1.0:
			growing = true
	expect(growing, "animated blooms start below full size, at 0.2")
	await _wait_real(1.2)
	var settled := true
	for m in scene.st["mines"]:
		var c: Cell = scene.board.cell(int(m))
		settled = settled and c.bloom and c.bloom_scale == 1.0
	expect(settled, "after 1.2 s every bloom is exactly 1.0")

	# Reduce motion: the same win is at rest at once, with no tween.
	scene.qa_reset(6161, 0)
	scene.instant = false
	scene.reduced_motion = true
	scene.motion.reduced_motion = true
	await _settle()
	expect(_win(scene), "a third board can be won with Reduce motion on")
	var at_once := true
	for m in scene.st["mines"]:
		at_once = at_once and scene.board.cell(int(m)).bloom_scale == 1.0
	expect(at_once, "Reduce motion sets every bloom at rest at once")
	scene.reduced_motion = false
	scene.motion.reduced_motion = false

	# A new board clears the blooms, and none of them comes back from an old tween.
	scene.instant = true
	scene.start_board(0, false, true)
	await _settle()
	await _wait_real(0.4)
	expect(scene.st["phase"] == "ready", "a new board starts unplayed")
	expect(not _any_bloom(scene), "a new board shows no blooms")

	# A lost board never shows blooms.
	scene.qa_mode("lose")
	await _settle()
	expect(scene.st["phase"] == "lost", "the lose mode ends in a loss")
	var lost_bloom := false
	var lost_cleared := false
	for i in R.size(scene.st):
		var c: Cell = scene.board.cell(i)
		lost_bloom = lost_bloom or c.bloom or c.bloom_scale != 1.0
		lost_cleared = lost_cleared or c.accessibility_name.contains("cleared")
	expect(not lost_bloom, "a lost board shows no blooms")
	expect(not lost_cleared, "a lost board names no cell cleared")

	scene.queue_free()
	await _settle()
	_clean_save()
	print("bloom checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
