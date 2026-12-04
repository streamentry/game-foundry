extends SceneTree
## Porch ledger in the real scene: a staged win shows the new milestone and the Play Walt
## next key, Play next starts that neighbour, and a save from before best_kings existed
## still loads (best_kings 0, milestones recomputed from the wins).
const R = preload("res://scripts/rules.gd")
const Save = preload("res://scripts/save.gd")
const Ledger = preload("res://scripts/ledger.gd")
const MAIN := "res://scenes/main.tscn"

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(120.0)
	watchdog.timeout.connect(func() -> void:
		push_error("ledger scene watchdog")
		quit(1))
	call_deferred("_run")


func _spawn() -> Node:
	var scene: Node = load(MAIN).instantiate()
	root.add_child(scene)
	return scene


func _settle(frames: int = 4) -> void:
	for i in range(frames):
		await process_frame


func _free(scene: Node) -> void:
	scene.queue_free()
	await _settle(2)


## Text of every Label under the sheet layer, joined, for substring checks.
func _sheet_text(scene: Node) -> String:
	var out := ""
	for node in scene.sheet_layer.find_children("*", "Label", true, false):
		out += String(node.text) + "\n"
	return out


func _sheet_buttons(scene: Node) -> Array:
	var out: Array = []
	for node in scene.sheet_layer.find_children("*", "Button", true, false):
		out.append(String(node.text))
	return out


func _run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.PATH))
	var scene := _spawn()
	await _settle(3)
	scene.qa_mode("win")
	await _settle(3)
	expect(scene.over and scene.result == "win", "the staged game is won")
	expect(scene.best_kings == 2, "the best kings count is kept from the won game")
	var text := _sheet_text(scene)
	expect(text.contains("New on the ledger: First win, Beat June."), "the result card names the new milestones")
	var buttons := _sheet_buttons(scene)
	expect(buttons.has("Play Walt next"), "the result card offers Play Walt next")
	expect(buttons.has("Play again") and buttons.has("Choose a neighbour"), "Play again and Choose a neighbour stay on the card")

	var saved: Dictionary = scene.read_data()
	expect(int(saved.get("best_kings", -1)) == 2, "best_kings is persisted")
	scene.play_next(1)
	await _settle(2)
	expect(scene.opponent == 1 and scene.next_opponent == 1 and not scene.over, "Play Walt next starts a game against Walt")
	expect(scene.sheet_layer.get_child_count() == 0, "starting the next game closes the result card")
	await _free(scene)

	# Old save: no best_kings key, just the records and a fresh game.
	var old_state := {"history": Save.fresh_history(R.start(), R.DARK), "opponent": 0,
		"next_opponent": 0, "jumps": true, "last_path": [], "coach": 3, "reduced_motion": false,
		"wins": [1, 0, 0], "losses": [0, 0, 0], "draws": [0, 0, 0], "fewest": [31, 0, 0]}
	expect(Save.write(old_state), "the old-format save is written")
	scene = _spawn()
	await _settle(3)
	expect(scene.best_kings == 0, "an old save without best_kings loads with best_kings 0")
	expect(scene.wins == [1, 0, 0] and scene.history.size() == 1 and not scene.over, "an old save keeps its records and game")
	expect(Ledger.earned(scene.wins, scene.best_kings) == ["first_win", "beat_june"], "milestones are recomputed from the old wins")
	await _free(scene)

	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.PATH))
	print("ledger scene checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
