extends SceneTree
## Slowstep wording checks: How to play explains controls only, prompts and store copy
## never give the hidden rule away, hints appear only after repeated heavy walks, and
## the store draft stays within store limits.

const Copy = preload("res://scripts/copy.gd")
const Rules = preload("res://scripts/slowstep_rules.gd")
const STORE_PATH: String = "res://docs/store/en-US.json"
const BENEFIT_WORDS: PackedStringArray = [
    "calm", "relax", "stress", "health", "wellbeing", "well-being", "mindful", "meditat",
    "cognitive", "memory", "therapy", "anxiety", "heal", "focus",
]
var checks: int = 0
var failures: int = 0
var _WORD_BREAKS: RegEx = RegEx.create_from_string("[^a-z']+")


func expect(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + what)


## Whole-word match for the hidden-rule list ("rush" must not match "brush"); substring
## match for benefit words, so "meditat" also catches "meditation".
func _contains_any(text: String, words: PackedStringArray, whole_words: bool = true) -> String:
    var lower: String = text.to_lower()
    var spaced: String = " " + _WORD_BREAKS.sub(lower, " ", true).strip_edges() + " "
    for word in words:
        var needle: String = str(word).to_lower()
        if whole_words and spaced.contains(" " + needle + " "):
            return word
        if not whole_words and lower.contains(needle):
            return word
    return ""


func _initialize() -> void:
    _check_how_to_play()
    _check_prompts()
    _check_hints()
    _check_store()
    print("Slowstep copy: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)


func _check_how_to_play() -> void:
    var found: String = _contains_any(Copy.HOW_TO_PLAY, Copy.HIDDEN_RULE_WORDS)
    expect(found == "", "How to play does not contain the hidden rule word '%s'" % found)
    expect(Copy.HOW_TO_PLAY.contains("Step"), "How to play names the Step control")
    expect(Copy.HOW_TO_PLAY.to_lower().contains("space bar"), "How to play names the space bar")
    expect(Copy.HOW_TO_PLAY.contains("Short") and Copy.HOW_TO_PLAY.contains("Medium") and Copy.HOW_TO_PLAY.contains("Long"),
        "How to play names the three walk lengths")
    expect(Copy.HOW_TO_PLAY.contains("Gallery"), "How to play says where finished walks go")
    expect(Copy.HIDDEN_RULE_WORDS.size() >= 10, "the hidden-rule word list is populated")
    var first_found: String = _contains_any(Copy.FIRST_STEP, Copy.HIDDEN_RULE_WORDS)
    expect(first_found == "", "the first-run step prompt does not contain the hidden rule word '%s'" % first_found)
    var recovered_found: String = _contains_any(Copy.SAVE_RECOVERED, Copy.HIDDEN_RULE_WORDS)
    expect(recovered_found == "", "the save recovery notice does not contain the hidden rule word '%s'" % recovered_found)


func _check_prompts() -> void:
    for line in Rules.PROMPTS:
        var found: String = _contains_any(str(line), Copy.HIDDEN_RULE_WORDS)
        expect(found == "", "prompt '%s' does not give the rule away (%s)" % [line, found])


func _check_hints() -> void:
    expect(Copy.hint_for(Rules.hint_stage(0)) == "", "no hint on the first run")
    expect(Copy.hint_for(Rules.hint_stage(1)) == "", "no hint after one heavy walk")
    expect(Copy.hint_for(Rules.hint_stage(2)) == Copy.HINT_QUESTION, "first hint is a question after two heavy walks")
    expect(Copy.hint_for(Rules.hint_stage(4)) == Copy.HINT_PLAIN, "later hint is plainer after four heavy walks")
    expect(Copy.HINT_QUESTION.ends_with("?"), "the first hint is a question")


func _check_store() -> void:
    var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(STORE_PATH))
    expect(typeof(parsed) == TYPE_DICTIONARY, "store JSON parses")
    if typeof(parsed) != TYPE_DICTIONARY:
        return
    var store: Dictionary = parsed
    expect(str(store.get("game_slug")) == "slowstep", "store game_slug is slowstep")
    expect(str(store.get("status")).begins_with("draft"), "store status is a draft")
    var apple: Dictionary = store["apple"]
    var play: Dictionary = store["google_play"]
    expect(str(apple["name"]).length() <= 30, "App Store name is 30 characters or fewer")
    expect(str(apple["subtitle"]).length() <= 30, "App Store subtitle is 30 characters or fewer")
    expect(str(apple["keywords"]).to_utf8_buffer().size() <= 100, "App Store keywords are 100 bytes or fewer")
    expect(str(play["title"]).length() <= 30, "Play title is 30 characters or fewer")
    expect(str(play["short_description"]).length() <= 80, "Play short description is 80 characters or fewer")
    for text in [apple["description"], play["full_description"], apple["subtitle"], play["short_description"]]:
        var rule: String = _contains_any(str(text), Copy.HIDDEN_RULE_WORDS)
        expect(rule == "", "store copy does not reveal the rule ('%s')" % rule)
        var benefit: String = _contains_any(str(text), BENEFIT_WORDS, false)
        expect(benefit == "", "store copy makes no benefit claim ('%s')" % benefit)
    var decisions: Dictionary = store["release_decisions"]
    expect(str(decisions["bundle_id"]) == "com.streamentry.slowstep", "bundle id follows the package pattern")
    expect(str(decisions["audience_fit_45_plus"]) == "unknown", "audience fit is recorded as unknown")
    expect(str(decisions["automatic_release"]) == "not requested", "automatic release is not requested")
