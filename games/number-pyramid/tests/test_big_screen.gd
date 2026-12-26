extends SceneTree
## The Big pyramid screen: fit on phones, typing, complaints, undo, solving, hints, save, Larger text.

const BigScreen = preload("res://scripts/big_screen.gd")
const Motion = preload("res://scripts/motion.gd")
const Factory = preload("res://scripts/big_factory.gd")
const Rules = preload("res://scripts/big_rules.gd")
const Progress = preload("res://scripts/big_progress.gd")
const Display = preload("res://scripts/display.gd")
const Look = preload("res://scripts/look.gd")

var checks := 0
var failures := 0
var _hosts: Array = []


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	call_deferred("_run")


func _clean() -> void:
	for file in DirAccess.get_files_at("user://"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + file))


## A fresh window of the given size with one screen in it (the previous screen is freed).
func _fresh(size: Vector2i) -> Control:
	# Old windows stay alive (hidden): freeing one would break the viewport's size signal.
	for old in _hosts:
		old.visible = false
	_hosts.clear()
	root.size = size
	root.content_scale_size = size
	var host := Control.new()
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(host)
	_hosts.append(host)
	var motion := Motion.new()
	motion.reduced_motion = true
	var screen: Control = BigScreen.attach(host, motion)
	await process_frame
	return screen


func _inside(r: Rect2, size: Vector2i) -> bool:
	return r.position.x >= -0.5 and r.position.y >= -0.5 \
		and r.end.x <= size.x + 0.5 and r.end.y <= size.y + 0.5


func _run() -> void:
	_clean()
	await _layout(Vector2i(375, 667))
	await _layout(Vector2i(414, 896))
	await _typing()
	await _complaints()
	await _undo_fuzz()
	await _solving()
	await _hints()
	await _mistake_hint()
	await _restart_and_save()
	await _larger_text()
	Display.set_large_text(false)
	print("big_screen checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _layout(size: Vector2i) -> void:
	_clean()
	var screen: Control = await _fresh(size)
	for board in [0, 59]:
		screen.open(board)
		for i in 3:
			await process_frame
		var label := "board %d at %s" % [board + 1, str(size)]
		for item in screen.find_children("*", "BaseButton", true, false):
			var b := item as BaseButton
			if not b.is_visible_in_tree():
				continue
			var r := b.get_global_rect()
			expect(r.size.x >= 44.0 and r.size.y >= 44.0, "%s: %s is at least 44 px (%s)" % [label, b.accessibility_name, str(r.size)])
			expect(_inside(r, size), "%s: %s is on the screen (%s)" % [label, b.accessibility_name, str(r)])
		for a in range(screen.stones.size()):
			for c in range(a + 1, screen.stones.size()):
				var overlap: Rect2 = screen.stones[a].get_global_rect().intersection(screen.stones[c].get_global_rect())
				expect(overlap.get_area() < 0.5, "%s: stones %d and %d do not overlap" % [label, a, c])
		var scroll: ScrollContainer = screen.find_children("*", "ScrollContainer", true, false)[0]
		var page: Control = scroll.get_child(0)
		expect(page.get_combined_minimum_size().y <= scroll.size.y + 0.5, "%s: the page fits without scrolling (%d of %d)" % [label, int(page.get_combined_minimum_size().y), int(scroll.size.y)])
		expect(page.get_combined_minimum_size().x <= scroll.size.x + 0.5, "%s: the page fits the width" % label)


func _free(screen: Control, index: int) -> bool:
	return not screen.stones[index].disabled


## Types the solution value into a stone that is not a clue.
func _put(screen: Control, index: int, value: int) -> void:
	if not _free(screen, index):
		return
	screen.select(index)
	for ch in str(value):
		screen.type_digit(int(ch))


func _row_of(n: int, index: int) -> int:
	var row := 0
	var start := 0
	while start + (n - row) <= index:
		start += n - row
		row += 1
	return row


func _typing() -> void:
	_clean()
	var screen: Control = await _fresh(Vector2i(414, 896))
	screen.open(59)
	var n := 6
	var two := -1
	var three := -1
	for i in range(Rules.count(n)):
		var row := _row_of(n, i)
		if two < 0 and row >= 1 and row <= 3 and _free(screen, i):
			two = i
		if three < 0 and row >= 4 and _free(screen, i):
			three = i
	expect(two >= 0 and three >= 0, "board 60 has free stones in the rows that take two and three digits")
	if two >= 0:
		screen.select(two)
		screen.type_digit(1)
		screen.type_digit(2)
		expect(int(screen.entries[two]) == 12, "two digits make 12 (got %d)" % int(screen.entries[two]))
		screen.type_digit(3)
		expect(int(screen.entries[two]) == 3, "a third digit that does not fit starts a new number")
		screen.type_digit(0)
		expect(int(screen.entries[two]) == 30, "0 after a digit that has room makes 30")
		screen.type_digit(0)
		expect(int(screen.entries[two]) == 30, "0 as a first digit does nothing")
	if three >= 0:
		screen.select(three)
		for d in [1, 4, 4]:
			screen.type_digit(d)
		expect(int(screen.entries[three]) == 144, "three digits make 144 (got %d)" % int(screen.entries[three]))
	screen.select(0)
	if _free(screen, 0):
		screen.type_digit(0)
		expect(int(screen.entries[0]) == 0, "0 on the bottom row does nothing")
		screen.type_digit(7)
		expect(int(screen.entries[0]) == 7, "a bottom stone takes one digit")
	screen.erase()
	expect(int(screen.entries[0]) == 0 or not _free(screen, 0), "Erase clears a chosen stone")


func _complaints() -> void:
	_clean()
	var screen: Control = await _fresh(Vector2i(414, 896))
	screen.open(0)
	var sol: Array = Factory.reference_solution(0)
	var pick: Array = []
	for tri in Rules.triangles(5):
		if _free(screen, int(tri[0])) and int(sol[tri[1]]) + int(sol[tri[2]]) >= 10:
			pick = tri
			break
	expect(not pick.is_empty(), "board 1 has a free top with a sum of 10 or more")
	if pick.is_empty():
		return
	var top: int = pick[0]
	var left: int = pick[1]
	var right: int = pick[2]
	_put(screen, left, int(sol[left]))
	_put(screen, right, int(sol[right]))
	var total: int = int(sol[left]) + int(sol[right])
	var wrong := 10 + ((total % 10) + 1) % 10
	screen.select(top)
	screen.type_digit(1)
	expect(screen.status.text == Look.t("Type a new number to change this stone."), "a number still being typed is not yet a complaint")
	screen.type_digit(wrong % 10)
	var expected := Look.t("%d and %d make %d, not %d.") % [int(sol[left]), int(sol[right]), total, wrong]
	expect(screen.status.text == expected, "complaint names the sum (%s)" % screen.status.text)
	expect(screen.stones[top].text == "≠ %d" % wrong, "the upper stone keeps the number the player wrote, marked")
	expect(screen.stones[top].accessibility_name.ends_with("does not add up") or screen.stones[top].accessibility_name.find("does not add up") >= 0, "the upper stone is named as not adding up")
	screen.undo()
	expect(screen.status.text != expected, "undo removes the complaint")
	screen.undo()
	expect(int(screen.entries[top]) == 0, "two undos clear the upper stone again")


func _undo_fuzz() -> void:
	_clean()
	var screen: Control = await _fresh(Vector2i(375, 667))
	screen.open(29)
	var start: Array = screen.entries.duplicate()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261226
	for batch in 5:
		var before: Array = screen.entries.duplicate()
		for step in 200:
			screen.select(rng.randi_range(0, screen.stones.size() - 1))
			if rng.randi_range(0, 11) == 10:
				screen.erase()
			else:
				screen.type_digit(rng.randi_range(0, 9))
		for step in 200:
			screen.undo()
		expect(screen.entries == before, "200 random actions undo back to their start (batch %d)" % batch)
	expect(screen.entries == start, "1000 random actions undo back to the start of the board")


func _solve_by_typing(screen: Control) -> void:
	var sol: Array = Factory.reference_solution(screen.board)
	for i in range(screen.stones.size()):
		_put(screen, i, int(sol[i]))


func _solving() -> void:
	_clean()
	for board in [0, 59]:
		var screen: Control = await _fresh(Vector2i(375, 667))
		var count := [0]
		screen.solved.connect(func(_b: int) -> void: count[0] += 1)
		screen.open(board)
		_solve_by_typing(screen)
		expect(screen.is_solved(), "board %d is solved by typing" % (board + 1))
		expect(count[0] == 1, "board %d emits solved once (got %d)" % [board + 1, count[0]])
		expect(screen.onward_button.visible and not screen.keypad.visible, "a win swaps the keys for the way on")
		expect(screen.status.text == Look.t("Every sum is right."), "a win says every sum is right")
		for i in 3:
			await process_frame
		expect(_inside(screen.onward_button.get_global_rect(), Vector2i(375, 667)), "the way on is on the screen on board %d" % (board + 1))
		screen.undo()
		expect(screen.keypad.visible and not screen.onward_button.visible, "Undo brings the keys back")


func _hints() -> void:
	_clean()
	var screen: Control = await _fresh(Vector2i(375, 667))
	screen.open(59)
	var sol: Array = Factory.reference_solution(59)
	screen.hint()
	var target: int = screen.selected
	expect(target >= 0 and int(screen.entries[target]) == 0, "the first press points at an empty stone")
	expect(screen.why != "", "the first press keeps the reason in why")
	screen.hint()
	expect(int(screen.entries[target]) == int(sol[target]), "the second press fills the pointed stone with the right number")
	var presses := 0
	while not screen.is_solved() and presses < 400:
		screen.hint()
		screen.hint()
		presses += 2
	expect(screen.is_solved(), "hints alone finish board 60 (%d presses)" % presses)


func _mistake_hint() -> void:
	_clean()
	var screen: Control = await _fresh(Vector2i(375, 667))
	screen.open(0)
	var sol: Array = Factory.reference_solution(0)
	for i in range(5):
		if _free(screen, i):
			screen.select(i)
			screen.type_digit(int(sol[i]) % 9 + 1)
			screen.hint()
			expect(screen.selected == i, "a wrong bottom number is the one the hint points at")
			return
	expect(false, "board 1 has a free bottom stone for the mistake check")


func _restart_and_save() -> void:
	var screen: Control = await _fresh(Vector2i(375, 667))
	screen.open(4)
	var free := -1
	for i in range(screen.stones.size()):
		if _free(screen, i):
			free = i
			break
	if free >= 0:
		screen.select(free)
		screen.type_digit(3)
	var saved: Array = screen.entries.duplicate()
	screen.close()
	screen = await _fresh(Vector2i(375, 667))
	screen.open(-1)
	expect(screen.board == 4, "the board saved last comes back")
	expect(screen.entries == saved, "a new instance brings back the same entries")
	screen.restart()
	expect(screen.entries == Rules.blank(screen.level), "restart clears the stones the player wrote")
	expect(screen.history.size() == 1, "restart is one step, so Undo brings the stones back")
	expect(Progress.entries_for(Progress.load_saved(), 4) == Rules.blank(screen.level), "restart is saved")


func _larger_text() -> void:
	_clean()
	Display.set_large_text(true)
	var screen: Control = await _fresh(Vector2i(414, 896))
	screen.open(59)
	screen.restyle()
	for i in 4:
		await process_frame
	var size := Vector2i(414, 896)
	expect(screen.keypad.get_global_rect().end.y <= size.y, "Larger text keeps the number keys on the screen")
	for item in screen.find_children("*", "BaseButton", true, false):
		var b := item as BaseButton
		if b.is_visible_in_tree():
			expect(_inside(b.get_global_rect(), size), "Larger text: %s is on the screen" % b.accessibility_name)
	Display.set_large_text(false)
