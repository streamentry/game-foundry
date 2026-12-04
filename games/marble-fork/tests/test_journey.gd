extends SceneTree

const Names = preload("res://scripts/board_names.gd")
const SAVE_PATH := "user://marble_fork_v1.cfg"
const BANNED := ["streak", "don't", "lose", "hurry", "miss"]

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: " + label)

func run() -> void:
	# Back up the saved progress file so the test leaves no trace.
	var had_save := FileAccess.file_exists(SAVE_PATH)
	var backup := PackedByteArray()
	if had_save:
		var src := FileAccess.open(SAVE_PATH, FileAccess.READ)
		if src != null:
			backup = src.get_buffer(src.get_length())
			src.close()

	# Names checks (no scene needed).
	var seen := {}
	var all_ok := Names.NAMES.size() == 60
	for n in Names.NAMES:
		var s: String = str(n)
		if s.is_empty() or s.length() > 18 or seen.has(s):
			all_ok = false
		seen[s] = true
	check(all_ok, "Names.NAMES has 60 distinct, non-empty entries of at most 18 chars")
	check(Names.set_for(0) == "Orchard", "set_for(0) is Orchard")
	check(Names.set_for(59) == "Observatory", "set_for(59) is Observatory")

	var scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame

	# Title shows the board name.
	scene.open_board(6)
	check(scene.title_label.text.contains("Bee Path"), "title contains Bee Path after open_board(6)")

	# Empty progress.
	scene.done = {}
	scene.open_board(0)
	check(scene.finishes_found() == 0, "finishes_found() is 0 with no progress")
	check(scene.journey_label.text.contains("0 / 120"), "journey text shows 0 / 120")

	# Solving A on board 0 raises the count to 1.
	scene.change_target(0)
	var m = scene.R.hint(scene.board, scene.R.TARGETS[0], {})
	scene.tap(m.x)
	scene.tap(m.y)
	check(scene.finishes_found() == 1, "finishes_found() is 1 after solving board 0 A")
	check(scene.journey_label.text.contains("1 / 120"), "journey text updates to 1 / 120")

	# Junk keys are ignored.
	scene.done = {"x": true, "999:0": true, "1:5": true}
	scene.refresh()
	check(scene.finishes_found() == 0, "junk and out-of-range keys are not counted")

	# Nine other finishes, then board 0 B makes ten: milestone message.
	var fake := {}
	for i in range(1, 10):
		fake["%d:0" % i] = true
	scene.done = fake
	scene.open_board(0)
	scene.change_target(1)
	m = scene.R.hint(scene.board, scene.R.TARGETS[1], {})
	scene.tap(m.x)
	scene.tap(m.y)
	check(scene.finishes_found() == 10, "finishes_found() is 10 after the tenth finish")
	check(scene.message.contains("10 finishes"), "milestone message shown at 10 finishes")

	# Solving the same goal again does not repeat the milestone.
	scene.open_board(0)
	scene.change_target(1)
	m = scene.R.hint(scene.board, scene.R.TARGETS[1], {})
	scene.tap(m.x)
	scene.tap(m.y)
	check(not scene.message.contains("10 finishes"), "milestone not repeated for an already-done goal")
	check(scene.finishes_found() == 10, "repeat solve does not change the count")

	# Milestone copy.
	check(scene.milestone_text(120) == "Every finish found.", "milestone_text(120) is Every finish found.")
	check(scene.milestone_text(0) == "Next mark at 10 finishes.", "milestone_text(0) names the first mark")
	var banned_hit := ""
	for f in range(0, 121):
		var line: String = scene.milestone_text(f).to_lower()
		for w in BANNED:
			if line.contains(w):
				banned_hit = line
	check(banned_hit == "", "milestone copy avoids banned words")

	scene.queue_free()
	await process_frame

	# Restore the saved progress file exactly as it was.
	if had_save:
		var dst := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
		if dst != null:
			dst.store_buffer(backup)
			dst.close()
	elif FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))

	print("test_journey: checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
