extends SceneTree
## Case file checks for Stillness Detective: every case summarises its five clues
## in order, names the finding that Rules.answer accepts, closes with text, and
## its keepsake and the new Copy strings avoid the hidden-rule phrasings. Also
## checks closed_count on hand-built saves.

const Rules = preload("res://scripts/case_rules.gd")
const Library = preload("res://scripts/case_library.gd")
const CaseFile = preload("res://scripts/case_file.gd")
const Copy = preload("res://scripts/copy.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	_check_cases()
	_check_copy()
	_check_closed_count()
	print("Stillness Detective case file: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


## The option text Rules.answer accepts as correct, found by trying every index on
## a complete case.
func _accepted_text(spec: Dictionary) -> String:
	var clue_ids: Array = []
	for clue in spec["clues"]:
		clue_ids.append(String(clue["id"]))
	var state: Dictionary = Rules.restore_case(1000, "standard", String(spec["id"]), clue_ids, false)
	var order: Array = state["options"]
	for i in range(order.size()):
		var result: Dictionary = Rules.answer(state, i)
		if bool(result["ok"]) and bool(result["correct"]):
			for option in spec["options"]:
				if String(option["id"]) == String(order[i]):
					return String(option["text"])
	return ""


func _contains_hidden(text: String) -> String:
	var lowered: String = text.to_lower()
	for phrase in Copy.HIDDEN_RULE_WORDS:
		if lowered.contains(String(phrase)):
			return String(phrase)
	return ""


func _check_cases() -> void:
	for spec in Library.all():
		var id: String = String(spec["id"])
		var card: Dictionary = CaseFile.summary(spec)
		var clues: Array = card["clues"]
		expect(clues.size() == 5, "%s summary has five clues" % id)
		var expected_titles: Array = []
		for clue in spec["clues"]:
			expected_titles.append(String(clue["title"]))
		var got_titles: Array = []
		for clue in clues:
			got_titles.append(String(clue["title"]))
			expect(String(clue["title"]) != "" and String(clue["note"]) != "", "%s clue '%s' has a title and a note" % [id, clue["title"]])
		expect(got_titles == expected_titles, "%s summary lists the clues in play order" % id)
		expect(String(card["title"]) == String(spec["title"]), "%s summary carries the title" % id)
		var accepted: String = _accepted_text(spec)
		expect(accepted != "", "%s has an option that Rules.answer accepts" % id)
		expect(String(card["answer"]) == accepted, "%s finding is the accepted option text" % id)
		expect(String(card["closing"]) != "", "%s has a closing line" % id)
		var text: String = CaseFile.as_text(spec)
		for clue in clues:
			expect(text.contains(String(clue["title"])), "%s as_text contains clue '%s'" % [id, clue["title"]])
		expect(text.contains(String(card["answer"])), "%s as_text contains the finding" % id)
		expect(text.contains("Evidence") and text.contains("Finding: "), "%s as_text has the Evidence and Finding lines" % id)
		var phrase: String = _contains_hidden(text)
		expect(phrase == "", "%s case file text avoids hidden-rule phrasing (found '%s')" % [id, phrase])


func _check_copy() -> void:
	var strings: Array = [Copy.CASE_FILE_BUTTON, Copy.CASE_FILE_CLOSE, Copy.CASES_CLOSED]
	for text in strings:
		var phrase: String = _contains_hidden(String(text))
		expect(phrase == "", "copy '%s' avoids hidden-rule phrasing (found '%s')" % [text, phrase])
	expect(Copy.CASES_CLOSED % [1, 5] == "1 of 5 cases closed", "the closed-count line formats")


func _check_closed_count() -> void:
	expect(CaseFile.closed_count({}) == 0, "an empty save has no closed cases")
	expect(CaseFile.closed_count({"cases": {}}) == 0, "a save with no case entries has no closed cases")
	var hand_built: Dictionary = {"cases": {
		"teahouse": {"seed": 1, "revealed": [], "solved": true},
		"sleeper": {"seed": 2, "revealed": [], "solved": false},
		"attic": {"seed": 3, "revealed": [], "solved": true},
		"not_a_case": {"seed": 4, "revealed": [], "solved": true},
	}}
	expect(CaseFile.closed_count(hand_built) == 2, "closed_count counts solved cases and ignores unknown ids")
	expect(CaseFile.closed_count({"cases": {"teahouse": "broken"}}) == 0, "closed_count ignores wrong-typed entries")
