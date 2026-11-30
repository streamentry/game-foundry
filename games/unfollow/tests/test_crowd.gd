extends SceneTree
const Crowd = preload("res://crowd.gd")
const DT := 1.0 / 60.0
var failures := 0

func check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error(label)

func tick(m: Crowd, steps: int, dir: Vector2 = Vector2.ZERO) -> void:
	for i in steps:
		m.step(DT, dir)

func _initialize() -> void:
	var m := Crowd.new()
	m.reset(7)
	m.add_npc(m.player)
	tick(m, 20)
	check(m.states[0] == Crowd.SEEK, "not instant conversion")
	tick(m, 20)
	check(m.states[0] == Crowd.FOLLOW, "sustained proximity converts")
	check(m.followers >= 1 and m.radius() > 58.0, "followers expand radius")
	var before: int = m.followers
	check(m.release() == before, "release returns converted group count")
	check(m.freed == before and m.followers == 0 and m.pressure == 0.0, "release clears group and pressure")
	check(m.destinations[0] != Vector2.ZERO, "independent destination")
	check(m.release() == 0 and m.releases == 1, "empty release idempotent")
	check(m.recovery > 0.0 and m.radius() < 58.0, "release briefly contracts quiet field")
	m.add_npc(m.player)
	var new_index: int = m.positions.size() - 1
	tick(m, 60)
	check(m.states[new_index] == Crowd.SEEK, "no immediate reconversion during recovery")
	tick(m, 120)
	check(m.states[0] == Crowd.FREE, "released people never rejoin")
	var destination: Vector2 = m.destinations[0]
	tick(m, 240)
	check(m.positions[0].distance_to(destination) < 0.1, "person reaches destination")
	check(m.arrived[m.homes[0]] == 1 and m.settled[0] == 1, "community arrival counted exactly once")
	var visits: int = m.arrived[m.homes[0]]
	tick(m, 30)
	check(m.arrived[m.homes[0]] == visits, "settled people never add duplicate arrivals")
	m.reset(7)
	m.add_npc(Vector2(150, 190))
	tick(m, 90)
	check(m.states[0] == Crowd.SEEK, "remote crowd requires discovery")
	m.reset(7)
	m.add_npc(m.player)
	tick(m, 40)
	m.pressure = 99.999
	var slow: float = m.speed()
	m.pressure = 0.0
	check(m.speed() > slow, "attention slows walking")
	m.pressure = 99.999
	m.step(DT, Vector2.ZERO)
	check(m.overloads == 1 and m.followers == 0 and m.freed == 0, "overload scatters without freeing")
	check(m.states[0] == Crowd.SEEK and m.cooldowns[0] > 0.0, "overload has recovery")
	tick(m, 10)
	check(m.states[0] == Crowd.SEEK, "no immediate reconversion")
	m.reset(7)
	tick(m, 600, Vector2(1, 1))
	check(m.player == Crowd.MAX_POS, "movement clamped")
	m.reset(7)
	for i in 1100:
		m.add_npc(Vector2.ZERO)
	check(m.positions.size() == Crowd.LIMIT, "crowd cap")
	check(m.positions.size() == m.states.size() and m.states.size() == m.exposure.size() and m.exposure.size() == m.destinations.size() and m.destinations.size() == m.cooldowns.size(), "parallel arrays aligned")
	var a := Crowd.new()
	var b := Crowd.new()
	a.reset(42)
	b.reset(42)
	a.populate()
	b.populate()
	tick(a, 180, Vector2.RIGHT)
	tick(b, 180, Vector2.RIGHT)
	check(a.positions == b.positions and a.states == b.states and a.pressure == b.pressure, "seeded replay deterministic")
	a.reset(8)
	a.elapsed = Crowd.RUN_SECONDS - DT * 0.5
	a.step(DT, Vector2.RIGHT)
	check(a.finished(), "run clock stops")
	var end_pos: Vector2 = a.player
	a.step(DT, Vector2.LEFT)
	check(a.player == end_pos and a.release() == 0, "finished run is immutable")
	a.reset(8)
	a.populate()
	a.finish_walk()
	var stopped: Vector2 = a.player
	a.step(DT, Vector2.RIGHT)
	check(a.finished() and a.player == stopped and a.elapsed == 0.0, "voluntary ending freezes clock and movement")
	a.reset(8)
	check(not a.finished() and a.recovery == 0.0 and a.arrived == PackedInt32Array([0, 0, 0, 0]), "restart clears recovery and community state")
	print("UNFOLLOW model failures: ", failures)
	quit(1 if failures else 0)
