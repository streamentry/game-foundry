extends SceneTree
## Onboarding copy and hints: controls only, no hidden rule, no benefit claims;
## hints wait for repeated failure; Slow pace is never stricter than Normal.

const Copy = preload("res://scripts/copy.gd")
const Rules = preload("res://scripts/dust_rules.gd")
const Progress = preload("res://scripts/progress.gd")
const PlayScreen = preload("res://scripts/screen_play.gd")
const BENEFIT_WORDS: PackedStringArray = [
	"calm", "relax", "stress", "anxiety", "memory", "cognit", "health", "mindful", "brain",
	"wellbeing", "well-being", "therapy", "therapeutic", "mood", "meditat", "heal",
]
var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	var how: String = Copy.HOW_TO_PLAY.to_lower()
	expect(how.length() > 200, "the how-to-play text is present")
	for word in ["stone", "reed", "pool", "sweep", "placement", "palette"]:
		expect(how.find(word) != -1, "how to play names '%s'" % word)
	expect(Copy.HIDDEN_RULE_WORDS.size() >= 5, "the hidden-rule word list has at least five entries")
	for word in Copy.HIDDEN_RULE_WORDS:
		expect(how.find(String(word).to_lower()) == -1, "how to play does not contain the hidden rule phrase '%s'" % word)

	var overlay: String = " ".join(Copy.OVERLAY_PARAGRAPHS).to_lower()
	for word in Copy.HIDDEN_RULE_WORDS:
		expect(overlay.find(String(word).to_lower()) == -1, "the first-run overlay does not contain the hidden rule phrase '%s'" % word)
	var all_copy: String = " ".join([Copy.HOW_TO_PLAY, Copy.HINT_QUESTION, Copy.HINT_PLAIN, Copy.START_TEXT,
		Copy.LOCKED_TEXT, Copy.SWEEP_ARM_TEXT, Copy.SAVE_FAILED_TEXT, Copy.ALL_PASSED_TEXT, Copy.RESTART_TEXT, Copy.PLACED_TEXT]).to_lower()
	for word in BENEFIT_WORDS:
		expect(all_copy.find(word) == -1, "copy makes no benefit claim containing '%s'" % word)

	# Hints: none before the threshold, a question first, then plainer
	var base: Dictionary = Progress.fresh()
	expect(Rules.hint_level(0) == 0 and Rules.hint_level(1) == 0, "no hint after zero or one failure")
	expect(Copy.HINT_QUESTION.ends_with("?"), "the first hint is a question")
	base["failed_garden"] = int(base["run"]["garden"])
	base["failures"] = 1
	expect(Rules.hint_level(Progress.failures_here(base)) == 0, "no hint shown after one failure")
	base["failures"] = 2
	expect(Rules.hint_level(Progress.failures_here(base)) == 1, "the question hint shows after two failures")
	base["failures"] = 3
	expect(Rules.hint_level(Progress.failures_here(base)) == 2, "a plainer hint shows after more failures")
	base["failed_garden"] = int(base["run"]["garden"]) + 1
	expect(Rules.hint_level(Progress.failures_here(base)) == 0, "failures on another garden do not trigger this garden's hint")

	# Pace: the slower option is never stricter, and the rules do not read pace at all
	expect(float(PlayScreen.PACE_SPEEDS[0]) <= float(PlayScreen.PACE_SPEEDS[1]), "Slow pace is never stricter than Normal")
	expect(int(Progress.default_settings()["pace"]) == 1, "Normal is the default pace")
	expect(Progress.TEXT_PERCENTS == [100, 125, 150], "text sizes are 100, 125 and 150 percent")
	print("Dust & Gold copy: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
