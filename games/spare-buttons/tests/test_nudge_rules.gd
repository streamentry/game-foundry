extends SceneTree
## Return nudges (scripts/nudges.gd, scripts/foundry/nudge_scheduler.gd): at least 20 lines with no
## banned phrase or pressure, each carrying the state once; only a started line earns one; over 30
## days never more than one a day or three a week, none without consent or during a session.
## This build cannot send any. Prints checks=N failures=M.

const Nudges = preload("res://scripts/nudges.gd")
const Scheduler = preload("res://scripts/foundry/nudge_scheduler.gd")
const Save = preload("res://scripts/save.gd")
const Tray = preload("res://scripts/tray.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://i18n/ui/en.json"))
	var bank: Array = Nudges.STARTED
	expect(bank.size() >= 20, "at least 20 lines (%d)" % bank.size())
	expect(Scheduler.validate_bank(bank).is_empty(), "no banned phrase or emoji: %s" % str(Scheduler.validate_bank(bank)))
	var seen := {}
	for line in bank:
		var text := String(line)
		expect(not seen.has(text), "no line twice: %s" % text)
		seen[text] = true
		expect(text.count("{context}") == 1, "the state once: %s" % text)
		expect(not text.contains("!") and not text.contains("?"), "no shouting or asking: %s" % text)
		for word in ["streak", "miss you", "hurry", "don't forget", "you lose"]:
			expect(not text.to_lower().contains(word), "no pressure (%s): %s" % [word, text])
		expect(table.has(text), "in the language table: %s" % text)
	var data := Save.fresh(3)
	data["tray"]["board"].fill(Tray.EMPTY)
	expect(Nudges.earned(data).is_empty(), "an empty tray earns nothing")
	data["tray"]["board"][0] = 0
	data["tray"]["board"][1] = 0
	expect(Nudges.earned(data).is_empty(), "a pair earns nothing")
	data["tray"]["board"][2] = 0
	var e := Nudges.earned(data)
	expect(e.get("type") == "started_line" and e.get("context") == "3 × coral round", "three in a row: %s" % str(e.get("context")))
	data["tray"]["board"][3] = 1
	data["tray"]["board"][4] = 1
	expect(Nudges.earned(data).is_empty(), "a line with no room left earns nothing")
	data["tray"]["board"][3] = Tray.EMPTY
	data["tray"]["board"][4] = Tray.EMPTY
	data["tray"]["over"] = true
	expect(Nudges.earned(data).is_empty(), "a full tray earns nothing")
	data["tray"]["over"] = false

	var nudges := Nudges.new()
	var scheduler := nudges.scheduler
	expect(nudges.offer(data, 100)["reason"] == "no_consent", "nothing without consent")
	scheduler.set_consent(true)
	scheduler.set_in_session(true)
	expect(nudges.offer(data, 100)["reason"] == "in_session", "nothing during a session")
	scheduler.set_in_session(false)
	var sent: Array = []
	var lines := {}
	for day in range(100, 130):
		var r: Dictionary = nudges.offer(data, day)
		var again: Dictionary = nudges.offer(data, day)
		expect(not again.get("scheduled", false), "never two a day")
		if r.get("scheduled", false):
			sent.append(day)
			var body := str(r.get("body", r.get("line", "")))
			if body != "":
				expect(not lines.has(body), "no line repeats in the month: %s" % body)
				lines[body] = true
			scheduler.set_in_session(true)
			scheduler.set_in_session(false)
	expect(sent.size() >= 4, "some are offered (%d)" % sent.size())
	for day in sent:
		expect(sent.filter(func(d: int) -> bool: return d > day - 7 and d <= day).size() <= 3, "at most three a week")
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
