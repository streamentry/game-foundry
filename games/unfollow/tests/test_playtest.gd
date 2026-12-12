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
	TranslationServer.set_locale("en")  # tests assert English text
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
	for place in Crowd.DESTINATIONS:
		var walker := Crowd.new()
		walker.reset(3)
		walker.release_rule = Crowd.RULE_ZONES
		var frames := 0
		while not walker.in_zone() and frames < 900:
			walker.step(DT, (place - walker.player).normalized())
			frames += 1
		check(walker.in_zone() and walker.player.distance_to(place) <= Crowd.ZONE_RADIUS, "B: walker can reach zone at %s" % place)

	# C: manual release refused; people leave one by one once attention builds.
	var auto := gathered(Crowd.RULE_AUTO, Crowd.START)
	check(not auto.can_release() and auto.release() == 0, "C: no manual release")
	auto.pressure = 60.0
	var before := auto.followers
	for i in 30:
		auto.step(DT, Vector2.ZERO)
	# 30 frames = 0.5 s at a 0.45 s interval: exactly one person drifts off.
	check(before >= 2 and auto.freed == 1 and auto.peels == 1, "C: one person leaves per interval")
	check(auto.releases == 1, "C: one drift-off episode counts as one release")
	check(auto.followers + auto.freed <= auto.conversions, "C: counts stay consistent")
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
	check(ended.freed == 1 and ended.freed_at_end == 0 and ended.ended_early and ended.seed == 42 and ended.age_band == "65+" and ended.build == Playtest.BUILD, "run_ended carries outcome, seed, build and band")
	check(game.playtest.events[4].after_end, "replay after the recap is marked")
	var lines := FileAccess.get_file_as_string(path).strip_edges().split("\n")
	check(lines.size() == 5 and JSON.parse_string(lines[0]).event == "session_started", "events written to the local file")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	game.queue_free()
	await process_frame

func event_checks() -> void:
	# E2: drive the real scene through variant D and prove every documented event fires.
	var path := "user://test_events_e2.jsonl"
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var game = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	await process_frame
	game.set_physics_process(false)
	game.playtest.log_path = path
	game.playtest.logging = true
	game.playtest.variant = "D"
	game.restart()
	game.model.release_rule = Crowd.RULE_ROUTES
	game.begin_walk()
	# Stand on the first gathering place and let the crowd gather there.
	game.model.player = Crowd.ROUTE_POINTS[0]
	for i in Crowd.ROUTE_MIN[0] + 2:
		game.model.add_npc(game.model.player)
	var frames := 0
	while game.model.followers < Crowd.ROUTE_MIN[0] and frames < 600:
		game._physics_process(DT)
		game.model.player = Crowd.ROUTE_POINTS[0]
		frames += 1
	check(game.model.followers >= Crowd.ROUTE_MIN[0], "E2: crowd reached the first site minimum (followers %d)" % game.model.followers)
	game.release_group()
	game.finish_walk()
	game.restart()

	var seen := {}
	var missing_keys := []
	for row in game.playtest.events:
		seen[row.event] = true
		for key in ["event", "build", "variant", "age_band", "session", "seed", "elapsed", "unix_time"]:
			if not row.has(key):
				missing_keys.append("%s.%s" % [row.get("event"), key])
	var missing_events := []
	for name in Playtest.EVENTS:
		if not seen.has(name):
			missing_events.append(name)
	var extra_events := []
	for name in seen.keys():
		if not Playtest.EVENTS.has(name):
			extra_events.append(name)
	check(missing_events.is_empty() and extra_events.is_empty(), "E2: every documented event fires (missing %s, extra %s, fired %s)" % [missing_events, extra_events, seen.keys()])
	check(missing_keys.is_empty(), "E2: every row has the common fields (missing %s)" % [missing_keys])
	var lines := FileAccess.get_file_as_string(path).strip_edges().split("\n")
	check(lines.size() == game.playtest.events.size(), "E2: file holds one line per event (%d lines, %d events)" % [lines.size(), game.playtest.events.size()])

	var quiet := Playtest.new()
	quiet.configure({})
	quiet.record("session_started", 1, 0.0)
	check(quiet.events.is_empty(), "E2: logging off records nothing")

	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	game.queue_free()
	await process_frame

func run_checks() -> void:
	variant_checks()
	settings_checks()
	await log_checks()
	await event_checks()
	print("UNFOLLOW playtest-kit failures: ", failures)
	quit(1 if failures else 0)
