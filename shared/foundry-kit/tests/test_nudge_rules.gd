extends SceneTree

const Nudge = preload("res://nudge_scheduler.gd")

var failures := 0
var dispatched: Array[Dictionary] = []


func check(ok: bool, label: String) -> void:
	if not ok:
		push_error("FAIL: " + label)
		failures += 1


func _on_dispatch(nudge_type: String, body: String, day: int, hour: int) -> void:
	dispatched.append({"type": nudge_type, "body": body, "day": day, "hour": hour})


func _sample_bank() -> Array[String]:
	return [
		"Your table still has {context} waiting right where you left it.",
		"No rush at all — {context} is still open on the board.",
		"Whenever you want a quiet minute, {context} is ready.",
		"Still holding your spot on {context}.",
		"Left the cards right where they sat: {context}.",
		"A calm five minutes later? {context} is still set up.",
		"Nothing expires here — {context} waits at your pace.",
		"Your notebook stayed open to {context}.",
		"One quiet look at {context} might crack it open.",
		"Everything is saved offline: {context} is untouched.",
		"Tea-break sized problem still open: {context}.",
		"No clock ticking on {context}, pick up anytime.",
		"Your pencil marks on {context} are still right there.",
		"Still sitting calmly on the table: {context}.",
		"Whenever the mood strikes, {context} is one tap away.",
		"Paused cleanly at {context} — resume whenever you like.",
		"The board kept your place on {context}.",
		"Fresh eyes often spot the move on {context}.",
		"Your last move is saved on {context}.",
		"Quietly waiting for you: {context}.",
	]


func _initialize() -> void:
	var bank := _sample_bank()
	check(Nudge.validate_bank(bank).is_empty(), "valid 20-line bank passes")

	# Anti-slop & banned phrases checks
	check(not Nudge.validate_line("We miss you! Come back!").is_empty(), "blocks 'We miss you'")
	check(not Nudge.validate_line("Ready to level up?").is_empty(), "blocks 'Ready to level up'")
	check(not Nudge.validate_line("Don't lose your streak!").is_empty(), "blocks streak pressure")
	check(not Nudge.validate_line("Your brain needs you today").is_empty(), "blocks brain-training claim")
	check(not Nudge.validate_line("Play now 🚀").is_empty(), "blocks rocket emoji")
	check(not Nudge.validate_bank(["Only one line"]).is_empty(), "blocks bank < 20 lines")

	var sched := Nudge.new(_on_dispatch)
	check(not sched.can_request_consent(0), "never asks consent at launch")
	check(sched.can_request_consent(1), "may ask consent after first win")

	# No consent -> never schedules
	var r0: Dictionary = sched.try_schedule("unfinished", "Board 12", bank, 1, 18)
	check(not r0["scheduled"] and r0["reason"] == "no_consent", "blocked without consent")

	sched.set_consent(true)
	check(not sched.can_request_consent(2), "never re-asks after consent decision")

	# Never fires during active session
	sched.set_in_session(true)
	var r_sess: Dictionary = sched.try_schedule("unfinished", "Board 12", bank, 1, 18)
	check(not r_sess["scheduled"] and r_sess["reason"] == "in_session", "blocked during active session")
	sched.set_in_session(false)

	# Generic non-earned context blocked
	var r_empty: Dictionary = sched.try_schedule("unfinished", "   ", bank, 1, 18)
	check(not r_empty["scheduled"] and r_empty["reason"] == "not_earned", "blocked without earned context")

	# Quiet hours adjustment (23:00 -> 09:00)
	var r_quiet: Dictionary = sched.try_schedule("unfinished", "Board 12", bank, 1, 23)
	check(r_quiet["scheduled"] and r_quiet["hour"] == 9, "quiet hour shifts to 09:00")

	# 2 consecutive ignored nudges pause until next app open
	sched.record_ignored()
	sched.record_ignored()
	var r_paused: Dictionary = sched.try_schedule("unfinished", "Board 12", bank, 2, 18)
	check(not r_paused["scheduled"] and r_paused["reason"] == "paused_after_ignores", "paused after 2 ignores")
	sched.record_app_open()

	# 30-day simulation verifying 1/day, 3/rolling-week, quiet hours, and zero line repeats within 30 days
	var sim := Nudge.new(_on_dispatch)
	sim.set_consent(true)
	var seen_texts: Dictionary = {}
	var day_counts: Dictionary = {}
	var sent_days_sim: Array[int] = []
	for d in range(1, 31):
		for attempt in range(2):
			var res: Dictionary = sim.try_schedule("unfinished", "Board %d" % d, bank, d, 22 if d % 2 == 0 else 19)
			if res["scheduled"]:
				check(not sim.is_quiet_hour(int(res["hour"])), "never schedules in quiet hours")
				day_counts[d] = int(day_counts.get(d, 0)) + 1
				check(int(day_counts[d]) <= 1, "max 1 per day holds")
				sent_days_sim.append(d)
				var template_prefix := str(res["text"]).split("Board")[0]
				check(not seen_texts.has(template_prefix), "no template repeats within 30 days")
				seen_texts[template_prefix] = true
		var rolling := 0
		for sd in sent_days_sim:
			if sd <= d and d - sd < 7:
				rolling += 1
		check(rolling <= 3, "max 3 per rolling 7 days holds on day %d" % d)

	check(sent_days_sim.size() > 0 and sent_days_sim.size() <= 15, "30-day schedule count bounded")
	print("test_nudge_rules failures = ", failures, " (30-day nudges scheduled = ", sent_days_sim.size(), ")")
	quit(1 if failures else 0)
