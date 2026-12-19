extends SceneTree
## Milestone seals: the pure helpers, then the real scene. A win that passes a mark sets
## last_seal and shows a seal on the deal-won sheet; a reload does not show it again; the
## menu shows one seal per earned mark; the seal eases in to exactly scale ONE.
const Milestones = preload("res://scripts/milestones.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(200.0)
	watchdog.timeout.connect(func() -> void:
		push_error("milestones watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in ["user://freecell_v1.json", "user://freecell_v1.json.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _seals_in(layer: Node) -> Array:
	var out: Array = []
	for n in layer.find_children("*", "", true, false):
		if n.is_in_group("seal"):
			out.append(n)
	return out


func _has_label(layer: Node, text: String) -> bool:
	for l in layer.find_children("*", "Label", true, false):
		if (l as Label).text == text:
			return true
	return false


func _scene() -> Node:
	var s: Node = load("res://scenes/main.tscn").instantiate()
	s.instant = true
	root.add_child(s)
	return s


func _run() -> void:
	_clean()
	# Pure helpers.
	expect(Milestones.reached(0, 1) == 1, "reached(0,1) is the first seal")
	expect(Milestones.reached(9, 10) == 10, "reached(9,10) is 10")
	expect(Milestones.reached(10, 11) == 0, "reached(10,11) is nothing")
	expect(Milestones.reached(24, 26) == 25, "reached(24,26) is 25")
	expect(Milestones.reached(99, 100) == 100, "reached(99,100) is 100")
	expect(Milestones.reached(0, 0) == 0, "reached(0,0) is nothing")
	expect(Milestones.reached(499, 500) == 500, "reached(499,500) is 500")
	expect(Milestones.reached(500, 501) == 0, "reached(500,501) is nothing")
	expect(Milestones.earned(26) == [1, 10, 25], "earned(26) is [1, 10, 25]")
	expect(Milestones.earned(0).is_empty(), "earned(0) is empty")
	for m in Milestones.MARKS:
		var l: String = Milestones.line(m)
		expect(l != "" and not ("!" in l) and l.split(" ", false).size() <= 6, "calm line for mark %d" % m)

	# A win that passes the 10 mark shows the seal and its line.
	root.size = Vector2i(414, 896)
	var a := _scene()
	await _settle(5)
	a.games_played = 9
	a.games_won = 9
	a.qa_mode("win")
	await _settle(4)
	expect(a.done and a.games_won == 10, "the win is recorded (10 won)")
	expect(a.last_seal == 10, "winning the tenth deal sets last_seal to 10")
	expect(_seals_in(a.sheet_layer).size() >= 1, "the win sheet has a seal")
	expect(_has_label(a.sheet_layer, "Tenth deal won."), "the win sheet has the tenth-deal line")
	a.persist()
	a.queue_free()
	await _settle(2)

	# Reload after the win: the seal is not shown again.
	var b := _scene()
	await _settle(5)
	expect(b.games_won == 10 and b.done, "the won deal reloads as won")
	expect(b.last_seal == 0, "a reloaded win does not re-show its seal")
	expect(_seals_in(b.sheet_layer).is_empty(), "no seal sheet after reload")
	# A new deal resets last_seal.
	b.last_seal = 10
	b.new_deal(4)
	expect(b.last_seal == 0, "new_deal resets last_seal")
	# Winning an ordinary deal (10 to 11) shows no seal.
	b.qa_mode("win")
	await _settle(4)
	expect(b.games_won == 11, "the eleventh deal is won")
	expect(b.last_seal == 0, "winning the eleventh deal sets no seal")
	expect(_seals_in(b.sheet_layer).is_empty(), "the win sheet has no seal at 11")
	b.queue_free()
	await _settle(2)

	# Old save: 26 won deals earn three seals in the menu.
	var f := FileAccess.open("user://freecell_v1.json", FileAccess.WRITE)
	f.store_string('{"version":1,"state":{"deal_no":3,"games_played":30,"games_won":26}}')
	f.close()
	var c := _scene()
	await _settle(5)
	expect(c.games_won == 26, "the old save loads 26 won deals")
	c.sheets.open_menu()
	await _settle(2)
	expect(_seals_in(c.sheet_layer).size() == 3, "the menu shows three seals for 26 won deals")
	c.queue_free()
	await _settle(2)

	# Seal eases in to exactly ONE when reduced motion is off.
	_clean()
	var d := _scene()
	await _settle(5)
	d.reduced_motion = false
	d.motion.reduced_motion = false
	d.games_played = 9
	d.games_won = 9
	d.qa_mode("win")
	await create_timer(0.6).timeout
	var seals_d := _seals_in(d.sheet_layer)
	expect(seals_d.size() == 1, "one seal on the win sheet (motion on)")
	if seals_d.size() == 1:
		expect((seals_d[0] as Control).scale == Vector2.ONE, "the seal ends at exactly scale ONE")
	d.queue_free()
	await _settle(2)

	# With reduced motion on, the seal is at ONE straight away.
	_clean()
	var e := _scene()
	await _settle(5)
	e.reduced_motion = true
	e.motion.reduced_motion = true
	e.games_played = 9
	e.games_won = 9
	e.qa_mode("win")
	await _settle(3)
	var seals_e := _seals_in(e.sheet_layer)
	expect(seals_e.size() == 1, "one seal on the win sheet (reduced motion)")
	if seals_e.size() == 1:
		expect((seals_e[0] as Control).scale == Vector2.ONE, "reduced motion: the seal is at scale ONE at once")
	e.queue_free()
	await _settle(2)
	_clean()
	print("test_milestones: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
