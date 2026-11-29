extends SceneTree
## Save and load checks for Stillness Detective: round trip, corrupt files,
## wrong types and fallbacks to a fresh case.

const Content = preload("res://scripts/case_content.gd")
const Rules = preload("res://scripts/case_rules.gd")
const Progress = preload("res://scripts/progress.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _cleanup() -> void:
	for suffix in ["", ".tmp"]:
		if FileAccess.file_exists(Progress.FILE_PATH + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH + suffix))


func _write_raw(text: String) -> void:
	var file := FileAccess.open(Progress.FILE_PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _initialize() -> void:
	_cleanup()
	var fresh: Dictionary = Progress.fresh()
	expect(Progress.validated(fresh) == fresh, "fresh data validates as itself")
	expect(Progress.validated(null) == fresh, "null falls back to fresh")
	expect(Progress.validated([]) == fresh, "an array falls back to fresh")
	expect(Progress.load_saved() == fresh, "no save file loads as fresh")

	var good: Dictionary = {"version": 1, "seed": 42, "pace": "slow",
		"revealed": ["floor_ring", "ticking"], "solved": false}
	var wrong: Array = [
		{"version": 2, "seed": 42, "pace": "slow", "revealed": [], "solved": false},
		{"version": 1, "seed": -1, "pace": "slow", "revealed": [], "solved": false},
		{"version": 1, "seed": 1.5, "pace": "slow", "revealed": [], "solved": false},
		{"version": 1, "seed": 42, "pace": "fast", "revealed": [], "solved": false},
		{"version": 1, "seed": 42, "pace": "slow", "revealed": "floor_ring", "solved": false},
		{"version": 1, "seed": 42, "pace": "slow", "revealed": ["nope"], "solved": false},
		{"version": 1, "seed": 42, "pace": "slow", "revealed": ["ticking", "ticking"], "solved": false},
		{"version": 1, "seed": 42, "pace": "slow", "revealed": [], "solved": "yes"},
		{"version": 1, "seed": 42, "pace": "slow", "revealed": ["ticking"], "solved": true},
	]
	expect(Progress.validated(good)["revealed"] == ["floor_ring", "ticking"],
		"good saved clues are kept in order")
	for i in range(wrong.size()):
		expect(Progress.validated(wrong[i]) == fresh, "bad save %d falls back to fresh" % i)

	expect(Progress.validated(good)["pace"] == "gentle", "a legacy slow save loads as gentle")
	var legacy_normal: Dictionary = good.duplicate()
	legacy_normal["pace"] = "normal"
	expect(Progress.validated(legacy_normal)["pace"] == "standard", "a legacy normal save loads as standard")
	var case_state: Dictionary = Progress.to_case(good)
	expect(Rules.revealed_clues(case_state) == ["floor_ring", "ticking"],
		"a saved case restores its found clues")
	expect(String(case_state["pace"]) == "gentle", "a saved case restores its pace")
	var all_ids: Array = Content.CLUE_IDS.duplicate()
	var finished: Dictionary = Rules.restore_case(42, "standard", all_ids, true)
	expect(Progress.save(Progress.from_case(finished)), "a solved case saves")
	var reloaded: Dictionary = Progress.load_saved()
	expect(reloaded["solved"] and reloaded["revealed"].size() == Content.CLUE_IDS.size(),
		"a solved case round trips through the file")
	expect(Progress.from_case(Progress.to_case(reloaded)) == reloaded,
		"to_case and from_case are inverse for saved facts")
	var holds: Dictionary = Progress.to_case(Progress.from_case(Rules.restore_case(42, "standard", ["ticking"], false)))
	expect(holds["progress"]["floor_ring"] == 0.0 and holds["open_note"] == "",
		"holds and notes are not restored after launch")

	_write_raw("{not json")
	expect(Progress.load_saved() == fresh, "corrupt JSON loads as fresh")
	_write_raw("{\"version\": 1, \"seed\": \"x\", \"pace\": \"slow\", \"revealed\": [], \"solved\": false}")
	expect(Progress.load_saved() == fresh, "wrong-typed JSON loads as fresh")
	_write_raw(JSON.stringify(good))
	expect(Progress.load_saved()["seed"] == 42, "a clean file loads its seed")
	expect(Progress.load_saved()["pace"] == "gentle", "a file with the old slow pace loads as gentle")

	_cleanup()
	expect(not FileAccess.file_exists(Progress.FILE_PATH), "cleanup removes the save file")
	print("Stillness Detective progress: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
