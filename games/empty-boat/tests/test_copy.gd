extends SceneTree
## Copy checks: onboarding names the controls only, nothing player-facing gives the hidden
## rule away, store copy makes no benefit claims, and hints follow repeated losses.

const Copy = preload("res://scripts/copy.gd")
var checks: int = 0
var failures: int = 0
const BENEFIT_WORDS: PackedStringArray = ["calm your", "relax", "reduce stress", "health", "memory", "cognitive", "brain", "therapy", "mindful", "wellbeing", "lower anxiety"]


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _contains_any(text: String, words: PackedStringArray) -> String:
	var lower: String = text.to_lower()
	for word in words:
		if lower.contains(word.to_lower()):
			return word
	return ""


func _initialize() -> void:
	var how: String = Copy.HOW_TO_PLAY
	expect(_contains_any(how, Copy.HIDDEN_RULE_WORDS) == "", "onboarding never contains a hidden-rule word (found '%s')" % _contains_any(how, Copy.HIDDEN_RULE_WORDS))
	expect(how.to_lower().contains("left") and how.to_lower().contains("drag"), "onboarding names the steering controls")
	expect(how.to_lower().contains("piece"), "onboarding names the piece buttons")
	expect(Copy.HIDDEN_RULE_WORDS.size() >= 10, "the hidden-rule word list is substantial")
	expect(_contains_any(Copy.TITLE + " " + Copy.TAGLINE, Copy.HIDDEN_RULE_WORDS) == "", "the title and tagline do not give the rule away")

	var store: String = FileAccess.get_file_as_string("res://docs/store/en-US.json")
	expect(store != "", "the store copy file is present")
	expect(_contains_any(store, Copy.HIDDEN_RULE_WORDS) == "", "store copy does not give the hidden rule away (found '%s')" % _contains_any(store, Copy.HIDDEN_RULE_WORDS))
	expect(_contains_any(store, BENEFIT_WORDS) == "", "store copy makes no wellbeing or benefit claim (found '%s')" % _contains_any(store, BENEFIT_WORDS))

	expect(Copy.hint_for(0) == "" and Copy.hint_for(1) == "", "no hint before the same stretch is lost twice")
	expect(Copy.hint_for(2) == Copy.HINT_QUESTION, "the first hint after two losses is a question")
	expect(Copy.hint_for(3) == Copy.HINT_QUESTION, "the question hint stays until the fourth loss")
	expect(Copy.hint_for(4) == Copy.HINT_PLAIN, "the plainer hint follows four losses")
	expect(Copy.HINT_QUESTION.ends_with("?"), "the first hint is a question")

	print("Empty Boat copy: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
