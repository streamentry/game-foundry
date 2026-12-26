extends SceneTree
## Saves: version 2 keeps the climbed words, a version 1 save (word cards) keeps the journey and
## starts its board fresh, and nothing on disk can crash the game or lose the journey needlessly.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _cleanup() -> void:
	for suffix in ["", ".tmp"]:
		if FileAccess.file_exists(Progress.FILE_PATH + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH + suffix))


func _write(text: String) -> void:
	var file := FileAccess.open(Progress.FILE_PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _loaded(text: String) -> Dictionary:
	_write(text)
	return Progress.load_saved()


func _initialize() -> void:
	_cleanup()
	var state: Dictionary = Progress.load_saved()
	expect(state == Progress.fresh() and int(state["level"]) == 0 and int(state["unlocked"]) == 1 and state["path"] == [], "no file: ladder 1, nothing climbed")
	expect(not Progress.can_advance(state), "an unsolved ladder cannot be skipped")
	var route: Array = Factory.reference_solution(0)
	expect(not Progress.climb(state, "BOFE") and state["path"] == [], "a refused word changes nothing")
	expect(Progress.climb(state, route[0]) and state["path"] == [route[0]], "a step is added")
	expect(Progress.save(state) and Progress.load_saved() == state, "a half-finished climb comes back exactly")
	for word in route.slice(1):
		expect(Progress.climb(state, word), "%s is climbed" % word)
	expect(Rules.complete(Factory.make(0), state["path"]) and int(state["unlocked"]) == 2 and Progress.can_advance(state), "the win unlocks exactly one more ladder")
	expect(Progress.save(state) and Progress.load_saved() == state, "a finished climb comes back too")
	Progress.set_level(state, 1)
	expect(int(state["level"]) == 1 and state["path"] == [] and not Progress.can_advance(state), "the next ladder starts empty")
	Progress.set_level(state, 999)
	expect(int(state["level"]) == Factory.COUNT - 1, "a ladder number stays in range")

	# What 1.0 wrote: card numbers in "entries".
	for entries in ["[2,1,0]", "[2,1,4]", "[0,0,0]", "\"broken\"", "null"]:
		var old := _loaded('{"version":1,"level":41,"unlocked":57,"entries":%s}' % entries)
		expect(int(old["version"]) == 2 and int(old["level"]) == 41 and int(old["unlocked"]) == 57 and old["path"] == [], "a 1.0 save keeps ladder 42 and 57 unlocked, entries %s" % entries)
		expect(Progress.can_advance(old), "and may go on to a ladder that was open")
		expect(Progress.save(old) and Progress.load_saved() == old, "and is written back as version 2")
	expect(_loaded('{"version":1,"level":7,"unlocked":8}')["level"] == 7, "a 1.0 save without a board still counts")

	# Damage. The journey survives whatever the climb looks like.
	for path in ['["XXXX"]', '["BOFE","MINE"]', '[1,2]', '"FINE"', "null", "{}", '["FINE","FINE"]', '["MINE"]']:
		var hurt := _loaded('{"version":2,"level":0,"unlocked":9,"path":%s}' % path)
		expect(int(hurt["unlocked"]) == 9 and hurt["path"] == [], "a damaged climb is dropped, the journey stays: %s" % path)
	for text in ["", "{", "[]", "7", "null", '{"version":2}', '{"version":3,"level":0,"unlocked":9,"path":[]}', '{"version":2,"level":1.5,"unlocked":9,"path":[]}',
			'{"version":2,"level":-1,"unlocked":9,"path":[]}', '{"version":2,"level":200,"unlocked":200,"path":[]}', '{"version":2,"level":5,"unlocked":2,"path":[]}',
			'{"version":"2","level":0,"unlocked":9,"path":[]}', '{"version":2,"level":0,"unlocked":201,"path":[]}', '{"version":1,"level":"a","unlocked":9}']:
		expect(_loaded(text) == Progress.fresh(), "unreadable save starts fresh: %s" % text)
	_cleanup()
	print("Progress: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
