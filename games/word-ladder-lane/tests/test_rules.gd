extends SceneTree
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	var level := {"start": "COLD", "goal": "WARM", "par": 4, "limit": 6, "route": ["CORD", "WORD", "WARD", "WARM"]}
	expect(Rules.valid_level(level), "a real ladder is valid")
	expect(not Rules.valid_level({"start": "COLD", "goal": "BOFE", "par": 4, "limit": 6}), "a goal outside the list is not")
	expect(not Rules.valid_level({"start": "COLD", "goal": "COLD", "par": 0, "limit": 2}), "START is not GOAL")
	expect(Rules.one_letter("COLD", "CORD") and not Rules.one_letter("COLD", "COLD") and not Rules.one_letter("COLD", "WARM"), "one letter, no more and no less")
	expect(not Rules.one_letter("COLD", "COL") and not Rules.one_letter("", ""), "lengths must match")
	expect(Rules.current(level, []) == "COLD" and Rules.current(level, ["CORD"]) == "CORD", "the current word is the last climbed")
	expect(Rules.check_step(level, [], "CORD") == "", "a real word one letter away is a step")
	expect(Rules.check_step(level, [], "COLT") == "", "also when it is on no stored route")
	expect(Rules.check_step(level, [], "COLD") == "same", "the same word is no step")
	expect(Rules.check_step(level, [], "WARM") == "many", "four letters at once is no step")
	expect(Rules.check_step(level, [], "COLX") == "unknown", "a made-up word is no step")
	expect(Rules.check_step(level, ["CORD"], "COLD") == "used", "START cannot be stood on again")
	expect(Rules.check_step(level, ["CORD", "WORD"], "CORD") == "used", "nor can a climbed word")
	var full: Array = ["BOLD", "BALD", "BALL", "BELL", "BELT", "MELT"]
	expect(Rules.valid_path(level, full) and not Rules.complete(level, full), "six steps that miss the goal are legal, not done")
	expect(Rules.check_step(level, full, "MEAT") == "full", "no step without a free rung")
	expect(Rules.complete(level, ["CORD", "WORD", "WARD", "WARM"]), "the shortest route wins")
	expect(Rules.complete(level, ["CORD", "CARD", "WARD", "WARM"]), "so does another one")
	expect(Rules.complete(level, ["GOLD", "GOLF", "WOLF"]) == false, "another word is not the goal")
	expect(Rules.complete(level, ["CORD", "LORD", "WORD", "WARD", "WARM"]), "a detour inside the rungs wins")
	expect(Rules.check_step(level, ["CORD", "WORD", "WARD", "WARM"], "WARY") == "done", "nothing follows the goal")
	for bad in [null, "CORD", ["WARM"], ["CORD", "COLD"], ["CORD", 3], ["CORD", "CORD"], [["CORD"]], ["cord"],
			["CORD", "WORD", "WARD", "WARM", "WARY"], full + ["MEAT"]]:
		expect(not Rules.valid_path(level, bad), "refused as a climb: %s" % str(bad))
	for index in Factory.COUNT:
		expect(Rules.valid_level(Factory.make(index)), "ladder %d is valid" % (index + 1))
	print("Rules: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
