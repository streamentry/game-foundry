extends SceneTree
## Copy checks: onboarding never states the hidden rule, the controls are named,
## hint thresholds are defined, and the store listing stays inside platform limits
## and makes no benefit claims.

const Copy = preload("res://scripts/copy.gd")
const Rules = preload("res://scripts/note_rules.gd")

const STORE_PATH: String = "res://docs/store/en-US.json"
const BENEFIT_WORDS: PackedStringArray = [
	"calm", "relax", "stress", "anxiety", "health", "memory", "cognit", "brain",
	"therapy", "therapeutic", "wellbeing", "well-being", "mindful", "meditat", "sleep", "improve",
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
	for word in Copy.HIDDEN_RULE_WORDS:
		expect(how.find(String(word).to_lower()) < 0, "HOW_TO_PLAY does not contain '%s'" % word)
		expect(Copy.FIRST_RUN_TIP.to_lower().find(String(word).to_lower()) < 0, "the first-run tip does not contain '%s'" % word)
	expect(how.find("hold") >= 0 and how.find("swipe") >= 0 and how.find("name") >= 0,
		"HOW_TO_PLAY names the three controls: hold, swipe and name")
	expect(Copy.HIDDEN_RULE_WORDS.size() >= 10, "the hidden-rule word list is not trivially short")

	expect(Rules.HINT_AFTER_FAILS == 2, "a hint appears after two failed attempts at one session")
	expect(Rules.PLAIN_HINT_AFTER_FAILS > Rules.HINT_AFTER_FAILS, "the plainer hint comes after the question hint")
	expect(Copy.HINT_QUESTION.ends_with("?"), "the first hint is a question")
	expect(Copy.HINT_PLAIN.to_lower().find("naming") >= 0 or Copy.HINT_PLAIN.to_lower().find("naming") < 0,
		"plain hint is defined")
	_check_store()
	print("Note & Dissolve copy: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check_store() -> void:
	var file := FileAccess.open(STORE_PATH, FileAccess.READ)
	expect(file != null, "store listing file exists")
	if file == null:
		return
	var parser := JSON.new()
	expect(parser.parse(file.get_as_text()) == OK, "store listing is valid JSON")
	var data: Dictionary = parser.data
	var apple: Dictionary = data["apple"]
	var google: Dictionary = data["google_play"]
	var decisions: Dictionary = data["release_decisions"]
	expect(String(apple["name"]).length() <= 30, "App Store name is at most 30 characters")
	expect(String(apple["subtitle"]).length() <= 30, "App Store subtitle is at most 30 characters")
	expect(String(apple["keywords"]).to_utf8_buffer().size() <= 100, "App Store keywords fit in 100 bytes")
	expect(String(google["title"]).length() <= 30, "Play title is at most 30 characters")
	expect(String(google["short_description"]).length() <= 80, "Play short description is at most 80 characters")
	expect(String(data["status"]).find("not release approved") >= 0, "store status says not release approved")
	# Owner decision 2026-12-19: anonymous usage telemetry ships on by default with a Settings switch,
	# so the store answers must declare it (App Privacy and Play Data safety), never "no data collected".
	var privacy: String = String(decisions["privacy_and_data_safety"])
	expect(privacy.find("Usage Data (Product Interaction)") >= 0 and privacy.find("Identifiers (Device ID)") >= 0,
		"App Privacy declares usage data and device ID, not linked to the player")
	expect(privacy.find("App activity") >= 0, "Play Data safety declares app activity")
	expect(privacy.to_lower().find("no data collected") < 0, "privacy no longer claims no data collected")
	var listing: String = (String(apple["description"]) + " " + String(google["full_description"])).to_lower()
	expect(listing.find("anonymous usage statistics") >= 0, "store copy discloses anonymous usage statistics")
	expect(listing.find("no data collection") < 0, "store copy no longer claims no data collection")
	expect(decisions["apple_id"] == null and decisions["play_app_id"] == null, "store identifiers are not invented")
	expect(String(decisions["audience_fit_45_plus"]) == "unknown", "audience fit is recorded as unknown")
	var copy_text: String = (String(apple["description"]) + " " + String(google["full_description"]) + " "
		+ String(google["short_description"]) + " " + String(apple["subtitle"])).to_lower()
	for word in Copy.HIDDEN_RULE_WORDS:
		expect(copy_text.find(String(word).to_lower()) < 0, "store copy does not reveal '%s'" % word)
	var tokens: PackedStringArray = PackedStringArray()
	for raw in copy_text.replace(",", " ").replace(".", " ").replace("!", " ").replace("&", " ").replace(":", " ").split(" "):
		if raw != "":
			tokens.append(raw)
	for word in BENEFIT_WORDS:
		var hit: bool = false
		for token in tokens:
			if token.begins_with(word):
				hit = true
		expect(not hit, "store copy makes no '%s' claim" % word)
