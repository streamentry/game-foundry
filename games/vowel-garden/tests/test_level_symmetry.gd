extends SceneTree
## No duplicate levels (QA checklist L3) and word reuse (L10) for Vowel Garden.
## Rotations and reflections do not apply to a word game. Two boards count as duplicates
## when they show the same phrase (case and spacing ignored), or when they have the same
## consonant skeleton (the pattern) and the same set of accepted fills.
## Content words (not THE, BY, AND, OF, A, IN, ON, AT, TO, WITH, FOR) used in more than
## REUSE_CAP phrases fail the test (brief: no word on more than 3 boards).
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Words = preload("res://scripts/accept_words.gd")
const REUSE_CAP := 3
const FUNCTION_WORDS := ["THE", "BY", "AND", "OF", "A", "IN", "ON", "AT", "TO", "WITH", "FOR"]
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	_run()
	print("level symmetry checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


static func _normal(text: String) -> String:
	return " ".join(text.to_upper().split(" ", false))


static func _fits(token: String, word: String) -> bool:
	if token.length() != word.length():
		return false
	for i in range(token.length()):
		var t := token.substr(i, 1)
		var w := word.substr(i, 1)
		if t == "_":
			if Rules.VOWELS.find(w) < 0:
				return false
		elif t != w:
			return false
	return true


## Every accepted phrase that fits the board's pattern, one string per fill.
static func _accepted_phrases(board: Dictionary, words: Array) -> Array:
	var phrases: Array = []
	var first := true
	for token in str(board["pattern"]).split(" ", false):
		var next: Array = []
		for word in words:
			if not _fits(token, word):
				continue
			if first:
				next.append(word)
			else:
				for prefix in phrases:
					next.append(prefix + " " + word)
		phrases = next
		first = false
	return phrases


func _run() -> void:
	expect(Factory.COUNT == 120, "120 levels (found %d)" % Factory.COUNT)
	var words: Array = Array(Words.TEXT.replace("\n", " ").split(" ", false))
	var phrase_owner := {}
	var skeleton_owner := {}
	var reuse := {}
	for index in range(Factory.COUNT):
		var board := Factory.make(index)
		var label := "level %d (%s)" % [index + 1, str(board["name"])]
		var phrase := _normal(Rules.reveal(board, Factory.reference_solution(index)))
		var accepted := _accepted_phrases(board, words)
		expect(accepted.has(phrase), label + " reference phrase is among its accepted fills")
		accepted.sort()
		var skeleton := _normal(str(board["pattern"])) + " | " + "/".join(accepted)

		if phrase_owner.has(phrase):
			expect(false, "%s repeats the phrase of level %d: %s" % [label, int(phrase_owner[phrase]) + 1, phrase])
		phrase_owner[phrase] = index
		if skeleton_owner.has(skeleton):
			expect(false, "%s repeats the skeleton and answers of level %d" % [label, int(skeleton_owner[skeleton]) + 1])
		skeleton_owner[skeleton] = index

		var seen := {}
		for word in phrase.split(" "):
			seen[word] = true
		for word in seen.keys():
			reuse[word] = int(reuse.get(word, 0)) + 1

	expect(phrase_owner.size() == Factory.COUNT, "%d distinct phrases (%d)" % [Factory.COUNT, phrase_owner.size()])
	expect(skeleton_owner.size() == Factory.COUNT, "%d distinct skeletons with accepted answers (%d)" % [Factory.COUNT, skeleton_owner.size()])

	var overused: Array = []
	for word in reuse.keys():
		if FUNCTION_WORDS.has(word):
			continue
		if int(reuse[word]) > REUSE_CAP:
			overused.append("%s in %d" % [word, int(reuse[word])])
	overused.sort()
	expect(overused.is_empty(), "content words on more than %d phrases: %s" % [REUSE_CAP, ", ".join(overused)])
