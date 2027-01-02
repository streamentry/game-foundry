extends SceneTree
## Return nudges: a bank with no pressure and no banned phrase, earned only by a panel nearly done;
## over 30 days never more than one a day or three a week, none without consent or in a session.
## This build cannot send any. Prints checks=N failures=M.

const Nudges = preload("res://scripts/nudges.gd")
const Scheduler = preload("res://scripts/foundry/nudge_scheduler.gd")
const Save = preload("res://scripts/save.gd")
const Shelf = preload("res://scripts/shelf.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)



func _with_open(n: int) -> Dictionary:
	var d := Save.fresh()
	var p := Shelf.panel("0-20")
	d["at"] = "0-20"
	var v: Array = p["solution"].duplicate()
	for i in v.size():
		if n > 0 and p["givens"][i] == 0:
			v[i] = 0
			n -= 1
	Save.store(d, "0-20", {"values": "".join(PackedStringArray(v.map(func(x: int) -> String: return str(x)))), "notes": [], "hints": 0, "done": not v.has(0)})
	return d


func _initialize() -> void:
	var bank: Array = Nudges.ALMOST
	expect(bank.size() >= 20, "at least 20 lines (%d)" % bank.size())
	expect(Scheduler.validate_bank(bank).is_empty(), "no banned phrase: %s" % str(Scheduler.validate_bank(bank)))
	var seen := {}
	for line in bank:
		expect(not seen.has(line), "no line twice: %s" % line)
		seen[line] = true
		expect(line.count("{context}") == 1 and not line.contains("!"), "the state once, no shouting: %s" % line)
		for word in ["streak", "miss you", "hurry up", "don't forget", "you lose"]:
			expect(not line.to_lower().contains(word), "no pressure: %s" % line)
	expect(not Nudges.available(), "nothing can be sent from this build")
	expect(Nudges.earned(Save.fresh()).is_empty(), "an untouched panel earns nothing")
	expect(Nudges.earned(_with_open(0)).is_empty(), "a finished panel earns nothing")
	expect(Nudges.earned(_with_open(12)).is_empty(), "a panel just begun earns nothing")
	var data := _with_open(5)
	expect(Nudges.earned(data).get("context") == "5", "five squares left are named")
	var nudges := Nudges.new()
	var s := nudges.scheduler
	expect(nudges.offer(data, 100)["reason"] == "no_consent", "nothing without consent")
	s.set_consent(true)
	s.set_in_session(true)
	expect(nudges.offer(data, 100)["reason"] == "in_session", "nothing during play")
	s.set_in_session(false)
	var sent: Array = []
	for day in range(100, 130):
		if nudges.offer(data, day).get("scheduled", false):
			sent.append(day)
			s.set_in_session(true)
			s.set_in_session(false)
		expect(not nudges.offer(data, day).get("scheduled", false), "never two a day")
	expect(sent.size() >= 4, "some are offered (%d)" % sent.size())
	for day in sent:
		expect(sent.filter(func(d: int) -> bool: return d > day - 7 and d <= day).size() <= 3, "at most three a week")
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)

