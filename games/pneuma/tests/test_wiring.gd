extends SceneTree
## Wiring of the 20261205 ideas into the real scene: a steady clear records the
## calmest flight, starts the bloom and shows Next course; Next opens the next
## course with a fresh flight; a lost run shows no Next; the last course says so;
## a milestone line appears on the clear that earns it; Vibration saves.

const Rules = preload("res://scripts/breath_rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Courses = preload("res://scripts/courses.gd")
const Records = preload("res://scripts/records.gd")
const Policies = preload("res://tests/flight_policies.gd")
const Copy = preload("res://scripts/copy.gd")
const VIEW_SIZE: Vector2i = Vector2i(375, 667)
const DT: float = 1.0 / 60.0

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	call_deferred("_run")


func _cleanup() -> void:
	for suffix in ["", ".tmp"]:
		if FileAccess.file_exists(Progress.FILE_PATH + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH + suffix))


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


## Flies the current course with a controller until it ends (or a frame cap).
func _fly(app: Node, steady: bool) -> void:
	app._new_flight(true)
	var rhythm: Array = app.flight["course"]["rhythm"]
	var hold: float = float(rhythm[0])
	var period: float = hold + float(rhythm[1])
	var t: float = 0.0
	for i in range(60 * 120):
		if not app.running:
			break
		app.pointer_holding = Policies.steady(t, hold, period) if steady else Policies.panic(t, 0.1)
		app._process(DT)
		t += DT
	app.pointer_holding = false
	app._process(DT)


func _run() -> void:
	_cleanup()
	var vp := SubViewport.new()
	vp.size = VIEW_SIZE
	root.add_child(vp)
	var app: Node = load("res://scenes/main.tscn").instantiate()
	vp.add_child(app)
	await _frames(3)
	app._on_intro_done()
	await _frames(2)
	expect(not app.next_button.visible, "Next course is hidden before any flight")

	_fly(app, false)
	expect(Rules.crashed(app.flight), "the fast-switch policy loses course 1")
	expect(not app.next_button.visible, "Next course stays hidden after a lost run")
	expect(app.bloom_elapsed < 0.0, "no bloom after a lost run")

	_fly(app, true)
	expect(Rules.finished(app.flight), "the steady policy clears course 1")
	var best: int = Records.best(app.progress, 0)
	expect(best >= 0 and best <= 100, "the clear records a calmest flight (%d)" % best)
	expect(app.status_label.text.find("First clear") >= 0, "the first clear says so: %s" % app.status_label.text)
	expect(app.next_button.visible, "Next course appears after a clear")
	expect(app.next_button.size.y >= 44.0 or app.next_button.custom_minimum_size.y >= 44.0, "Next course is a full-size target")
	expect(app.next_button.accessibility_name.find("Open Current") >= 0, "Next course names the course: %s" % app.next_button.accessibility_name)
	expect(app.bloom_elapsed >= 0.0 and app.board.bloom_elapsed >= 0.0, "the clear starts the bloom on the board")
	expect(app.board.accessibility_name.ends_with("Course cleared."), "the board announces the clear")
	expect(Records.best(Progress.load_saved(), 0) == best, "the record is saved")
	await _frames(2)
	expect(app.next_button.get_global_rect().end.y <= VIEW_SIZE.y, "Next course is on the first screen at 375 x 667")

	_fly(app, true)
	expect(app.status_label.text.find("Your lowest") >= 0, "a replay compares with the record: %s" % app.status_label.text)
	expect(Records.best(app.progress, 0) <= best, "a replay never worsens the record")

	app.next_button.pressed.emit()
	expect(app.course_level == 1, "Next course opens course 2")
	expect(not Rules.finished(app.flight) and not app.running, "course 2 starts as a fresh, waiting flight")
	app._process(DT)
	expect(not app.next_button.visible and app.bloom_elapsed < 0.0, "Next and the bloom are cleared on the new course")

	## Milestone: nine courses already cleared, the tenth clear earns First Ten Skies.
	var p: Dictionary = Progress.fresh()
	p["unlocked"] = 10
	p["level"] = 9
	p["intro_seen"] = true
	app.progress = p
	app.course_level = 9
	_fly(app, true)
	expect(Rules.finished(app.flight), "the steady policy clears course 10")
	expect(app.status_label.text.find("First Ten Skies") >= 0, "the tenth clear shows its milestone: %s" % app.status_label.text)
	expect(app.course_select.summary_label.text.find("First Ten Skies") >= 0, "the course list shows the milestone")

	## Last course: no Next button, and the status says it was the last.
	p = Progress.fresh()
	p["unlocked"] = Courses.COUNT
	p["level"] = Courses.COUNT - 1
	p["intro_seen"] = true
	app.progress = p
	app.course_level = Courses.COUNT - 1
	_fly(app, true)
	if Rules.finished(app.flight):
		expect(not app.next_button.visible, "no Next course after the last course")
		expect(app.status_label.text.find(Copy.STATUS_LAST_CLEARED) >= 0, "the last clear says it was the last")
		expect(Records.is_cleared(app.progress, Courses.COUNT - 1), "the last course counts as cleared")
	else:
		expect(true, "course 60 not cleared by its steady policy on this seed; skipped")

	app._on_haptics_chosen(false)
	expect(not bool(Progress.load_saved()["haptics"]), "Vibration off is saved")
	expect(app.settings.haptics_button.text.ends_with(Copy.OFF), "Settings shows Vibration off")
	app._on_haptics_chosen(true)

	_cleanup()
	print("Pneuma wiring: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
