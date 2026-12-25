extends SceneTree
## Nudge rules (DESIGN §Nudge voice; AGENTS.md notification rules): banks, earned truth table,
## and a simulated 30 days against the scheduler's caps. Prints checks=N failures=M and quits 1
## on any failure.
const Nudges = preload("res://scripts/nudges.gd")
const Scheduler = preload("res://scripts/foundry/nudge_scheduler.gd")
const R = preload("res://scripts/rules.gd")
const SIM_DAYS := 30
const NEIGHBOUR_NAMES := ["Iris", "Marek", "Odile"]

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_banks()
	_truth_table()
	_offer_gates()
	_sim_open_days()
	_sim_ignored()
	_sim_no_consent()
	print("nudges checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


## History after Ink's first move: the start entry, then Bone to move.
func _moved_history() -> Array:
	var start: Array = R.start()
	return [{"board": start, "side": R.INK, "last": -1}, {"board": R.apply(start, R.INK, 19), "side": R.BONE, "last": 19}]


func _idle_history() -> Array:
	return [{"board": R.start(), "side": R.INK, "last": -1}]


## Bone moved, Ink did not: the person has not moved yet.
func _bone_only_history() -> Array:
	var start: Array = R.start()
	return [{"board": start, "side": R.BONE, "last": -1}, {"board": R.apply(start, R.BONE, 37), "side": R.INK, "last": 37}]


## A full board with `bone` Bone discs and the rest Ink: over.
func _full(bone: int) -> Array:
	var b: Array = []
	for i in 64:
		b.append(R.BONE if i < bone else R.INK)
	return b


func _banks() -> void:
	for pair in [["unfinished", Nudges.UNFINISHED_LINES], ["close_game", Nudges.CLOSE_LINES]]:
		var bank: Array = pair[1]
		expect(bank.size() == 24, "%s bank has exactly 24 lines (has %d)" % [pair[0], bank.size()])
		var errs := Scheduler.validate_bank(bank)
		expect(errs.is_empty(), "%s bank passes the scheduler's checks: %s" % [pair[0], str(errs)])
		var with_context := 0
		for raw in bank:
			var line := str(raw)
			expect(line.find("!") == -1, "no exclamation mark: " + line)
			for i in line.length():
				if line.unicode_at(i) > 127:
					expect(false, "ASCII only (no emoji or symbols): " + line)
					break
			if line.find("{context}") != -1:
				with_context += 1
			for name in NEIGHBOUR_NAMES:
				var rendered := line.replace("{context}", name)
				expect(Scheduler.validate_line(rendered).is_empty(), "rendered line is clean: " + rendered)
				expect(rendered.find("{") == -1, "every placeholder is filled: " + rendered)
		expect(bank.size() - with_context >= 8, "%s bank has at least a third of lines without {context}" % pair[0])


func _truth_table() -> void:
	var start: Array = R.start()
	var e := Nudges.earned(_moved_history(), R.BONE, start, false, false, "Iris")
	expect(e.get("type") == "unfinished" and e.get("context") == "Iris", "unfinished game after an Ink move is earned")
	expect(Nudges.earned(_idle_history(), R.INK, start, false, false, "Iris").is_empty(), "no Ink move yet earns nothing")
	expect(Nudges.earned(_bone_only_history(), R.INK, start, false, false, "Iris").is_empty(), "only Bone moved earns nothing")
	expect(Nudges.earned(_moved_history(), R.BONE, start, false, true, "Iris").is_empty(), "two-player never earns an unfinished nudge")
	expect(Nudges.earned(_moved_history(), R.BONE, start, false, false, "   ").is_empty(), "no opponent name earns nothing")
	expect(Nudges.earned(_moved_history(), R.BONE, [1, 2], false, false, "Iris").is_empty(), "a malformed board earns nothing")
	var c := Nudges.earned([], 0, _full(35), true, false, "Marek")
	expect(c.get("type") == "close_game" and c.get("context") == "Marek", "Bone wins by 6 earns a close game")
	expect(Nudges.earned([], 0, _full(34), true, false, "Marek").get("type") == "close_game", "Bone wins by 4 earns a close game")
	expect(Nudges.earned([], 0, _full(36), true, false, "Marek").is_empty(), "Bone wins by 8 earns nothing")
	expect(Nudges.earned([], 0, _full(29), true, false, "Marek").is_empty(), "Ink wins earns nothing")
	expect(Nudges.earned([], 0, _full(32), true, false, "Marek").is_empty(), "a draw earns nothing")
	expect(Nudges.earned([], 0, _full(35), true, true, "Marek").is_empty(), "two-player never earns a close game")


func _offer_gates() -> void:
	var n := Nudges.new()
	var start: Array = R.start()
	var r := n.offer(_moved_history(), R.BONE, start, false, false, "Iris", 0)
	expect(r.get("scheduled") == false and r.get("reason") == "no_consent", "nothing is offered without consent")
	n.scheduler.set_consent(true)
	var two := n.offer(_moved_history(), R.BONE, start, false, true, "Iris", 0)
	expect(two.get("scheduled") == false and two.get("reason") == "not_earned", "two-player offers nothing")
	var idle := n.offer(_idle_history(), R.INK, start, false, false, "Iris", 0)
	expect(idle.get("scheduled") == false and idle.get("reason") == "not_earned", "an idle game offers nothing")
	var ok := n.offer(_moved_history(), R.BONE, start, false, false, "Iris", 0)
	expect(ok.get("scheduled") == true and ok.get("reason") == "ok", "an earned nudge with consent is scheduled")
	expect(String(ok.get("text", "")).find("{context}") == -1, "the scheduled text has no placeholder left")


## Simulated 30 days with the player opening the app every day (no back-off).
func _sim_open_days() -> void:
	var n := Nudges.new()
	n.scheduler.set_consent(true)
	var start: Array = R.start()
	var hours := [19, 23, 2, 7, 12, 21]
	var scheduled_days: Array[int] = []
	var seen_text: Dictionary = {}
	var line_repeats := 0
	var quiet_breaches := 0
	var session_breaches := 0
	var per_day: Dictionary = {}
	for day in SIM_DAYS:
		n.scheduler.record_app_open()
		n.scheduler.preferred_hour = hours[day % hours.size()]
		var in_session := day % 5 == 4
		n.scheduler.set_in_session(in_session)
		var over_now := day % 7 == 6
		var r: Dictionary
		if over_now:
			r = n.offer([], 0, _full(35), true, false, "Odile", day)
		else:
			r = n.offer(_moved_history(), R.BONE, start, false, false, "Iris", day)
		if in_session:
			if r.get("scheduled") == true:
				session_breaches += 1
			n.scheduler.set_in_session(false)
			continue
		if r.get("scheduled") != true:
			continue
		scheduled_days.append(day)
		per_day[day] = int(per_day.get(day, 0)) + 1
		var hour: int = int(r["hour"])
		if n.scheduler.is_quiet_hour(hour):
			quiet_breaches += 1
		var text := str(r["text"])
		if seen_text.has(text) and day - int(seen_text[text]) < Scheduler.NO_REPEAT_DAYS:
			line_repeats += 1
		seen_text[text] = day
	expect(session_breaches == 0, "no nudge is scheduled during a session")
	expect(quiet_breaches == 0, "no nudge lands in quiet hours")
	expect(line_repeats == 0, "no line repeats within 30 days")
	var max_day := 0
	for d in per_day:
		max_day = maxi(max_day, int(per_day[d]))
	expect(max_day <= 1, "at most one nudge per day (max %d)" % max_day)
	expect(scheduled_days.size() >= 6, "the open-every-day simulation sends a steady trickle (%d)" % scheduled_days.size())
	for d in scheduled_days:
		var in_week := 0
		for other in scheduled_days:
			if other <= d and d - other < 7:
				in_week += 1
		expect(in_week <= 3, "at most three nudges in any rolling 7 days (day %d has %d)" % [d, in_week])


## The player never opens the app after a nudge: the scheduler pauses after two ignored nudges.
func _sim_ignored() -> void:
	var n := Nudges.new()
	n.scheduler.set_consent(true)
	var start: Array = R.start()
	var sent := 0
	var last_reason := ""
	for day in SIM_DAYS:
		var r := n.offer(_moved_history(), R.BONE, start, false, false, "Iris", day)
		last_reason = str(r.get("reason", ""))
		if r.get("scheduled") == true:
			sent += 1
			n.scheduler.record_ignored()
	expect(sent == 2, "two ignored nudges, then no more (sent %d)" % sent)
	expect(last_reason == "paused_after_ignores", "the scheduler reports the pause (reason %s)" % last_reason)
	n.scheduler.record_app_open()
	var back := n.offer(_moved_history(), R.BONE, start, false, false, "Iris", SIM_DAYS)
	expect(back.get("scheduled") == true, "opening the app clears the pause")


func _sim_no_consent() -> void:
	var n := Nudges.new()
	var start: Array = R.start()
	var sent := 0
	for day in SIM_DAYS:
		n.scheduler.record_app_open()
		if n.offer(_moved_history(), R.BONE, start, false, false, "Iris", day).get("scheduled") == true:
			sent += 1
	expect(sent == 0, "a 30-day run without consent sends nothing (sent %d)" % sent)
