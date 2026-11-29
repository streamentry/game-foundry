extends SceneTree
## Per-case checks for Stillness Detective. For every case: content shape; the
## twist on every clue (scripted still input reveals it, restless input never
## does, on both settings; Gentle never reveals later than Standard across eight
## traces); the deduction question; the difficulty ramp; the hidden-rule wording;
## and the hint timing. Hints may become plainer, so they are not checked for wording.

const Library = preload("res://scripts/case_library.gd")
const Rules = preload("res://scripts/case_rules.gd")
const Content = preload("res://scripts/case_content.gd")
const Copy = preload("res://scripts/copy.gd")

const DT: float = 0.1
const SLACK_S: float = 0.6
const FAR: Vector2 = Vector2(6.0, 394.0)
const TECHNIQUES: Array = ["settle", "dim", "watch", "lean"]
const MODES: Array = ["intended", "tremor_4px", "brief_lifts", "one_stray",
	"restless_taps", "restless_moves", "repeated_lifts", "wrong_place"]
const MUST_REVEAL: Array = ["intended", "tremor_4px", "brief_lifts"]
const MUST_NOT_REVEAL: Array = ["restless_taps", "restless_moves", "repeated_lifts", "wrong_place"]
const CLUE_COUNT: int = 5
const MAX_STANDARD_SECONDS: float = 10.0

var checks: int = 0
var failures: int = 0
var ramp_rows: PackedStringArray = []
var seen_techniques: Dictionary = {}
var _case_order: Array = []


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	_case_order = Library.all()
	for spec in _case_order:
		_check_content(spec)
		_check_twist(spec)
		_check_question(spec)
		_check_policies(spec)
	expect(seen_techniques.size() == TECHNIQUES.size(), "all four techniques appear across the cases")
	_check_ramp()
	_check_hidden_rule()
	_check_hints()
	print("\n".join(ramp_rows))
	print("Stillness Detective cases: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


static func _sample(touching: bool, focus: Vector2, eyes: bool) -> Dictionary:
	return {"touching": touching, "focus": focus, "eyes_closed": eyes}


## Builds one trace over every clue in order. Each segment starts with one
## lift frame, then runs for the clue's seconds plus a small margin.
func _trace(spec: Dictionary, mode: String) -> Array:
	var out: Array = []
	var anchor: Vector2 = Content.SETTLE_ANCHOR
	var last: Vector2 = anchor
	for clue in spec["clues"]:
		var technique: String = String(clue["technique"])
		var target: String = String(clue["target"])
		var at: Vector2 = anchor if target == "" else spec["targets"][target]["at"]
		var count: int = int(round((float(clue["seconds"]) + SLACK_S) / DT))
		out.append(_sample(false, last, false))
		for i in range(count):
			out.append(_segment_sample(mode, i, count, technique, at, anchor))
		last = anchor if technique == "settle" else at
	return out


func _segment_sample(mode: String, i: int, count: int, technique: String, at: Vector2, anchor: Vector2) -> Dictionary:
	var hold: bool = technique == "watch" or technique == "lean"
	var base: Dictionary
	if technique == "settle":
		base = _sample(false, anchor, false)
	elif technique == "dim":
		base = _sample(false, at, true)
	else:
		base = _sample(true, at, false)
	match mode:
		"tremor_4px":
			base["focus"] = base["focus"] + Vector2(4.0 * float(i % 2), 0.0)
		"brief_lifts":
			if hold and i % 20 >= 18:
				base["touching"] = false
		"one_stray":
			if i == count / 2:
				base = _sample(true, FAR, base["eyes_closed"])
		"restless_taps":
			base["touching"] = i % 5 == 0
		"restless_moves":
			base["focus"] = base["focus"] + Vector2(40.0 * float(i % 2), 0.0)
			if technique == "settle":
				base["touching"] = false
		"repeated_lifts":
			base["touching"] = (i % 13) < 3
		"wrong_place":
			base["focus"] = FAR
			base["touching"] = technique != "dim"
	return base


## Steps a case through samples. Returns when each clue was first revealed.
func _reveal_times(spec: Dictionary, pace: String, samples: Array, seed_value: int = 7) -> Dictionary:
	var state: Dictionary = Rules.new_case(seed_value, pace, String(spec["id"]))
	var times: Dictionary = {}
	var elapsed: float = 0.0
	for sample in samples:
		elapsed += DT
		state = Rules.step(state, DT, sample)["state"]
		for id in Rules.revealed_clues(state):
			if not times.has(id):
				times[id] = elapsed
	return times


func _check_content(spec: Dictionary) -> void:
	var cid: String = String(spec["id"])
	var clues: Array = spec["clues"]
	var ids: Array = []
	for clue in clues:
		ids.append(String(clue["id"]))
	expect(clues.size() == CLUE_COUNT, "%s has five clues" % cid)
	expect(ids.size() == ids.duplicate().size() and _unique(ids), "%s clue ids are unique" % cid)
	var techniques: Dictionary = {}
	for clue in clues:
		var technique: String = String(clue["technique"])
		techniques[technique] = true
		seen_techniques[technique] = true
		expect(TECHNIQUES.has(technique), "%s: %s uses a known technique" % [cid, clue["id"]])
		expect(float(clue["seconds"]) <= MAX_STANDARD_SECONDS, "%s: %s holds at most 10 s on Standard" % [cid, clue["id"]])
		expect((clue["mark"] as Array).size() >= 1, "%s: %s has a mark drawn when found" % [cid, clue["id"]])
		for field in ["title", "cue", "note"]:
			expect(String(clue[field]).strip_edges() != "", "%s: %s has a %s" % [cid, clue["id"], field])
		var after: String = String(clue["after"])
		expect(after == "" or ids.find(after) >= 0 and ids.find(after) < ids.find(String(clue["id"])),
			"%s: %s chains only on an earlier clue" % [cid, clue["id"]])
		if technique == "settle":
			expect(String(clue["target"]) == "", "%s: settle has no target" % cid)
		else:
			expect(spec["targets"].has(String(clue["target"])), "%s: %s names a real target" % [cid, clue["id"]])
	expect(techniques.size() >= 3, "%s mixes at least three techniques" % cid)
	for name in spec["targets"].keys():
		var zone: Dictionary = spec["targets"][name]
		expect(float(zone["r"]) >= Content.TOUCH_MIN_PX / 2.0 / Content.MIN_ROOM_SCALE,
			"%s: target %s is at least 48 px on screen at the smallest room scale" % [cid, name])
	expect((spec["shapes"] as Array).size() >= 10, "%s draws a room of simple shapes" % cid)
	for shape in spec["shapes"]:
		if String(shape["k"]) == "steam":
			expect(ids.has(String(shape["clue"])), "%s: steam is tied to a real clue" % cid)
	var options: Array = spec["options"]
	var option_ids: Array = []
	var option_texts: Array = []
	for option in options:
		option_ids.append(String(option["id"]))
		option_texts.append(String(option["text"]))
	expect(options.size() == 3 and _unique(option_ids) and _unique(option_texts), "%s has three distinct options" % cid)
	expect(option_ids.has(String(spec["correct"])), "%s: the correct option is one of the options" % cid)
	expect(String(spec["question"]).strip_edges() != "" and String(spec["closing"]).strip_edges() != "",
		"%s has a question and a closing paragraph" % cid)


func _check_twist(spec: Dictionary) -> void:
	var cid: String = String(spec["id"])
	var results: Dictionary = {}
	for mode in MODES:
		var samples: Array = _trace(spec, mode)
		results[mode] = {
			"standard": _reveal_times(spec, "standard", samples),
			"gentle": _reveal_times(spec, "gentle", samples),
		}
	expect(results.size() >= 6, "%s: at least six traces" % cid)
	for mode in MUST_REVEAL:
		for clue in spec["clues"]:
			var id: String = String(clue["id"])
			expect((results[mode]["standard"] as Dictionary).has(id),
				"%s: %s reveals on Standard with %s input" % [cid, id, mode])
			expect((results[mode]["gentle"] as Dictionary).has(id),
				"%s: %s reveals on Gentle with %s input" % [cid, id, mode])
	for mode in MUST_NOT_REVEAL:
		expect((results[mode]["standard"] as Dictionary).is_empty(),
			"%s: %s input reveals nothing on Standard" % [cid, mode])
		expect((results[mode]["gentle"] as Dictionary).is_empty(),
			"%s: %s input reveals nothing on Gentle" % [cid, mode])
	for mode in MODES:
		var std: Dictionary = results[mode]["standard"]
		var gen: Dictionary = results[mode]["gentle"]
		for id in std.keys():
			expect(gen.has(id) and float(gen[id]) <= float(std[id]) + 0.0001,
				"%s: %s under %s, Gentle is no later than Standard" % [cid, id, mode])


func _check_question(spec: Dictionary) -> void:
	var cid: String = String(spec["id"])
	var total: int = (spec["clues"] as Array).size()
	var state: Dictionary = Rules.new_case(7, "standard", cid)
	var partial: Dictionary = {}
	for sample in _trace(spec, "intended"):
		state = Rules.step(state, DT, sample)["state"]
		if partial.is_empty() and Rules.revealed_clues(state).size() == total - 1:
			partial = state
	expect(Rules.is_complete(state), "%s: the intended route finds every clue" % cid)
	expect(not partial.is_empty() and not Rules.answer(partial, 0)["ok"],
		"%s: answering with one clue missing is rejected" % cid)
	var correct_count: int = 0
	var options: Array = state["options"]
	for i in range(options.size()):
		var result: Dictionary = Rules.answer(state, i)
		expect(result["ok"], "%s: answering option %d is accepted once complete" % [cid, i])
		if String(options[i]) == String(spec["correct"]):
			correct_count += 1
			expect(result["correct"] and result["state"]["solved"], "%s: the correct option solves the case" % cid)
		else:
			expect(not result["correct"] and not result["state"]["solved"] and result["state"] == state,
				"%s: a wrong option changes nothing" % cid)
	expect(correct_count == 1, "%s: exactly one option is correct" % cid)


## Grasping (finger down everywhere), fighting (taps every 0.5 s) and dodging
## (the focus jitters past tolerance) must each reveal fewer clues than letting
## go, for every case and every seed 1 to 10.
func _check_policies(spec: Dictionary) -> void:
	var cid: String = String(spec["id"])
	var letting: Array = _trace(spec, "intended")
	var policies: Dictionary = {
		"grasping": _trace(spec, "wrong_place"),
		"fighting": _trace(spec, "restless_taps"),
		"dodging": _trace(spec, "restless_moves"),
	}
	for seed_value in range(1, 11):
		var letting_count: int = _reveal_times(spec, "standard", letting, seed_value).size()
		expect(letting_count == CLUE_COUNT, "%s seed %d: letting go finds all five clues" % [cid, seed_value])
		for policy in policies.keys():
			var count: int = _reveal_times(spec, "standard", policies[policy], seed_value).size()
			expect(count < letting_count, "%s seed %d: %s does worse than letting go (%d < %d)" % [cid, seed_value, policy, count, letting_count])


func _check_ramp() -> void:
	var previous_total: float = 0.0
	var first_min_radius: float = 0.0
	var order: int = 0
	for spec in _case_order:
		var cid: String = String(spec["id"])
		var total: float = 0.0
		var longest: float = 0.0
		var smallest: float = INF
		var chained: int = 0
		for clue in spec["clues"]:
			total += float(clue["seconds"])
			longest = maxf(longest, float(clue["seconds"]))
			if String(clue["after"]) != "":
				chained += 1
			var target: String = String(clue["target"])
			if target != "":
				smallest = minf(smallest, float(spec["targets"][target]["r"]))
		if order == 0:
			first_min_radius = smallest
		else:
			expect(total >= previous_total, "%s: holds in total are no shorter than the case before" % cid)
			expect(smallest < first_min_radius, "%s: targets are smaller than in case 1" % cid)
			expect(chained >= 1, "%s: at least one clue chains on another" % cid)
		previous_total = total
		order += 1
		ramp_rows.append("ramp %-11s clues=%d techniques=%d longest_hold=%.1fs total_hold=%.1fs min_target_r=%.0f chained=%d" % [
			cid, (spec["clues"] as Array).size(), _technique_count(spec), longest, total, smallest, chained])


func _technique_count(spec: Dictionary) -> int:
	var seen: Dictionary = {}
	for clue in spec["clues"]:
		seen[String(clue["technique"])] = true
	return seen.size()


func _check_hidden_rule() -> void:
	var texts: Array = [Copy.HOW_TO_PLAY, Copy.IDLE_TEXT, Copy.STIRRED_TEXT, Copy.RESTART_TEXT]
	for spec in _case_order:
		texts.append(String(spec["intro"]))
		texts.append(String(spec["question"]))
		for option in spec["options"]:
			texts.append(String(option["text"]))
		for clue in spec["clues"]:
			texts.append(String(clue["cue"]))
	for text in texts:
		for word in Copy.HIDDEN_RULE_WORDS:
			expect(not String(text).to_lower().contains(String(word)),
				"no onboarding, intro or progress cue says '%s'" % word)
	expect(Copy.HIDDEN_RULE_WORDS.size() >= 5, "a list of hidden-rule phrasings is kept")
	expect(Copy.HOW_TO_PLAY.to_lower().contains("touch and hold") and Copy.HOW_TO_PLAY.to_lower().contains("close eyes"),
		"the onboarding names the hold and the Close eyes control")
	expect(Copy.HINTS.size() == 2 and String(Copy.HINTS[0]) == "Has anything in the room moved on its own?",
		"the first hint is the question about movement")


func _check_hints() -> void:
	var idle: Dictionary = Rules.new_case(7)
	var touch: Dictionary = _sample(true, FAR, false)
	var state: Dictionary = idle
	for i in range(590):
		state = Rules.step(state, DT, touch)["state"]
	expect(Rules.hint_level(state) == 0, "no hint after 59 s of touching without a clue")
	for i in range(20):
		state = Rules.step(state, DT, touch)["state"]
	expect(Rules.hint_level(state) == 1, "the first hint after about a minute of touching")
	for i in range(600):
		state = Rules.step(state, DT, touch)["state"]
	expect(Rules.hint_level(state) == 2, "the plainer hint after about two minutes of touching")
	var reset: Dictionary = idle
	for i in range(300):
		reset = Rules.step(reset, DT, touch)["state"]
	for i in range(90):
		reset = Rules.step(reset, DT, _sample(false, Content.SETTLE_ANCHOR, false))["state"]
	expect(Rules.revealed_clues(reset) == ["floor_ring"] and Rules.hint_level(reset) == 0,
		"finding a clue clears the hint count")
	var idle_only: Dictionary = idle
	for i in range(900):
		idle_only = Rules.step(idle_only, DT, _sample(false, Content.SETTLE_ANCHOR, false))["state"]
	expect(Rules.hint_level(idle_only) == 0, "waiting without touching never raises a hint")


func _unique(items: Array) -> bool:
	var seen: Dictionary = {}
	for item in items:
		if seen.has(item):
			return false
		seen[item] = true
	return true
