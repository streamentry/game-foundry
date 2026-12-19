extends SceneTree
## Moon watch: the pure rule, the crescent on the real scene (only on the watched
## plaque, only during play), the once-per-hand status line, saves without the key,
## the help key, and a seeded simulation (rules and computer players only) of how
## often the watch fires. The simulation fails only if it fires in more than 20%.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const SIM_HANDS := 400
const FIRE_LIMIT := 0.2
const YOU_LINE := "You have every point so far."
const MOON_KEY := "Moon: one player has every point so far."
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(240.0)
	watchdog.timeout.connect(func() -> void:
		push_error("moon watch watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in ["user://hearts_v1.json", "user://hearts_v1.json.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _hearts(n: int) -> Array:
	var out: Array = []
	for i in n:
		out.append(26 + i)
	return out


func _empty() -> Array:
	return [[], [], [], []]


# (a) The pure rule.
func _check_rule() -> void:
	expect(R.moon_watch(_empty()) == -1, "no points taken: no watch")
	expect(R.moon_watch([[26], [27], [], []]) == -1, "points split between two seats: no watch")
	expect(R.moon_watch([_hearts(4), [], [], []]) == -1, "four hearts is not enough")
	expect(R.moon_watch([_hearts(5), [], [], []]) == 0, "five hearts from one seat: seat 0 is watched")
	expect(R.moon_watch([[], [], [R.QUEEN_SPADES, 26], []]) == -1, "the queen and one heart is not a moon run")
	expect(R.moon_watch([[], [], [R.QUEEN_SPADES], []]) == -1, "the queen alone is not a moon run")
	expect(R.moon_watch([[], [], [R.QUEEN_SPADES] + _hearts(5), []]) == 2, "the queen and five hearts watch seat 2")
	expect(R.moon_watch([_hearts(10), [], [], [30]]) == -1, "a point card on another seat cancels the watch")
	var all := _hearts(13)
	all.append(R.QUEEN_SPADES)
	expect(R.moon_watch([[], all, [], []]) == 1, "all 26 points: seat 1 is watched (it will shoot)")


# (b) The real scene: crescent, status line, saves, the help key.
func _run() -> void:
	_clean()
	_check_rule()
	root.size = Vector2i(414, 896)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	for i in 4:
		await process_frame
	scene.qa_reset(11)
	var plaques: Array = scene.hud.plaques

	# Saves: a snapshot without moon_noted still restores, with nobody named.
	var snap: Dictionary = scene.hand_snapshot()
	expect(snap.has("moon_noted"), "hand snapshots carry moon_noted")
	var old_save := snap.duplicate()
	old_save.erase("moon_noted")
	expect(scene._restore_hand(old_save) and scene.moon_noted == -1, "a save without moon_noted restores with -1")

	# Status line: the first watched moment names the seat, and only once per hand.
	scene.won = [_hearts(10), [], [], []]
	scene.moon_noted = -1
	scene.note = ""
	scene._check_moon()
	expect(scene.note == YOU_LINE, "status names you once you have every point (got: %s)" % scene.note)
	scene.note = "something else"
	scene._check_moon()
	expect(scene.note == "something else" and scene.moon_noted == 0, "the moon line is not repeated in the same hand")
	scene.qa_reset(12)
	expect(scene.moon_noted == -1, "a new hand clears the moon note")

	# Crescent: visible only on the watched plaque, in play or trick, never blocks taps.
	scene.won = [_hearts(10), [], [], []]
	scene.phase = "play"
	scene.render()
	expect((plaques[0]["moon"] as Control).visible, "crescent shows on the watched seat during play")
	expect(not (plaques[1]["moon"] as Control).visible and not (plaques[2]["moon"] as Control).visible and not (plaques[3]["moon"] as Control).visible, "crescent is hidden on the other seats")
	expect((plaques[0]["num"] as Label).accessibility_name.contains("may shoot the moon"), "watched plaque name says may shoot the moon (%s)" % (plaques[0]["num"] as Label).accessibility_name)
	expect(not (plaques[1]["num"] as Label).accessibility_name.contains("moon"), "other plaques do not say moon")
	expect((plaques[0]["moon"] as Control).mouse_filter == Control.MOUSE_FILTER_IGNORE, "the crescent ignores taps")
	scene.phase = "trick"
	scene.render()
	expect((plaques[0]["moon"] as Control).visible, "crescent still shows during a trick")
	for ph in ["pass", "hand_end", "finished"]:
		scene.phase = ph
		scene.render()
		var lit := false
		for p in plaques:
			lit = lit or (p["moon"] as Control).visible
		expect(not lit, "crescent is hidden in %s" % ph)
	scene.phase = "play"
	scene.won = [[], [], _hearts(10), []]
	scene.render()
	expect((plaques[2]["moon"] as Control).visible and not (plaques[0]["moon"] as Control).visible, "the crescent moves to the seat that has the points")
	expect((plaques[2]["num"] as Label).accessibility_name.contains("North"), "that plaque is named North")
	scene.won = [[], _hearts(13) + [R.QUEEN_SPADES], [], []]
	scene.render()
	expect((plaques[1]["moon"] as Control).visible, "a shooter with all 26 still shows the crescent")
	scene.won = [_hearts(5), [], _hearts(0), [R.QUEEN_SPADES]]
	scene.render()
	var none := true
	for p in plaques:
		none = none and not (p["moon"] as Control).visible
	expect(none, "points split between seats: no crescent")

	# Help key: the new row is in the "?" sheet and reads in 10 words or fewer.
	scene.qa_reset(13)
	scene.sheets.open_help()
	for i in 2:
		await process_frame
	var sheet: Control = scene.sheets.help_sheet()
	var found := ""
	if sheet != null:
		for node in scene.get_tree().get_nodes_in_group("help_key"):
			if sheet.is_ancestor_of(node) and str((node as Control).accessibility_name).contains("every point so far"):
				found = str((node as Control).accessibility_name)
	expect(found == MOON_KEY, "the help key explains the moon: %s" % found)
	expect(MOON_KEY.split(" ", false).size() <= 10, "the moon key is at most 10 words")
	scene.sheets.close_sheets()
	scene.queue_free()
	await process_frame

	# (c) Simulation: how often does the watch fire over seeded hands?
	var sim := _simulate()
	var fired: int = sim[0]
	var fired_shot: int = sim[1]
	var shots: int = sim[2]
	var share := float(fired) / float(SIM_HANDS)
	print("moon watch simulation: %d seeded hands (rules and AI only)" % SIM_HANDS)
	print("  watch fired at some point in %d hands (%.1f%%)" % [fired, share * 100.0])
	print("  of those, %d ended in a moon shot (%.1f%% of fired hands)" % [fired_shot, 100.0 * float(fired_shot) / maxf(1.0, float(fired))])
	print("  moon shots in all hands: %d (%.1f%%)" % [shots, 100.0 * float(shots) / float(SIM_HANDS)])
	expect(share <= FIRE_LIMIT, "the watch must not fire in more than 20%% of hands (%.1f%%)" % (share * 100.0))

	_clean()
	print("moon watch checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


## Plays SIM_HANDS seeded hands with the computer players in every seat, the same
## void and break bookkeeping as the table. Returns [fired, fired and shot, shot].
func _simulate() -> Array:
	var fired := 0
	var fired_shot := 0
	var shots := 0
	for h in SIM_HANDS:
		var rng := RandomNumberGenerator.new()
		rng.seed = 7000 + h
		var d := R.deck()
		for i in range(d.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var tmp: int = d[i]
			d[i] = d[j]
			d[j] = tmp
		var hands: Array = [[], [], [], []]
		for i in 52:
			hands[i % 4].append(d[i])
		var dir := R.pass_dir(h)
		if dir != R.HOLD:
			var passes: Array = []
			for s in 4:
				passes.append(AI.choose_pass(hands[s])["cards"])
			for s in 4:
				for c in passes[s]:
					hands[s].erase(c)
			for s in 4:
				hands[R.pass_target(s, dir)].append_array(passes[s])
		var won: Array = [[], [], [], []]
		var voids: Array = [[], [], [], []]
		var seen: Array = []
		var broken := false
		var leader := R.first_leader(hands)
		var hand_fired := false
		for t in 13:
			var trick: Array = []
			for i in 4:
				var seat := R.seat_of(leader, i)
				var ctx := {"hand": hands[seat], "seat": seat, "trick": trick, "leader": leader,
					"first": seen.size() < 4, "broken": broken, "seen": seen, "voids": voids}
				var c: int = AI.choose(ctx)["card"]
				if not trick.is_empty() and R.suit(c) != R.suit(trick[0]) and not R.suit(trick[0]) in voids[seat]:
					voids[seat].append(R.suit(trick[0]))
				if R.suit(c) == R.HEART:
					broken = true
				hands[seat].erase(c)
				trick.append(c)
				seen.append(c)
			var w := R.seat_of(leader, R.winning_index(trick))
			for c in trick:
				if R.points_of(c) > 0:
					won[w].append(c)
			if R.moon_watch(won) >= 0:
				hand_fired = true
			leader = w
		var taken: Array = []
		for s in 4:
			taken.append(R.trick_points(won[s]))
		var shot: bool = int(R.score_hand(taken)["moon"]) >= 0
		if hand_fired:
			fired += 1
			if shot:
				fired_shot += 1
		if shot:
			shots += 1
	return [fired, fired_shot, shots]
