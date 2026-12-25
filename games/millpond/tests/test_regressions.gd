extends SceneTree
## Defects an independent review found on 2026-12-25, each kept as a test.
const R = preload("res://scripts/rules.gd")
const Save = preload("res://scripts/save.gd")
const Display = preload("res://scripts/kit/display.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(120.0).timeout.connect(func() -> void:
		push_error("regressions watchdog")
		quit(1))
	call_deferred("_run")


func _wipe() -> void:
	for p in [Save.PATH, Save.PATH + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _open() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for i in 4:
		await process_frame
	return scene


func _wait(s: Node, want: Callable, frames: int = 900) -> bool:
	for i in frames:
		if want.call():
			return true
		await process_frame
	return want.call()


func _run() -> void:
	_wipe()
	Display.clear_saved()
	root.size = Vector2i(414, 896)
	var s: Node = await _open()
	await _rebuild_while_showing(s)
	await _refusal_is_seen(s)
	await _note_follows_language(s)
	await _fits(s)
	s.queue_free()
	await process_frame
	await _odd_saves()
	_wipe()
	Display.clear_saved()
	print("regressions checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _fresh(s: Node, level: String) -> void:
	s.instant = true
	s.set_up({"level": level, "two": false, "fly": true}, true)
	s.data["first"] = 0
	s.st = R.new_game(0, true)
	s._new_epoch()
	s.sheets.close_sheets()
	s.instant = false
	s.render()


## 1 (high). Changing the language or the colours while the computer's turn was being
## played back killed the playback and left the game waiting for ever.
func _rebuild_while_showing(s: Node) -> void:
	_fresh(s, "gentle")
	s.tap_point(0)
	expect(await _wait(s, func() -> bool: return s.busy == "show"), "the computer's turn is being shown")
	s.sheets._set_language("de")
	s.sheets.close_sheets()
	expect(await _wait(s, func() -> bool: return s.my_turn(), 240), "a language change during the playback gives the turn back (busy '%s')" % s.busy)
	expect(not s.undo_btn.disabled and not s.hint_btn.disabled, "and the buttons work")
	s.sheets._set_language("en")
	s.sheets.close_sheets()
	s.show_again()
	expect(s.busy == "again", "the last turn is being shown again")
	s.sheets._set_look("night")
	s.sheets.close_sheets()
	expect(await _wait(s, func() -> bool: return s.my_turn(), 240), "a colour change during Replay gives the turn back (busy '%s')" % s.busy)
	s.sheets._set_look("auto")
	s.sheets.close_sheets()


## 2 (medium). A tap during the computer's turn showed no reason then, and a stale one after.
func _refusal_is_seen(s: Node) -> void:
	_fresh(s, "gentle")
	s.tap_point(0)
	await _wait(s, func() -> bool: return s.busy == "show")
	s.tap_point(5)
	expect(s.status.text == "Wait: Lotte is playing.", "the reason is shown while the computer plays: %s" % s.status.text)
	await _wait(s, func() -> bool: return s.my_turn(), 300)
	expect(not s.status.text.begins_with("Wait"), "and is gone when it is your turn: %s" % s.status.text)
	s.show_again()
	s.tap_point(5)
	expect(s.status.text == "The last turn is being shown.", "a tap during Replay says so at once: %s" % s.status.text)
	await _wait(s, func() -> bool: return s.my_turn(), 300)
	expect(s.status.text != "The last turn is being shown.", "and not afterwards: %s" % s.status.text)
	s.instant = true


## 7 (low). "Gerda closed a mill and took a stone." stayed English after a language change.
func _note_follows_language(s: Node) -> void:
	s.qa_mode("trail")
	expect(s.status.text == "Gerda closed a mill and took a stone.", "the note is shown")
	s.sheets._set_language("de")
	s.sheets.close_sheets()
	expect(s.status.text != "Gerda closed a mill and took a stone." and s.status.text.contains("Gerda"), "and follows the language: %s" % s.status.text)
	s.sheets._set_language("en")
	s.sheets.close_sheets()
	await process_frame


## 4, 5, 6 (medium). Targets under 44 pt on a 320 pt phone; buttons cut off on a 4:3 tablet
## and, with Larger text, on a 375 x 667 phone.
func _fits(s: Node) -> void:
	s.qa_mode("move")
	s.sheets.close_sheets()
	for size in [Vector2i(320, 568), Vector2i(360, 640), Vector2i(768, 1024), Vector2i(375, 667)]:
		root.size = size
		for i in 8:
			await process_frame
		var scale: float = size.x / s.get_viewport().get_visible_rect().size.x
		var least := 999.0
		for b in s.board.points:
			least = minf(least, minf(b.size.x, b.size.y) * scale)
		expect(least >= 43.9, "%s: point targets are %.1f pt" % [size, least])
		expect(s.page.get_combined_minimum_size().y <= s.scroll.size.y + 0.5, "%s: no scrolling to play (%d of %d)" % [size, s.page.get_combined_minimum_size().y, s.scroll.size.y])
	Display.set_large_text(true)
	Display.apply(s)
	for i in 8:
		await process_frame
	expect(s.page.get_combined_minimum_size().y <= s.scroll.size.y + 0.5, "375x667 with Larger text, English: no scrolling to play (%d of %d)" % [s.page.get_combined_minimum_size().y, s.scroll.size.y])
	var screen := Rect2(Vector2.ZERO, s.get_viewport().get_visible_rect().size)
	for b in [s.undo_btn, s.hint_btn, s.again_btn]:
		expect(screen.encloses(b.get_global_rect()), "375x667 with Larger text: %s is on the screen" % b.text)
	Display.set_large_text(false)
	Display.apply(s)
	root.size = Vector2i(414, 896)
	for i in 6:
		await process_frame


## 3, 9, 10. A save whose version is not a number stopped every launch; "counted" on an
## unfinished game was believed; a starting side of 0.5 was accepted.
func _odd_saves() -> void:
	for text in ["{\"version\":\"1\",\"state\":{\"first\":0,\"log\":[0,8]}}", "{\"version\":true,\"state\":{}}", "{\"version\":[1],\"state\":{}}", "{\"version\":{},\"state\":{}}"]:
		var f := FileAccess.open(Save.PATH, FileAccess.WRITE)
		f.store_string(text)
		f.close()
		var s: Node = await _open()
		expect(not s.st.is_empty() and s.my_turn() and s.st["log"].is_empty(), "a save with an odd version opens a fresh game: %s" % text.left(24))
		s.queue_free()
		await process_frame
	expect(Save.restore("{\"game\":5,\"version\":1,\"state\":{}}").is_empty() and Save.restore("{\"game\":\"Millpond\",\"version\":\"1\",\"state\":{}}").is_empty(), "odd backups are refused quietly")
	expect(not Save.clean({"first": 0, "log": [0, 8], "counted": true})["counted"], "an unfinished game is never marked as counted")
	expect(R.replay(0.5, true, []).is_empty() and R.replay(NAN, true, []).is_empty(), "the starting side must be 0 or 1")
