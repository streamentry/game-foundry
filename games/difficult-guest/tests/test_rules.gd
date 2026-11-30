extends SceneTree
## Rules checks for The Difficult Guest: night flow, tea, hints, copy, typing pace,
## resume snapshots and memory carried across nights.

const Data = preload("res://scripts/guests.gd")
const Rules = preload("res://scripts/guest_rules.gd")
const Copy = preload("res://scripts/copy.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	_check_nights()
	_check_choices()
	_check_tea()
	_check_hints()
	_check_copy()
	_check_typing()
	_check_resume()
	_check_memory()
	_check_tally()
	_check_echo()
	print("Difficult Guest rules: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


static func _first_of_kind(options: Array, kind: String) -> String:
	for raw in options:
		var option: Dictionary = raw
		if String(option["kind"]) == kind:
			return String(option["id"])
	return ""


static func _listen_to_end(state: Dictionary) -> Dictionary:
	var current: Dictionary = state
	var guard: int = 0
	while String(current["phase"]) != "done" and guard < 20:
		current = Rules.choose(current, _first_of_kind(Rules.options(current), "listen"))["state"]
		guard += 1
	return current


func _check_nights() -> void:
	expect(Rules.new_night(0).is_empty() and Rules.new_night(Data.night_count() + 1).is_empty(), "invalid nights are refused")
	var night_a: Dictionary = Rules.new_night(1)
	var night_b: Dictionary = Rules.new_night(1)
	expect(night_a["order"] == night_b["order"], "a night always has the same order")
	expect(Rules.current_guest(night_a) == "tomas", "the friend opens night one")
	expect(Rules.options(night_a).size() == 4, "each beat offers four replies")
	var state: Dictionary = night_a
	var visits: int = 0
	while not Rules.is_night_over(state) and visits < 20:
		state = _listen_to_end(state)
		expect(String(state["phase"]) == "done", "a visit ends")
		expect(Rules.next_guest(state)["ok"], "next guest is allowed after a visit")
		state = Rules.next_guest(state)["state"]
		visits += 1
	expect(visits == 6 and Rules.is_night_over(state), "a night ends after six visits")
	expect(state["ledger"].size() == 6, "the ledger records every visit")
	expect(Rules.options(state).is_empty(), "no replies after the night")
	var carried: Dictionary = Rules.new_night(2, state["revealed"], state["memory"], int(state["streak"]))
	expect(Rules.is_revealed(carried, "tomas"), "reveals persist into the next night")
	expect(Rules.new_night(2, state["revealed"])["revealed"].has("tomas"), "reveals passed into a night are kept")


func _check_choices() -> void:
	var state: Dictionary = Rules.new_night(1)
	var before: Dictionary = state.duplicate(true)
	expect(not bool(Rules.choose(state, "nope")["ok"]), "unknown option id is rejected")
	expect(state == before, "rejected option leaves state untouched")
	var listened: Dictionary = Rules.choose(state, _first_of_kind(Rules.options(state), "listen"))["state"]
	expect(state == before, "choose does not mutate the input state")
	expect(int(listened["openness"]) > int(before["openness"]) and int(listened["beats"]) == 1, "listening raises openness and uses a beat")
	var reacted: Dictionary = Rules.choose(state, _first_of_kind(Rules.options(state), "react"))["state"]
	expect(int(reacted["openness"]) < int(before["openness"]), "a witty reply lowers openness")
	var stormed: Dictionary = Rules.new_night(1)
	for _i in range(4):
		var option_id: String = _first_of_kind(Rules.options(stormed), "react")
		if String(stormed["phase"]) == "done":
			break
		stormed = Rules.choose(stormed, option_id)["state"]
	expect(String(stormed["phase"]) == "done" and String(stormed["outcome"]) == "stormed", "repeated witty replies walk the guest out")
	var done_before: Dictionary = stormed.duplicate(true)
	expect(not bool(Rules.choose(stormed, "l1")["ok"]) and stormed == done_before, "replies are refused after a visit ends")


func _check_tea() -> void:
	var base: Dictionary = Rules.new_night(1)
	var poured: Dictionary = Rules.pour_tea(base)
	expect(bool(poured["ok"]), "tea can be poured at any beat")
	var s: Dictionary = poured["state"]
	expect(int(s["openness"]) == int(base["openness"]) and int(s["beats"]) == 0, "tea uses no beat and changes no openness")
	expect(int(s["calm"]) == 1 and not String(s["note"]).strip_edges().is_empty(), "tea stores one calm beat and gives a line")
	expect(int(Rules.pour_tea(s)["state"]["calm"]) == 1, "calm beats do not stack")
	var softened: Dictionary = Rules.choose(s, _first_of_kind(Rules.options(s), "react"))["state"]
	expect(int(softened["openness"]) == int(s["openness"]) and int(softened["calm"]) == 0, "a calm beat absorbs the next witty reply")
	var ended: Dictionary = _listen_to_end(base)
	expect(not bool(Rules.pour_tea(ended)["ok"]), "tea is refused after a visit ends")
	expect(not bool(Rules.next_guest(base)["ok"]), "next guest is refused mid-visit")


func _check_hints() -> void:
	var state: Dictionary = Rules.new_night(1)
	for streak in range(0, Rules.HINT_AFTER):
		state["streak"] = streak
		expect(Rules.hint(state) == "", "no hint after %d early exits" % streak)
	state["streak"] = Rules.HINT_AFTER
	expect(Rules.hint(state) == Copy.HINT_QUESTION, "the first hint is a question after three early exits")
	state["streak"] = 4
	expect(Rules.hint(state) == Copy.HINT_TRACK, "the evidence hint comes after four early exits")
	state["streak"] = Rules.PLAIN_HINT_AFTER
	expect(Rules.hint(state) == Copy.HINT_PLAIN and Copy.HINT_PLAIN != Copy.HINT_QUESTION, "a plainer hint comes later")
	state["streak"] = 9
	expect(Rules.hint(state) == Copy.HINT_PLAIN, "the plain hint holds after more early exits")
	expect(Rules.HINT_AFTER < Rules.TRACK_HINT_AFTER and Rules.TRACK_HINT_AFTER < Rules.PLAIN_HINT_AFTER, "hint thresholds rise in order")
	expect(Copy.HINT_QUESTION != Copy.HINT_TRACK and Copy.HINT_TRACK != Copy.HINT_PLAIN and Copy.HINT_QUESTION != Copy.HINT_PLAIN, "the three hint strings are different")
	var streak_state: Dictionary = Rules.new_night(1)
	for _guest in range(3):
		streak_state = Rules.choose(streak_state, _first_of_kind(Rules.options(streak_state), "react"))["state"]
		var guard: int = 0
		while String(streak_state["phase"]) != "done" and guard < 20:
			streak_state = Rules.choose(streak_state, _first_of_kind(Rules.options(streak_state), "react"))["state"]
			guard += 1
		streak_state = Rules.next_guest(streak_state)["state"]
	expect(int(streak_state["streak"]) == 3, "three early exits in a row are counted")
	var winning: Dictionary = _listen_to_end(Rules.new_night(1))
	expect(int(winning["streak"]) == 0, "a reveal resets the early-exit streak")


func _check_copy() -> void:
	var text: String = Copy.HOW_TO_PLAY.to_lower()
	expect(not text.strip_edges().is_empty(), "how to play is not empty")
	for phrase in Copy.HIDDEN_RULE_WORDS:
		expect(not text.contains(String(phrase).to_lower()), "how to play does not give away: %s" % phrase)
	expect(Copy.HIDDEN_RULE_WORDS.size() >= 5, "hidden-rule word list is populated")
	expect(Copy.HINT_QUESTION.ends_with("?") and not Copy.HINT_PLAIN.is_empty(), "hints have text")
	expect(Copy.HINT_TRACK.ends_with("?"), "the evidence hint is a question")
	var track: String = Copy.HINT_TRACK.to_lower()
	for phrase in Copy.HIDDEN_RULE_WORDS:
		expect(not track.contains(String(phrase).to_lower()), "the evidence hint does not give away: %s" % phrase)
	expect(not Copy.HINT_TRACK.contains("\t"), "the evidence hint has no tabs")
	expect(not Copy.HOW_TO_PLAY.contains("\t"), "how to play has no tabs")


func _check_typing() -> void:
	var s: Dictionary = Rules.new_night(1)
	expect(Rules.visible_text(s).is_empty(), "nothing shows before typing starts")
	var normal: Dictionary = Rules.step(s, 0.5, "normal")
	expect(float(normal["typed"]) > 0.0, "typing advances over time")
	var slow: Dictionary = Rules.step(s, 0.5, "slow")
	expect(float(slow["typed"]) < float(normal["typed"]), "slow pace types fewer characters")
	expect(float(Rules.TYPE_RATE["slow"]) <= float(Rules.TYPE_RATE["normal"]), "slow pace is never faster than normal")
	expect(Rules.step(s, -1.0, "normal") == s, "negative time changes nothing")
	var running: Dictionary = s
	for _i in range(500):
		running = Rules.step(running, 0.25, "normal")
	expect(float(running["typed"]) == float(Rules.says(s).length()), "typing stops at the end of the line")
	expect(Rules.visible_text(Rules.skip_typing(s)) == Rules.says(s), "skip shows the whole line")


func _check_resume() -> void:
	var state: Dictionary = Rules.new_night(2)
	state = Rules.choose(state, _first_of_kind(Rules.options(state), "listen"))["state"]
	state = Rules.pour_tea(state)["state"]
	var saved: Dictionary = Rules.snapshot(state)
	var back: Dictionary = Rules.resume(saved, state["revealed"], state["memory"], int(state["streak"]))
	expect(bool(back["ok"]), "a mid-visit snapshot resumes")
	var resumed: Dictionary = back["state"]
	expect(Rules.options(resumed) == Rules.options(state), "resume restores the same replies")
	expect(int(resumed["openness"]) == int(state["openness"]) and int(resumed["calm"]) == int(state["calm"]), "resume restores openness and tea")
	expect(Rules.visible_text(resumed) == Rules.says(resumed), "a resumed line is shown in full")
	var broken: Dictionary = saved.duplicate(true)
	broken["node"] = "no-such-node"
	expect(not bool(Rules.resume(broken, {}, {}, 0)["ok"]), "an unknown node is refused")
	broken = saved.duplicate(true)
	broken["index"] = 99
	expect(not bool(Rules.resume(broken, {}, {}, 0)["ok"]), "an out-of-range guest is refused")
	broken = saved.duplicate(true)
	broken["night"] = 7
	expect(not bool(Rules.resume(broken, {}, {}, 0)["ok"]), "an unknown night is refused")


func _check_memory() -> void:
	var state: Dictionary = Rules.new_night(1)
	var index: int = 0
	while Rules.current_guest(state) != "corin" and index < 10:
		state = Rules.next_guest(_listen_to_end(state))["state"]
		index += 1
	expect(Rules.current_guest(state) == "corin", "corin visits on night one")
	var stormed: Dictionary = state
	var guard: int = 0
	while String(stormed["phase"]) != "done" and guard < 20:
		stormed = Rules.choose(stormed, _first_of_kind(Rules.options(stormed), "react"))["state"]
		guard += 1
	expect(String(stormed["memory"]["corin"]) == String(stormed["outcome"]), "the night remembers how each regular left")
	var next_visit: Dictionary = Rules.new_night(2, stormed["revealed"], stormed["memory"])
	expect(String(next_visit["memory"]["corin"]) == String(stormed["outcome"]), "memory is carried into the next night")


static func _tally_of(revealed: int, stormed: int, left: int) -> Dictionary:
	var outcomes: Array = []
	for _i in range(revealed):
		outcomes.append("revealed")
	for _i in range(stormed):
		outcomes.append("stormed")
	for _i in range(left):
		outcomes.append("left")
	return {"outcomes": outcomes, "revealed": revealed, "stormed": stormed, "left": left}


func _check_tally() -> void:
	var fresh: Dictionary = Rules.night_tally(Rules.new_night(1))
	expect(Array(fresh["outcomes"]).is_empty() and int(fresh["revealed"]) == 0 and int(fresh["stormed"]) == 0 \
		and int(fresh["left"]) == 0, "a fresh night has an empty tally")
	expect(Rules.tally_sentence(fresh) == "Nobody came to the stall tonight.", "an empty night gets the nobody-came sentence")

	var state: Dictionary = Rules.new_night(1)
	var visits: int = 0
	while not Rules.is_night_over(state) and visits < 20:
		state = Rules.next_guest(_listen_to_end(state))["state"]
		visits += 1
	var tally: Dictionary = Rules.night_tally(state)
	var ledger_outcomes: Array = []
	for entry in state["ledger"]:
		ledger_outcomes.append(String(entry["outcome"]))
	expect(tally["outcomes"] == ledger_outcomes and Array(tally["outcomes"]).size() == 6, "the tally lists every visit in ledger order")
	expect(int(tally["revealed"]) == 6, "listening through night one reveals all six guests")

	var cases: Array = [
		[_tally_of(6, 0, 0), "Tonight six guests opened up."],
		[_tally_of(4, 1, 1), "Tonight four guests opened up, one walked out and one left."],
		[_tally_of(0, 2, 0), "Tonight two guests walked out."],
		[_tally_of(1, 0, 5), "Tonight one guest opened up and five left."],
		[_tally_of(0, 1, 2), "Tonight one guest walked out and two left."],
	]
	var all_sentences: Array = [Rules.tally_sentence(fresh)]
	for pair in cases:
		var sentence: String = Rules.tally_sentence(pair[0])
		expect(sentence == String(pair[1]), "tally sentence: %s (got %s)" % [pair[1], sentence])
		all_sentences.append(sentence)
	for sentence in all_sentences:
		var lower: String = String(sentence).to_lower()
		for word in ["fail", "lost", "wrong", "score"]:
			expect(not lower.contains(word), "the tally never says %s: %s" % [word, sentence])

	var bogus: Dictionary = {"ledger": [
		{"guest": "tomas", "outcome": "revealed", "line": ""},
		{"guest": "corin", "outcome": "bogus", "line": ""},
	]}
	var cleaned: Dictionary = Rules.night_tally(bogus)
	expect(Array(cleaned["outcomes"]).size() == 1 and int(cleaned["revealed"]) == 1 and int(cleaned["left"]) == 0,
		"a ledger entry with an unknown outcome is ignored")


static func _text_of_kind(options: Array, kind: String) -> String:
	for raw in options:
		var option: Dictionary = raw
		if String(option["kind"]) == kind:
			return String(option["text"])
	return ""


func _check_echo() -> void:
	var fresh: Dictionary = Rules.new_night(1)
	expect(String(fresh["last_reply"]) == "" and Rules.echo_text(fresh) == "", "a fresh night has no echo")

	var said: String = _text_of_kind(Rules.options(fresh), "listen")
	var replied: Dictionary = Rules.choose(fresh, _first_of_kind(Rules.options(fresh), "listen"))["state"]
	expect(not said.is_empty() and String(replied["last_reply"]) == said, "choosing a reply records its text")
	var echo: String = Rules.echo_text(replied)
	expect(echo.begins_with("You said: ") and echo.contains(said), "the echo repeats the last reply")
	expect(String(Rules.pour_tea(replied)["state"]["last_reply"]) == said, "pouring tea keeps the echo")

	var ending: Dictionary = fresh
	var last_said: String = ""
	var guard: int = 0
	while String(ending["phase"]) != "done" and guard < 20:
		last_said = _text_of_kind(Rules.options(ending), "listen")
		ending = Rules.choose(ending, _first_of_kind(Rules.options(ending), "listen"))["state"]
		guard += 1
	expect(String(ending["phase"]) == "done" and not last_said.is_empty() and String(ending["last_reply"]) == last_said,
		"a reply that ends the visit keeps the echo")
	expect(Rules.echo_text(ending).begins_with("You said: "), "the echo stays on screen while the visit is done")

	var advanced: Dictionary = Rules.next_guest(ending)["state"]
	expect(String(advanced["last_reply"]) == "" and Rules.echo_text(advanced) == "", "the next guest clears the echo")

	var saved: Dictionary = Rules.snapshot(replied)
	expect(String(saved["last_reply"]) == said, "the snapshot keeps the echo")
	var back: Dictionary = Rules.resume(saved, replied["revealed"], replied["memory"], int(replied["streak"]))
	expect(bool(back["ok"]) and String(back["state"]["last_reply"]) == said, "resume restores the echo")
	var old_save: Dictionary = saved.duplicate(true)
	old_save.erase("last_reply")
	var old_back: Dictionary = Rules.resume(old_save, replied["revealed"], replied["memory"], int(replied["streak"]))
	expect(bool(old_back["ok"]) and String(old_back["state"]["last_reply"]) == "", "a save without the echo still resumes")
