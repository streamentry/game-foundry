extends SceneTree
## Reflection and milestone copy: one plain sentence per koan kind, kept out of the
## how-to text, riddles, tips and nudges, plus the rooms heading and the joining rules.

const Copy = preload("res://scripts/copy.gd")
const RoomData = preload("res://scripts/room_data.gd")

const BANNED: PackedStringArray = [
	"calm", "relax", "mindful", "mind", "brain", "memory", "health", "wellbeing", "great", "amazing",
]
const KINDS: PackedStringArray = [
	"gate", "return", "stillness", "chest", "guardian", "mirror", "rotate", "echoes", "key",
]

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_check_kinds()
	_check_rooms()
	_check_no_leak_into_text()
	_check_milestones()
	_check_heading()
	_check_joining()
	print("Gateless Gate reflection: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _banned_word(text: String) -> String:
	var lower: String = text.to_lower()
	for word in BANNED:
		if lower.contains(word):
			return word
	return ""


func _check_kinds() -> void:
	expect(Copy.REFLECTIONS.size() == KINDS.size(), "exactly the nine koan kinds have a reflection")
	for kind in KINDS:
		expect(Copy.REFLECTIONS.has(kind), "kind %s has a reflection" % kind)
		var text: String = str(Copy.REFLECTIONS.get(kind, ""))
		expect(text != "" and text.length() <= 70, "kind %s reflection is non-empty and at most 70 characters" % kind)
		expect(not text.contains("!"), "kind %s reflection has no exclamation mark" % kind)
		expect(_banned_word(text) == "", "kind %s reflection uses no banned word" % kind)


func _check_rooms() -> void:
	for index in range(RoomData.count()):
		var kinds: Array = RoomData.definition(index)["kinds"]
		var text: String = Copy.reflection(kinds)
		expect(text != "", "room %d has a reflection" % (index + 1))
		expect(text.length() <= 140, "room %d reflection is at most 140 characters" % (index + 1))
		expect(not text.contains("!"), "room %d reflection has no exclamation mark" % (index + 1))
		expect(_banned_word(text) == "", "room %d reflection uses no banned word" % (index + 1))


## A reflection is shown only after a room is passed, so no hint, riddle, tip or the
## how-to text may already contain one.
func _check_no_leak_into_text() -> void:
	var texts: Array = [Copy.HOW_TO_PLAY]
	for index in range(RoomData.count()):
		var def: Dictionary = RoomData.definition(index)
		texts.append(str(def["riddle"]))
		texts.append(str(def["tip"]))
		for nudge in def["nudges"]:
			texts.append(str(nudge))
	for kind in KINDS:
		var sentence: String = str(Copy.REFLECTIONS.get(kind, ""))
		for text in texts:
			expect(not str(text).contains(sentence),
				"no riddle, tip, nudge or how-to text contains the %s reflection" % kind)


func _check_milestones() -> void:
	for passed in [8, 16, 24]:
		expect(Copy.MILESTONE_LINES.has(passed), "a milestone line exists for %d rooms" % passed)
		var line: String = str(Copy.MILESTONE_LINES.get(passed, ""))
		expect(line != "", "the %d-room milestone line is not empty" % passed)
		expect(not line.contains("!"), "the %d-room milestone line has no exclamation mark" % passed)
		expect(_banned_word(line) == "", "the %d-room milestone line uses no banned word" % passed)


func _check_heading() -> void:
	expect(Copy.rooms_heading(7, 24) == "ROOMS — 7 OF 24 PASSED", "the rooms heading shows passed of total")


func _check_joining() -> void:
	expect(Copy.reflection([]) == "", "no kinds give an empty reflection")
	expect(Copy.reflection(["bogus"]) == "", "only unknown kinds give an empty reflection")
	expect(Copy.reflection(["gate", "bogus"]) == Copy.REFLECTIONS["gate"], "unknown kinds are skipped")
	var pair: String = "%s %s" % [Copy.REFLECTIONS["gate"], Copy.REFLECTIONS["return"]]
	expect(Copy.reflection(["gate", "return"]) == pair, "two kinds join in order with a space")
	var triple: String = Copy.reflection(["gate", "return", "key"])
	expect(triple.begins_with(pair + " "), "three kinds use the first two in order")
	expect(triple.ends_with(Copy.REFLECTION_CLOSE), "three kinds end with the closing line")
	expect(not triple.contains(str(Copy.REFLECTIONS["key"])), "the third kind is not listed")
