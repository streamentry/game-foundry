extends SceneTree
const Crowd = preload("res://crowd.gd")
const Playtest = preload("res://playtest.gd")
const DT := 1.0 / 60.0
var failures := 0
func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)
func group(n: int, site: int) -> Crowd:
	var m := Crowd.new()
	m.release_rule = Crowd.RULE_ROUTES
	m.reset(42)
	m.player = Crowd.ROUTE_POINTS[site]
	for i in n:
		m.add_npc(m.player)
		m.states[i] = Crowd.FOLLOW
	m.followers = n
	return m
func _initialize() -> void:
	call_deferred("run_checks")
func run_checks() -> void:
	var m := group(3, 0)
	check(not m.can_release() and m.release() == 0, "minimum group enforced")
	m = group(24, 0)
	m.pressure = 60.0
	m.player = Crowd.START
	check(m.release() == 0, "no release outside a site")
	m.player = Crowd.ROUTE_POINTS[0]
	check(m.release() == 10 and m.followers == 14 and m.delivered == 10, "partial release honors capacity")
	check(is_equal_approx(m.pressure, 35.0), "partial release reduces pressure proportionally")
	check(m.sites_completed() == 1 and m.last_site == 0, "site completed once")
	for i in 10:
		check(m.states[i] == Crowd.FREE and m.homes[i] == 0, "released people go to selected site")
	m.recovery = 0.0
	check(m.release() == 0, "completed site cannot be farmed")
	m.player = Crowd.ROUTE_POINTS[1]
	check(m.release() == 14 and m.followers == 0 and m.delivered == 24, "next site accepts remaining group")
	m.finish_walk()
	check(m.delivered == 24 and m.freed == 24, "ending does not inflate deliveries")
	m = group(24, 3)
	m.finish_walk()
	check(m.delivered == 0 and m.freed_at_end == 24, "ending frees people without site credit")
	for i in Crowd.ROUTE_POINTS.size():
		m = group(Crowd.ROUTE_MIN[i], i)
		check(m.can_release(), "each site reachable with threshold")
		check(m.player.clamp(Crowd.MIN_POS, Crowd.MAX_POS) == m.player, "site inside walkable bounds")
	var safe := group(10, 0)
	var risky := group(10, 0)
	risky.player = risky.route_hazards[0]
	safe.step(DT, Vector2.ZERO)
	risky.step(DT, Vector2.ZERO)
	check(risky.pressure > safe.pressure and risky.hazard_seconds > 0.0, "risk zone increases attention")
	var copy := group(10, 0)
	check(copy.route_hazards == safe.route_hazards, "seeded hazards deterministic")
	m.reset(99)
	check(m.delivered == 0 and m.sites_completed() == 0 and m.last_site == -1, "restart resets sites")
	var p := Playtest.new()
	p.configure({"variant": "D"})
	check(p.release_rule() == Crowd.RULE_ROUTES, "D selectable")
	var game = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	await process_frame
	game.set_physics_process(false)
	game.model.release_rule = Crowd.RULE_ROUTES
	game.restart()
	game.begin_walk()
	game.model.player = Crowd.ROUTE_POINTS[0]
	for i in 10:
		game.model.add_npc(game.model.player)
		game.model.states[game.model.states.size() - 1] = Crowd.FOLLOW
	game.model.followers = 10
	game.update_ui()
	game.sync_view()
	check(not game.release_button.disabled and game.street.zone_fields[0].visible, "route UI enables eligible release")
	game.release_group()
	check(game.model.delivered == 10 and game.wave_time > 0.0, "route release triggers existing audiovisual feedback")
	game.queue_free()
	await process_frame
	print("UNFOLLOW route failures: ", failures)
	quit(1 if failures else 0)
