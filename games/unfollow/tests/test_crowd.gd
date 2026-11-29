extends SceneTree
const Crowd = preload("res://crowd.gd")
var failures := 0
func check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error(label)

func _initialize() -> void:
	var m := Crowd.new()
	m.reset(7)
	m.add_npc(m.player)
	for i in 40:
		m.step(1.0 / 60.0, Vector2.ZERO)
	check(m.states[0] == Crowd.FOLLOW, "sustained proximity converts")
	check(m.followers >= 1 and m.radius() > 55.0, "followers expand radius")
	var before: int = m.followers
	m.release()
	check(m.freed == before and m.followers == 0 and m.pressure == 0.0, "release resets pressure and counts")
	for i in 120:
		m.step(1.0 / 60.0, Vector2.ZERO)
	check(m.states[0] == Crowd.FREE, "freed never rejoin")
	var count: int = m.freed
	m.release()
	check(m.freed >= count, "released count monotonic")
	m.reset(7)
	for i in 1100:
		m.add_npc(Vector2.ZERO)
	check(m.positions.size() == Crowd.LIMIT, "crowd cap")
	check(m.positions.size() == m.states.size() and m.states.size() == m.exposure.size(), "parallel arrays aligned")
	var a := Crowd.new()
	var b := Crowd.new()
	a.reset(42)
	b.reset(42)
	for i in 180:
		a.step(1.0 / 60.0, Vector2.RIGHT)
		b.step(1.0 / 60.0, Vector2.RIGHT)
	check(a.positions == b.positions and a.states == b.states, "seeded replay deterministic")
	quit(1 if failures else 0)
