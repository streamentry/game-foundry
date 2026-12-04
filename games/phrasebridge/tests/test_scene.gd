extends SceneTree

const Rules = preload("res://scripts/rules.gd")

func _initialize() -> void:
	call_deferred("_run")

func _connectors_plain(game) -> bool:
	for l in game.links_ui:
		if l.text != "│":
			return false
	return true

func _connectors_lit(game) -> bool:
	for l in game.links_ui:
		if l.modulate != Color(1, 1, 1, 1):
			return false
	return true

func _scaled_nodes(node: Node) -> Array:
	var out: Array = []
	for child in node.get_children():
		if child.has_meta("base_font"):
			out.append(child)
		out.append_array(_scaled_nodes(child))
	return out

func _run() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	if game.puzzles.size() != 21:
		printerr("FAIL load")
		quit(1)
		return
	game._open("practice")
	game.complete = false
	game._reset()
	var answer: Array = game._p().answer
	game._tap_slot(2)
	game._tap_bank(game._p().bank.find(answer[2]))
	game._undo()
	if game.slots != ["", "", ""]:
		printerr("FAIL undo")
		quit(1)
		return
	game._hint()
	if game.slots[0] != answer[0] or game.hints < 1:
		printerr("FAIL hint")
		quit(1)
		return
	# A full wrong arrangement shows link marks after a check.
	game._reset()
	var wrong := [answer[2], answer[1], answer[0]]
	for word in wrong:
		game._tap_bank(game._p().bank.find(word))
	game._check()
	if game.complete or not game.marks_shown:
		printerr("FAIL marks after wrong check")
		quit(1)
		return
	var expected_status: Array = Rules.link_status(game._p(), wrong)
	for i in range(4):
		var text: String = game.links_ui[i].text
		var expected_prefix := "✓" if expected_status[i] else "○"
		if not text.begins_with(expected_prefix):
			printerr("FAIL link mark %d: %s" % [i, text])
			quit(1)
			return
	# Removing a word hides the marks again.
	game._tap_slot(0)
	if game.marks_shown or not _connectors_plain(game):
		printerr("FAIL marks hidden after edit")
		quit(1)
		return
	# Restore the hinted state and finish the bridge.
	game._reset()
	game._hint()
	if game.slots[0] != answer[0]:
		printerr("FAIL restore hint")
		quit(1)
		return
	for i in range(1, 3):
		game._tap_slot(i)
		game._tap_bank(game._p().bank.find(answer[i]))
	game.reduced_motion = true
	game._check()
	if not game.complete:
		printerr("FAIL complete")
		quit(1)
		return
	for l in game.links_ui:
		if not l.text.begins_with("✓  ") or l.modulate != Color(1, 1, 1, 1):
			printerr("FAIL reduced motion bridge")
			quit(1)
			return
	game._open("daily")
	game._open("practice")
	if not game.complete or game.slots != answer:
		printerr("FAIL resume")
		quit(1)
		return
	# Bridge lighting with motion: connectors end fully lit after the tween.
	game.reduced_motion = false
	game._next()
	game.complete = false
	game._reset()
	var next_answer: Array = game._p().answer
	for i in range(3):
		game._tap_slot(i)
		game._tap_bank(game._p().bank.find(next_answer[i]))
	game._check()
	if not game.complete:
		printerr("FAIL second puzzle complete")
		quit(1)
		return
	await create_timer(0.7).timeout
	if not _connectors_lit(game):
		printerr("FAIL bridge light tween end state")
		quit(1)
		return
	# Old saves without a settings key still load with default settings.
	var save_path := "user://phrasebridge-progress-v1.json"
	var old_save := FileAccess.open(save_path, FileAccess.WRITE)
	old_save.store_string(JSON.stringify({"records": {}, "practice": 0}))
	old_save.close()
	var legacy = load("res://scenes/main.tscn").instantiate()
	root.add_child(legacy)
	await process_frame
	if legacy.puzzles.size() != 21 or legacy.larger_text or legacy.reduced_motion:
		printerr("FAIL old save compatibility")
		quit(1)
		return
	root.remove_child(legacy)
	legacy.free()
	# Practice intro reports the bridges built count.
	game._open("practice")
	if not game.intro.text.contains("Bridges built:"):
		printerr("FAIL bridges built intro")
		quit(1)
		return
	# Larger text scales every tagged label and button, and toggles back.
	game._toggle_text()
	if game.title.get_theme_font_size("font_size") != int(round(30 * 1.2)):
		printerr("FAIL larger text title size")
		quit(1)
		return
	var tagged := _scaled_nodes(game)
	if tagged.is_empty():
		printerr("FAIL no scaled nodes")
		quit(1)
		return
	for node in tagged:
		if node.get_theme_font_size("font_size") < 16:
			printerr("FAIL text below 16 px: %s" % node.name)
			quit(1)
			return
	game._toggle_text()
	if game.title.get_theme_font_size("font_size") != 30 or game.larger_text:
		printerr("FAIL larger text toggle back")
		quit(1)
		return
	# Calm motion persists across a fresh scene instance.
	game._toggle_motion()
	if not game.reduced_motion or not game.motion_button.text.contains("On"):
		printerr("FAIL calm motion toggle")
		quit(1)
		return
	var reopened = load("res://scenes/main.tscn").instantiate()
	root.add_child(reopened)
	await process_frame
	if not reopened.reduced_motion or reopened.larger_text:
		printerr("FAIL settings persisted")
		quit(1)
		return
	root.remove_child(reopened)
	reopened.free()
	# Restore both settings so the save is clean.
	game._toggle_motion()
	if game.reduced_motion or game.larger_text:
		printerr("FAIL settings restored")
		quit(1)
		return
	print("PASS scene interaction, hint, undo, link marks, bridge lighting, completion and saved session")
	quit(0)
