extends SceneTree
## MECHANICS.md edge cases not covered by test_crowd/test_scene:
## full-session determinism, focus loss, UI touches, release outside the
## street, release spam during recovery, capped crowd and long simulated play.
const Crowd = preload("res://crowd.gd")
const DT := 1.0 / 60.0
# Freed people settle at the street edges (DESTINATIONS ± jitter), so the
# legal area is wider than the walker's clamp.
const AREA := Rect2(Vector2(55, 185), Vector2(610, 910))
var failures := 0

func check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error(label)

func _initialize() -> void:
	TranslationServer.set_locale("en")  # tests assert English text
	call_deferred("run_checks")

func scripted_direction(frame: int) -> Vector2:
	# Deterministic wandering path that crosses the whole street.
	return Vector2.from_angle(float(frame / 90) * 1.7)

func play_session(m: Crowd, seed_value: int, release_every: int, rule: int = Crowd.RULE_MANUAL) -> void:
	m.reset(seed_value)
	m.release_rule = rule
	m.populate()
	var frame := 0
	while not m.finished():
		m.step(DT, scripted_direction(frame))
		if frame % release_every == release_every - 1:
			m.release()
		frame += 1

func invariants_hold(m: Crowd) -> bool:
	var follow := 0
	var free := 0
	for i in m.states.size():
		if not AREA.has_point(m.positions[i]):
			return false
		if m.states[i] == Crowd.FOLLOW:
			follow += 1
		elif m.states[i] == Crowd.FREE:
			free += 1
	var arrived := 0
	for n in m.arrived:
		arrived += n
	var n := m.positions.size()
	return (n <= Crowd.LIMIT and m.states.size() == n and m.exposure.size() == n
		and m.destinations.size() == n and m.cooldowns.size() == n
		and m.homes.size() == n and m.settled.size() == n
		and follow == m.followers and free == m.freed and arrived <= m.freed
		and m.pressure >= 0.0 and m.pressure <= 100.0
		and m.player.clamp(Crowd.MIN_POS, Crowd.MAX_POS) == m.player
		and m.elapsed <= Crowd.RUN_SECONDS)

func model_checks() -> void:
	# Same seed and same input: identical full state after a whole session.
	var a := Crowd.new()
	var b := Crowd.new()
	play_session(a, 42, 240)
	play_session(b, 42, 240)
	check(a.positions == b.positions and a.states == b.states and a.exposure == b.exposure
		and a.destinations == b.destinations and a.arrived == b.arrived
		and a.freed == b.freed and a.conversions == b.conversions
		and a.releases == b.releases and a.overloads == b.overloads
		and a.pressure == b.pressure and a.player == b.player, "full-session replay deterministic")
	play_session(b, 43, 240)
	check(a.positions != b.positions, "different seed gives a different street")

	# Release spam during recovery cannot free twice or reconvert.
	var m := Crowd.new()
	m.reset(5)
	for i in 6:
		m.add_npc(m.player + Vector2(i * 3, 0))
	for i in 45:
		m.step(DT, Vector2.ZERO)
	var group := m.followers
	check(group > 0 and m.release() == group, "first release frees the group")
	var freed_once := m.freed
	for i in 115:
		check(m.release() == 0, "release ignored during recovery")
		m.step(DT, Vector2.ZERO)
	check(m.releases == 1 and m.freed == freed_once and m.freed == group, "spam never double-counts")
	m.add_npc(m.player)
	var fresh := m.positions.size() - 1
	m.recovery = 0.05
	m.step(DT, Vector2.ZERO)
	check(m.states[fresh] == Crowd.SEEK, "no conversion while recovery remains")
	for i in 6:
		check(m.states[i] == Crowd.FREE, "freed people stay free after spam")

	# Capped crowd: stepping a full street never exceeds LIMIT or breaks arrays.
	m.reset(9)
	m.populate()
	while m.positions.size() < Crowd.LIMIT:
		m.add_npc(Vector2(140.0 + float(m.positions.size() % 23) * 20.0, 200.0 + float(m.positions.size() / 23) * 20.0))
	for i in 600:
		m.step(DT, scripted_direction(i))
		if i % 150 == 149:
			m.release()
	check(m.positions.size() == Crowd.LIMIT and invariants_hold(m), "capped crowd stays within limits")

	# Ten minutes of simulated play per release variant: ten back-to-back
	# sessions plus overrun steps.
	for rule in [Crowd.RULE_MANUAL, Crowd.RULE_ZONES, Crowd.RULE_AUTO]:
		var ok := true
		for session in 10:
			play_session(m, 100 + session, 180 + session * 37, rule)
			ok = ok and invariants_hold(m)
			for i in 60:
				m.step(DT, Vector2.RIGHT)
			ok = ok and m.elapsed == Crowd.RUN_SECONDS and invariants_hold(m)
		check(ok, "ten simulated minutes stay within bounds (rule %d)" % rule)
		check(m.release_rule != Crowd.RULE_AUTO or m.peels >= m.releases, "auto peels never fewer than episodes")

	# Overload never touches people already freed.
	m.reset(11)
	m.add_npc(m.player)
	m.add_npc(m.player + Vector2(4, 0))
	for i in 45:
		m.step(DT, Vector2.ZERO)
	m.release()
	var free_before := m.freed
	m.recovery = 0.0
	m.add_npc(m.player)
	for i in 45:
		m.step(DT, Vector2.ZERO)
	m.pressure = 99.999
	m.step(DT, Vector2.ZERO)
	check(m.overloads == 1 and m.freed == free_before and invariants_hold(m), "overload never unfrees anyone")

	# D004 (founder, 2026-11-30): when the walk ends, everyone still following
	# goes their own way and is counted, but it is not a Let go.
	for ending in ["timeout", "end walk"]:
		m.reset(13)
		for i in 4:
			m.add_npc(m.player + Vector2(i * 3, 0))
		for i in 45:
			m.step(DT, Vector2.ZERO)
		var still := m.followers
		var releases_before := m.releases
		if ending == "timeout":
			m.elapsed = Crowd.RUN_SECONDS - DT * 0.5
			m.step(DT, Vector2.ZERO)
		else:
			m.finish_walk()
		check(m.finished() and still > 0 and m.followers == 0 and m.freed == still and m.freed_at_end == still,
			"%s frees and counts everyone still following" % ending)
		check(m.releases == releases_before and m.ended_early == (ending == "end walk") and invariants_hold(m),
			"%s is not counted as a Let go" % ending)
		m.finish_walk()
		m.step(DT, Vector2.ZERO)
		check(m.freed == still and m.freed_at_end == still and m.ended_early == (ending == "end walk"),
			"%s: ending again frees no one twice" % ending)
	m.reset(14)
	m.finish_walk()
	check(m.freed == 0 and m.freed_at_end == 0, "ending with no followers frees no one")

func touch(pos: Vector2, pressed: bool, index: int = 0) -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.position = pos
	ev.pressed = pressed
	ev.index = index
	return ev

func click(pos: Vector2, pressed: bool) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.position = pos
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	return ev

func scene_checks() -> void:
	var game = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	await process_frame
	game.set_physics_process(false)

	# UI touches (HUD, pause, Let go, prompt) never start a walk or move the walker.
	for pos in [Vector2(360, 60), Vector2(600, 60), Vector2(360, 1120), Vector2(360, 1210)]:
		game._unhandled_input(touch(pos, true))
		game._unhandled_input(click(pos, true))
		check(not game.holding and game.touch_index == -1 and not game.started, "UI touch ignored at %s" % pos)
	var start: Vector2 = game.model.player
	for i in 30:
		game._physics_process(DT)
	check(game.model.player == start and game.model.elapsed == 0.0, "UI touches do not move the walker or start the clock")

	# Street touch walks; releasing anywhere, even off-screen, stops it.
	game._unhandled_input(touch(Vector2(360, 300), true, 3))
	check(game.holding and game.touch_index == 3 and game.started, "street touch starts walking")
	game._input(touch(Vector2(-40, 1400), false, 2))
	check(game.holding, "another finger's release is ignored")
	game._input(touch(Vector2(-40, 1400), false, 3))
	check(not game.holding and game.touch_index == -1, "touch released outside the street clears drag")
	game._unhandled_input(click(Vector2(360, 300), true))
	check(game.holding, "mouse press on street walks")
	game._input(click(Vector2(900, -50), false))
	check(not game.holding, "mouse released outside the window clears drag")
	var stopped: Vector2 = game.model.player
	game.model.positions.clear()
	game.model.states.clear()
	for i in 10:
		game._physics_process(DT)
	check(game.model.player == stopped, "walker stays put after release")

	# A second finger cannot steal the drag.
	game._unhandled_input(touch(Vector2(360, 300), true, 0))
	game._unhandled_input(touch(Vector2(360, 1000), true, 1))
	check(game.touch_index == 0, "second finger does not steal the walk")
	game._input(touch(Vector2(360, 300), false, 0))

	# Focus loss cancels input and pauses a running walk.
	game._unhandled_input(touch(Vector2(360, 300), true, 0))
	check(game.holding, "holding before focus loss")
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(not game.holding and game.touch_index == -1 and game.paused, "focus loss cancels input and pauses")
	var frozen: float = game.model.elapsed
	game._physics_process(1.0)
	check(game.model.elapsed == frozen, "clock frozen after focus loss")
	game._unhandled_input(touch(Vector2(360, 300), true, 0))
	check(not game.holding, "paused street ignores touches")

	# The recap never shows a follower count on the disabled Let go button.
	game.restart()
	game.begin_walk()
	game.model.add_npc(game.model.player)
	for i in 45:
		game._physics_process(DT)
	check(game.model.followers > 0 and game.release_button.text.contains("·"), "count shown while walking")
	var walking_with: int = game.model.followers
	game.finish_walk()
	check(game.release_button.disabled and game.release_button.text == "Let go", "recap button has no stale count")
	check(game.model.followers == 0 and game.model.freed == walking_with
		and game.modal_body.text.begins_with("%d people" % walking_with), "recap counts people freed at the end")
	game.queue_free()
	await process_frame

func run_checks() -> void:
	model_checks()
	await scene_checks()
	print("UNFOLLOW edge-case failures: ", failures)
	quit(1 if failures else 0)
