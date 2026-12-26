extends SceneTree
## Hints from any position, not only from START: random climbs on every ladder, each checked with a
## plain search written here. A hint is one step of a true shortest route that uses no climbed word,
## or it says how far to go back, and going back that far (and no less) makes the goal reachable.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Hints = preload("res://scripts/hints.gd")
const Words = preload("res://scripts/words.gd")
const CLIMBS := 2
var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


## Steps from the current word to the goal without the climbed words; 99 when there is no way.
func _left(level: Dictionary, path: Array) -> int:
	var seen := {level["start"]: true}
	for word in path:
		seen[word] = true
	var layer: Array = [Rules.current(level, path)]
	var steps := 0
	while not layer.is_empty():
		if layer.has(level["goal"]):
			return steps
		steps += 1
		var next: Array = []
		for word in layer:
			for other in Words.neighbours(word):
				if not seen.has(other):
					seen[other] = true
					next.append(other)
		layer = next
	return 99


func _check(level: Dictionary, path: Array, where: String) -> void:
	var limit := int(level["limit"])
	var hint: Dictionary = Hints.next_hint(level, path)
	var left := _left(level, path)
	if left <= limit - path.size():
		expect(hint["kind"] == "step", "%s: a hint for a climb that can be won" % where)
		if hint["kind"] != "step":
			return
		var word: String = hint["word"]
		expect(Rules.check_step(level, path, word) == "", "%s: %s is a legal step" % [where, word])
		expect(_left(level, path + [word]) == left - 1, "%s: %s is on a shortest route" % [where, word])
		var now := Rules.current(level, path)
		var i := int(hint["letter"])
		expect(word[i] != now[i] and now.substr(0, i) + word[i] + now.substr(i + 1) == word, "%s: it names the letter that changes" % where)
	else:
		expect(hint["kind"] == "back", "%s: too far away, so the hint is to go back" % where)
		if hint["kind"] != "back":
			return
		var back := int(hint["undo"])
		expect(back >= 1 and back <= path.size(), "%s: a possible number of steps back (%d)" % [where, back])
		var kept := path.slice(0, path.size() - back)
		expect(_left(level, kept) <= limit - kept.size(), "%s: after %d back the goal is in reach" % [where, back])
		if back > 1:
			var more := path.slice(0, path.size() - back + 1)
			expect(_left(level, more) > limit - more.size(), "%s: %d back is not too many" % [where, back])


func _initialize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261226
	var backs := 0
	var positions := 0
	for index in Factory.COUNT:
		var level: Dictionary = Factory.make(index)
		for climb in CLIMBS:
			var path: Array = []
			while path.size() < int(level["limit"]) and not Rules.complete(level, path):
				_check(level, path, "ladder %d after %s" % [index + 1, str(path)])
				positions += 1
				backs += int(Hints.next_hint(level, path)["kind"] == "back")
				var steps: Array = Words.neighbours(Rules.current(level, path)).filter(func(w: String) -> bool: return Rules.check_step(level, path, w) == "")
				if steps.is_empty():
					break
				path = path + [steps[rng.randi_range(0, steps.size() - 1)]]
			if not Rules.complete(level, path):
				_check(level, path, "ladder %d, full after %s" % [index + 1, str(path)])
	expect(backs > 100, "the climbs really got lost (%d)" % backs)
	var done: Dictionary = Factory.make(0)
	expect(Hints.next_hint(done, done["route"])["kind"] == "none", "no hint on a finished ladder")
	# A known word is preferred over a rare one when both are as short.
	var plain := 0
	for index in Factory.COUNT:
		var level: Dictionary = Factory.make(index)
		var path: Array = []
		while not Rules.complete(level, path):
			path = path + [Hints.next_hint(level, path)["word"]]
		plain += int(path.all(func(w: String) -> bool: return Words.is_known(w)))
	expect(plain == Factory.COUNT, "from START, hints use known words only (%d of %d)" % [plain, Factory.COUNT])
	print("hints checks=%d failures=%d positions=%d lost=%d" % [checks, failures, positions, backs])
	quit(1 if failures else 0)
