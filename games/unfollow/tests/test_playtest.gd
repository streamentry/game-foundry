extends SceneTree
## M1 kit: release variants A/B/C share seeds and keep the core invariants;
## the event log is opt-in, local, ordered and never uses the network.
const Crowd = preload("res://crowd.gd")
const Playtest = preload("res://playtest.gd")
const DT := 1.0 / 60.0
var failures := 0

func check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error(label)

func _initialize() -> void:
	call_deferred("run_checks")

func gathered(rule: int, at: Vector2) -> Crowd:
	var m := Crowd.new()
	m.reset(7)
	m.release_rule = rule
	m.player = at
	for i in 5:
		m.add_npc(at + Vector2(i * 3, 0))
	for i in 45:
		m.step(DT, Vector2.ZERO)
	return m

func variant_checks() -> void:
	# Equal seeds give identical streets under every rule.
	var streets := []
	for rule in [Crowd.RULE_MANUAL, Crowd.RULE_ZONES, Crowd.RULE_AUTO]:
		var m := Crowd.new()
		m.reset(42)
		m.release_rule = rule
		m.populate()
		streets.append(m.positions)
	check(streets[0] == streets[1] and streets[1] == streets[2], "variants share the seeded street")

	# B: no release in the middle of the street, release inside a gathering place.
	var middle := gathered(Crowd.RULE_ZONES, Crowd.START)
	check(middle.followers > 0 and not middle.in_zone(), "B: start is outside every zone")
	check(not middle.can_release() and middle.release() == 0 and middle.freed == 0, "B: no release outside a zone")
	var zone := gathered(Crowd.RULE_ZONES, Vector2(150, 430))
	check(zone.in_zone() and zone.can_release(), "B: zone allows release")
	var group := zone.followers
	check(zone.release() == group and zone.freed == group, "B: release frees the whole group")
	var reachable := false
	for place in Crowd.DESTINATIONS:
		var nearest: Vector2 = place.clamp(Crowd.MIN_POS, Crowd.MAX_POS)
		reachable = reachable or nearest.distance_to(place) < Crowd.ZONE_RADIUS * 0.5
	check(reachable, "B: zones reachable by the walker")

	# C: manual release refused; people leave one by one once attention builds.
	var auto := gathered(Crowd.RULE_AUTO, Crowd.START)
	check(not auto.can_release() and auto.release() == 0, "C: no manual release")
	auto.pressure = 60.0
	var before := auto.followers
	for i in 30:
		auto.step(DT, Vector2.ZERO)
	check(auto.freed > 0 and auto.freed < before + auto.conversions, "C: gradual release under attention")
	check(auto.freed <= auto.releases and auto.followers + auto.freed <= auto.conversions, "C: counts stay consistent")
	var free_now := auto.freed
	for i in 600:
		auto.step(DT, Vector2.ZERO)
	var free_states := 0
	for s in auto.states:
		free_states += 1 if s == Crowd.FREE else 0
	check(free_states == auto.freed and auto.freed >= free_now, "C: freed people never rejoin")
	var calm := gathered(Crowd.RULE_AUTO, Crowd.START)
	calm.pressure = 0.0
	calm.step(DT, Vector2.ZERO)
	check(calm.freed == 0, "C: nobody leaves while attention is low")

func settings_checks() -> void:
	var p := Playtest.new()
	p.configure({})
	check(p.variant == "A" and not p.logging and p.age_band == "unrecorded", "defaults: variant A, logging off")
	p.configure({"variant": "c", "log": "1", "age": "50-64"})
	check(p.variant == "C" and p.release_rule() == Crowd.RULE_AUTO and p.logging and p.age_band == "50-64", "facilitator settings apply")
	p.configure({"variant": "Z", "age": "47"})
	check(p.variant == "A" and p.age_band == "unrecorded", "invalid settings fall back safely")
	p.record("session_started", 1, 0.0)
	check(p.events.is_empty(), "nothing logged unless opted in")
	for path in ["res://playtest.gd", "res://main.gd", "res://crowd.gd"]:
		var source := FileAccess.get_file_as_string(path)
		for banned in ["HTTPRequest", "HTTPClient", "StreamPeer", "PacketPeer", "WebSocket", "fetch("]:
			check(not source.contains(banned), "%s has no network call (%s)" % [path, banned])

func log_checks() -> void:
	var game = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	await process_frame
	game.set_physics_process(false)
	var path := "user://test_unfollow_events.jsonl"
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	game.playtest.configure({"log": "1", "variant": "A", "age": "65+"})
	game.playtest.log_path = path
	game.begin_walk()
	game.model.add_npc(game.model.player)
	for i in 45:
		game._physics_process(DT)
	game.release_group()
	game.finish_walk()
	game.restart()
	var names: Array[String] = []
	for e in game.playtest.events:
		names.append(e.event)
	check(names == ["session_started", "first_conversion", "first_release", "run_ended", "replay_requested"], "event order: %s" % [names])
	var ended: Dictionary = game.playtest.events[3]
	check(ended.freed == 1 and ended.ended_early and ended.seed == 42 and ended.age_band == "65+" and ended.build == Playtest.BUILD, "run_ended carries outcome, seed, build and band")
	check(game.playtest.events[4].after_end, "replay after the recap is marked")
	var lines := FileAccess.get_file_as_string(path).strip_edges().split("\n")
	check(lines.size() == 5 and JSON.parse_string(lines[0]).event == "session_started", "events written to the local file")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	game.queue_free()
	await process_frame

func run_checks() -> void:
	variant_checks()
	settings_checks()
	await log_checks()
	print("UNFOLLOW playtest-kit failures: ", failures)
	quit(1 if failures else 0)
