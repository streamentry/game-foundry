extends SceneTree
## Onboarding and hint checks: the first-run text explains controls only and
## never gives away the hidden rule; no text makes a benefit claim; hints wait
## for repeated losses and the second hint is plainer. Store copy is checked too.

const Copy = preload("res://scripts/copy.gd")
const Hints = preload("res://scripts/hints.gd")
const Progress = preload("res://scripts/progress.gd")

const BENEFIT_WORDS: PackedStringArray = [
	"calm", "relax", "stress", "health", "mindful", "meditat", "therap", "memory",
	"cognit", "brain", "wellbeing", "well-being", "anxiety", "emotion", "heal", "benefit",
]
const STORE_PATH: String = "res://docs/store/en-US.json"

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _contains_any(text: String, words: PackedStringArray) -> String:
	var lower: String = text.to_lower()
	for word in words:
		if lower.find(word.to_lower()) >= 0:
			return word
	return ""


func _initialize() -> void:
	_check_onboarding()
	_check_hints()
	_check_claims()
	_check_store()
	print("Pneuma onboarding: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check_onboarding() -> void:
	var hit: String = _contains_any(Copy.HOW_TO_PLAY, Copy.HIDDEN_RULE_WORDS)
	expect(hit == "", "onboarding never states the hidden rule (found '%s')" % hit)
	expect(Copy.HOW_TO_PLAY.to_lower().find("hold") >= 0 and Copy.HOW_TO_PLAY.to_lower().find("let go") >= 0,
		"onboarding names the two controls, hold and let go")
	expect(Copy.HIDDEN_RULE_WORDS.size() >= 10, "the hidden-rule word list is populated")


func _check_hints() -> void:
	expect(Hints.stage(0) == Hints.STAGE_NONE and Hints.stage(1) == Hints.STAGE_NONE, "no hint after one loss")
	expect(Hints.stage(Hints.FIRST_HINT_FAILS) == Hints.STAGE_QUESTION, "the first hint appears after the second loss")
	expect(Hints.stage(Hints.PLAIN_HINT_FAILS - 1) == Hints.STAGE_QUESTION, "the question stays until the plainer hint is due")
	expect(Hints.stage(Hints.PLAIN_HINT_FAILS) == Hints.STAGE_PLAIN, "the plainer hint follows later losses")
	expect(Copy.HINT_QUESTION.ends_with("?") and Copy.HINT_QUESTION.begins_with("Hint"), "the first hint is a question")
	expect(Copy.HINT_PLAIN.length() > 0 and Copy.HINT_PLAIN != Copy.HINT_QUESTION, "the plainer hint is different text")
	expect(Progress.fresh()["fails"][0] == 0, "a new course has no losses")


func _check_claims() -> void:
	var texts: Array = [Copy.HOW_TO_PLAY, Copy.HINT_QUESTION, Copy.HINT_PLAIN, Copy.STATUS_IDLE,
		Copy.STATUS_RISE, Copy.STATUS_GLIDE, Copy.STATUS_CLEARED, Copy.STATUS_RESTART,
		Copy.COURSE_HELP, Copy.SETTINGS_NOTE, Copy.NO_SOUND_NOTE, Copy.APP_NAME]
	for text in texts:
		var word: String = _contains_any(String(text), BENEFIT_WORDS)
		expect(word == "", "no benefit claim in '%s' (found '%s')" % [String(text).left(30), word])


func _check_store() -> void:
	if not FileAccess.file_exists(STORE_PATH):
		expect(false, "store copy file exists at %s" % STORE_PATH)
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(STORE_PATH))
	expect(typeof(parsed) == TYPE_DICTIONARY, "store copy is valid JSON")
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var apple: Dictionary = parsed["apple"]
	var play: Dictionary = parsed["google_play"]
	for block in [apple["description"], play["full_description"]]:
		var hit: String = _contains_any(String(block), Copy.HIDDEN_RULE_WORDS)
		expect(hit == "", "store copy does not reveal the hidden rule (found '%s')" % hit)
		var claim: String = _contains_any(String(block), BENEFIT_WORDS)
		expect(claim == "", "store copy makes no benefit claim (found '%s')" % claim)
	expect(String(apple["name"]).length() <= 30 and String(apple["subtitle"]).length() <= 30, "Apple name and subtitle fit 30 characters")
	expect(String(play["title"]).length() <= 30 and String(play["short_description"]).length() <= 80, "Play title and short description fit their limits")
	expect(String(apple["keywords"]).to_utf8_buffer().size() <= 100, "Apple keywords fit 100 bytes")
	expect(String(parsed["status"]).find("not release approved") >= 0, "store copy is marked not release approved")
