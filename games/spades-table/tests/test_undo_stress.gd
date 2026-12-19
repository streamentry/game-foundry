extends SceneTree
## Undo, save and reload under random play in the real scene: seeded random bids and
## legal card plays over 300-point games. Before each human action the full state is
## snapshotted; undo must restore exactly the snapshot taken before the action, several
## steps back too. Saves are reloaded into a fresh scene again and again; a truncated or
## garbage save must resume a valid hand or deal a new one. Double taps apply once.
const R = preload("res://scripts/rules.gd")
const UNDO_DEPTH := 30  # mirrors main.gd UNDO_DEPTH
const TARGET := 300
const MIN_ACTIONS := 1000
const MIN_HANDS := 30
const MIN_RELOADS := 100
const MAX_GAMES := 60
const UNDO_CHANCE := 0.3
const RELOAD_CHANCE := 0.15
const SAVE := "user://spades_v1.json"
const MAIN := "res://scenes/main.tscn"
var checks := 0
var failures := 0
var actions := 0
var undos := 0
var reloads := 0
var hands_played := 0
var games := 0
var rng := RandomNumberGenerator.new()
# The live scene, replaced each time a save is reloaded into a fresh one.
var live: Node
# Full states expected on the undo stack, oldest first. Cleared wherever the game
# clears its own stack: a deal, a finished hand and a relaunch.
var model: Array = []


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(240.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: undo stress watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in [SAVE, SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _same(a: Variant, b: Variant) -> bool:
	return JSON.stringify(a) == JSON.stringify(b)


## Everything a player can see or act on, copied so later changes do not alter it.
func _state(s: Node) -> Dictionary:
	return {"hands": s.hands.duplicate(true), "bids": s.bids.duplicate(), "tricks": s.tricks.duplicate(),
		"trick": s.trick.duplicate(), "last_trick": s.last_trick.duplicate(true), "leader": s.leader,
		"turn": s.turn, "broken": s.broken, "seen": s.seen.duplicate(), "voids": s.voids.duplicate(true),
		"phase": s.phase, "scores": s.scores.duplicate(), "bags": s.bags.duplicate(),
		"dealer": s.dealer, "hand_no": s.hand_no}


## True when a loaded or undone scene is in a state the player can continue from.
func _valid(s: Node) -> bool:
	if not s.phase in ["bid", "play", "hand_end", "finished"]:
		return false
	if not s.target in [500, 300]:
		return false
	for v in s.voids:
		for su in v:
			if int(su) < 0 or int(su) > 3:
				return false
	if s.phase == "bid" or s.phase == "play":
		var all := {}
		var n := 0
		for h in s.hands:
			n += h.size()
			for c in h:
				all[c] = true
		for c in s.seen:
			all[c] = true
		n += s.seen.size()
		if n != 52 or all.size() != 52 or s.turn != 0:
			return false
	return true


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	live = _fresh_scene()
	for i in 4:
		await process_frame
	rng.seed = 20261219
	while (actions < MIN_ACTIONS or hands_played < MIN_HANDS or reloads < MIN_RELOADS) and games < MAX_GAMES:
		games += 1
		live.target = TARGET
		live.qa_reset(8000 + games)
		model.clear()
		await _play_game()
	_double_taps()
	await _bad_saves()
	live.queue_free()
	await process_frame
	_clean()
	print("undo stress actions=%d undos=%d reloads=%d hands=%d games=%d checks=%d failures=%d" % [
		actions, undos, reloads, hands_played, games, checks, failures])
	quit(1 if failures > 0 else 0)


func _fresh_scene() -> Node:
	var s: Node = load(MAIN).instantiate()
	s.instant = true
	root.add_child(s)
	return s


func _play_game() -> void:
	var guard := 0
	while live.phase != "finished" and guard < 40:
		guard += 1
		await _play_hand()
		if live.phase == "hand_end":
			hands_played += 1
			_check_hand_end()
			# qa_reset seeds only the first deal of a game, so seed each later deal here.
			live.next_seed = rng.randi_range(0, 1 << 30)
			live.next_hand()
			model.clear()
			expect(live.phase == "bid" or live.phase == "finished", "a new hand or the finished game follows a hand end")
			expect(not live.can_undo(), "undo is not available at the start of a hand")


func _play_hand() -> void:
	var guard := 0
	while live.phase != "hand_end" and live.phase != "finished" and guard < 200:
		guard += 1
		if live.phase == "bid" and live.turn == 0:
			await _human_bid()
		elif live.phase == "play" and live.turn == 0:
			await _human_play()
		elif live.phase == "trick":
			live.collect()
		else:
			live._pump()
	expect(guard < 200, "a hand finishes within 200 steps")


func _check_hand_end() -> void:
	expect(not live.can_undo(), "no undo once a hand has ended")
	expect(live.hand_snapshot().is_empty(), "a finished hand has no snapshot to undo to")
	var scores_before: Array = live.scores.duplicate()
	live.undo()
	expect(_same(live.scores, scores_before) and live.phase == "hand_end", "undo does nothing after a hand ends")


func _human_bid() -> void:
	if rng.randf() < RELOAD_CHANCE:
		await _reload()
		return
	var before := _state(live)
	if rng.randf() < 0.3:
		live.hint()
		expect(live.bid_pick >= 0 and live.bid_pick <= 13, "a bid hint is in range (%d)" % live.bid_pick)
	else:
		live.pick_bid(rng.randi_range(0, 13))
	expect(_same(_state(live), before), "picking a bid changes nothing until it is confirmed")
	var n: int = live.bid_pick
	if n < 0:
		live.pick_bid(0)
		n = 0
	live.confirm_bid()
	actions += 1
	model.append(before)
	if model.size() > UNDO_DEPTH:
		model.pop_front()
	expect(live.bids[0] == n, "the confirmed bid is kept (%d)" % n)
	expect(live.undo_stack.size() == model.size(), "the undo stack holds %d snapshots (%d)" % [model.size(), live.undo_stack.size()])
	# A second tap on Confirm applies nothing.
	var after := _state(live)
	live.confirm_bid()
	expect(_same(_state(live), after) and live.undo_stack.size() == model.size(), "a double tap on Confirm bid applies once")


func _human_play() -> void:
	var legal: Array = R.legal(live.hands[0], live.trick, live.broken)
	expect(not legal.is_empty(), "a human turn always has a legal card")
	if not model.is_empty() and rng.randf() < UNDO_CHANCE:
		_undo_steps()
		return
	if rng.randf() < RELOAD_CHANCE:
		await _reload()
		return
	var card: int = legal[rng.randi_range(0, legal.size() - 1)]
	if rng.randf() < 0.25:
		var still := _state(live)
		live.hint()
		expect(live.hint_card in legal, "a play hint is a legal card")
		expect(_same(_state(live), still), "a hint changes no game state")
		card = live.hint_card
	var before := _state(live)
	if rng.randf() < 0.5:
		live.tap_card(card)  # first tap selects
		live.tap_card(card)  # second tap plays
	else:
		live.play_human(card)
	actions += 1
	expect(not card in live.hands[0], "a played card leaves the hand")
	if live.phase == "hand_end" or live.phase == "finished":
		# This play ended the hand, and the game clears its undo history with it.
		model.clear()
		expect(live.undo_stack.is_empty(), "a finished hand clears the undo history")
		return
	model.append(before)
	if model.size() > UNDO_DEPTH:
		model.pop_front()
	expect(live.undo_stack.size() == model.size(), "the undo stack holds %d snapshots (%d)" % [model.size(), live.undo_stack.size()])
	# A second play of the same card, as from a double tap, applies nothing.
	var after := _state(live)
	live.play_human(card)
	expect(_same(_state(live), after) and live.undo_stack.size() == model.size(), "a double play of %s applies once" % R.name_card(card))


## Undoes one step, or a few in a row, and checks each restored state against the model.
func _undo_steps() -> void:
	var steps := 1 + rng.randi_range(0, mini(3, model.size() - 1))
	for i in steps:
		if model.is_empty():
			break
		var expected: Dictionary = model.pop_back()
		expect(live.can_undo(), "undo is available (undo %d)" % (undos + 1))
		live.undo()
		undos += 1
		expect(_same(_state(live), expected), "undo restores the state before that action (undo %d)" % undos)
		expect(live.turn == 0 and (live.phase == "bid" or live.phase == "play"), "after an undo it is your turn again")
	actions += 1
	expect(live.undo_stack.size() == model.size(), "the undo stack matches the model after undos (%d)" % live.undo_stack.size())


## Saves the scene, frees it, and loads a fresh scene from the file. The new scene
## must match the saved state and start with an empty undo history.
func _reload() -> void:
	var before := _state(live)
	live.persist()
	await _free_scene(live)
	live = _fresh_scene()
	reloads += 1
	actions += 1
	expect(_same(_state(live), before), "a reload restores the same state (reload %d)" % reloads)
	expect(not live.can_undo(), "undo history does not survive a relaunch")
	model.clear()


## Frees a scene. The kit's safe-area hook binds a callback to the viewport's size_changed
## for each control; those links are dropped first, as the game never frees its own scene.
func _free_scene(s: Node) -> void:
	# Let queued calls on the scene's nodes run first, while the nodes still exist.
	await process_frame
	var vp := s.get_viewport()
	for c in vp.size_changed.get_connections():
		var cb: Callable = c["callable"]
		for arg in cb.get_bound_arguments():
			if arg is Node and (arg == s or s.is_ancestor_of(arg)):
				vp.size_changed.disconnect(cb)
				break
	root.remove_child(s)
	s.free()


func _read_save() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	return parsed


func _write_text(text: String) -> void:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _write_state(state: Dictionary) -> void:
	_write_text(JSON.stringify({"version": 1, "state": state}))


## Starts a fresh scene from whatever the save file holds, then checks it is playable.
func _load_check(label: String) -> void:
	await _free_scene(live)
	var s := _fresh_scene()
	expect(_valid(s), "%s: the scene resumes a valid state (phase %s)" % [label, s.phase])
	s.undo()
	expect(_valid(s), "%s: undo keeps the state valid" % label)
	await _free_scene(s)
	live = _fresh_scene()


func _set_path(node: Variant, path: Array, value: Variant) -> void:
	var cur: Variant = node
	for i in path.size() - 1:
		cur = cur[path[i]]
	cur[path[path.size() - 1]] = value


func _double_taps() -> void:
	live.qa_reset(8201)
	live.step_timer.stop()
	var guard := 0
	while live.phase != "play" and live.phase != "hand_end" and guard < 20:
		guard += 1
		live.hint()
		live.confirm_bid()
	var legal: Array = R.legal(live.hands[0], live.trick, live.broken)
	expect(live.phase == "play" and live.turn == 0 and not legal.is_empty(), "a double-tap check starts on your play")
	var card: int = legal[0]
	var depth: int = live.undo_stack.size()
	live.play_human(card)
	var once := _state(live)
	live.play_human(card)
	live.play_human(card)
	expect(_same(_state(live), once), "a triple play of one card applies once")
	expect(live.undo_stack.size() == depth + 1, "one play adds one undo snapshot")


func _bad_saves() -> void:
	# A mid-hand save gives the real structure to damage.
	live.qa_reset(8301)
	live.hint()
	live.confirm_bid()
	live.persist()
	var base: Dictionary = _read_save()["state"]
	var text := JSON.stringify({"version": 1, "state": base})
	# Truncated and empty files.
	for cut in [text.length() / 2, 3, 0]:
		_write_text(text.substr(0, cut))
		await _load_check("truncated save at %d" % cut)
	_write_text("[1, 2, 3]")
	await _load_check("save that is a JSON array")
	_write_text("null")
	await _load_check("save that is JSON null")
	# Garbage values inside an otherwise real save: each must load as a valid state.
	var cases: Array = [
		[["hand"], "junk"],
		[["hand", "phase"], "trick"],
		[["hand", "phase"], "hand_end"],
		[["hand", "phase"], 7],
		[["hand", "turn"], 3],
		[["hand", "leader"], -1],
		[["hand", "leader"], "2"],
		[["hand", "bids"], [1, 2, 3]],
		[["hand", "bids", 0], 99],
		[["hand", "bids", 0], 2.5],
		[["hand", "tricks"], [13, 0, 0, 0]],
		[["hand", "tricks", 1], -2],
		[["hand", "seen"], [0, 0]],
		[["hand", "seen"], "cards"],
		[["hand", "hands", 0], []],
		[["hand", "hands", 1], [1, 2, 3, 99]],
		[["hand", "trick"], [1, 2, 3, 4, 5]],
		[["hand", "trick"], [1]],
		[["hand", "voids"], [[9], [], [], []]],
		[["hand", "voids"], [[0], "x", [], []]],
		[["hand", "broken"], "yes"],
		[["hand", "last_trick"], "junk"],
		[["hand", "last_trick"], {"cards": [1, 2], "seats": [0, 1], "winner": 0}],
		[["hand", "last_trick"], {"cards": [1, 2, 3, 4], "seats": [0, 1, 2, 2], "winner": 0}],
		[["hand"], {"phase": "bid", "hands": "x"}],
		[["scores"], "x"],
		[["scores"], [1, 2, 3]],
		[["bags"], [99, 0]],
		[["dealer"], 9],
		[["hand_no"], -4],
		[["target"], 42],
		[["coach"], "x"],
		[["games_played"], -1],
		[["games_won"], 50],
		[["reduced_motion"], "maybe"],
	]
	for entry in cases:
		var state: Dictionary = base.duplicate(true)
		_set_path(state, entry[0], entry[1])
		_write_state(state)
		await _load_check("garbage %s = %s" % [str(entry[0]), JSON.stringify(entry[1])])
	# A deliberately wrong turn order in the play phase: the human's card lead is out of turn.
	var play_state: Dictionary = base.duplicate(true)
	play_state["hand"]["phase"] = "play"
	for s in play_state["hand"]["bids"].size():
		if play_state["hand"]["bids"][s] < 0:
			play_state["hand"]["bids"][s] = 1
	play_state["hand"]["turn"] = 2
	_write_state(play_state)
	await _load_check("play phase with the turn out of order")
	_clean()
