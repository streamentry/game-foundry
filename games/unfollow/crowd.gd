extends RefCounted
## The entire walk simulation is independent of the scene, input and audio.
const SEEK := 0
const FOLLOW := 1
const FREE := 2
const LIMIT := 1000
const START := Vector2(360, 660)
const MIN_POS := Vector2(120, 190)
const MAX_POS := Vector2(600, 1090)
const RUN_SECONDS := 60.0
const CONVERSION_SECONDS := 0.6
const RELEASE_RECOVERY := 2.0
# Attention tiers shown by shape as well as colour (never colour-only).
const ELEVATED_PRESSURE := 40.0
const HIGH_PRESSURE := 72.0
# Release rules compared in the M1 playtest (MECHANICS.md variants A/B/C).
# A is the default; B and C are facilitator-only and never shown in player UI.
const RULE_MANUAL := 0
const RULE_ZONES := 1
const RULE_AUTO := 2
const RULE_ROUTES := 3
# D: four finite, visibly marked community destinations. Min = people needed;
# cap = maximum group that can be received in a single successful visit.
const ROUTE_RADIUS := 75.0
const ROUTE_POINTS: Array[Vector2] = [Vector2(170, 430), Vector2(550, 410), Vector2(170, 880), Vector2(550, 910)]
const ROUTE_MIN: Array[int] = [4, 10, 16, 24]
const ROUTE_CAP: Array[int] = [10, 20, 32, 48]
const HAZARD_BASE: Array[Vector2] = [Vector2(430, 510), Vector2(465, 790), Vector2(300, 900)]
const HAZARD_RADIUS: Array[float] = [92.0, 100.0, 80.0]
const HAZARD_GAIN: Array[float] = [4.0, 6.0, 3.0]
const ZONE_RADIUS := 170.0
const AUTO_START_PRESSURE := 45.0
const AUTO_INTERVAL := 0.45
const DESTINATIONS: Array[Vector2] = [
	Vector2(83, 410), Vector2(637, 390),
	Vector2(82, 885), Vector2(638, 910)
]
var positions := PackedVector2Array()
var states := PackedInt32Array()
var exposure := PackedFloat32Array()
var destinations := PackedVector2Array()
var cooldowns := PackedFloat32Array()
var player := START
var followers := 0
var freed := 0
var conversions := 0
var releases := 0
var overloads := 0
var pressure := 0.0
var elapsed := 0.0
var spawn_clock := 0.0
var rng := RandomNumberGenerator.new()
var gentle := false
var recovery := 0.0
var ended_early := false
var homes := PackedInt32Array()
var arrived := PackedInt32Array([0, 0, 0, 0])
var settled := PackedByteArray()
var release_rule := RULE_MANUAL
var auto_clock := 0.0
# Variant C: people who drifted off one by one, and whether a drift-off
# episode is running (one episode counts as one release, like a Let go).
var peels := 0
var auto_episode := false
# People still following when the walk ended; they are freed then (D004).
var freed_at_end := 0
var site_delivered := PackedInt32Array([0, 0, 0, 0])
var route_hazards := PackedVector2Array()
var delivered := 0
var last_site := -1
var peak_followers := 0
var hazard_seconds := 0.0

static func attention_tier(value: float) -> int:
	if value >= HIGH_PRESSURE:
		return 2
	if value >= ELEVATED_PRESSURE:
		return 1
	return 0

func reset(seed_value: int = 42) -> void:
	positions.clear()
	states.clear()
	exposure.clear()
	destinations.clear()
	cooldowns.clear()
	homes.clear()
	settled.clear()
	arrived = PackedInt32Array([0, 0, 0, 0])
	recovery = 0.0
	auto_clock = 0.0
	peels = 0
	auto_episode = false
	freed_at_end = 0
	ended_early = false
	player = START
	followers = 0
	freed = 0
	conversions = 0
	releases = 0
	overloads = 0
	pressure = 0.0
	elapsed = 0.0
	spawn_clock = 0.0
	rng.seed = seed_value
	site_delivered = PackedInt32Array([0, 0, 0, 0])
	delivered = 0
	last_site = -1
	peak_followers = 0
	hazard_seconds = 0.0
	# Separate RNG keeps old A/B/C street seeds and spawn streams unchanged.
	var route_rng := RandomNumberGenerator.new()
	route_rng.seed = seed_value + 901
	route_hazards.clear()
	for point in HAZARD_BASE:
		route_hazards.append(point + Vector2(0, route_rng.randf_range(-18.0, 18.0)))

func populate() -> void:
	# A readable first conversion, then several groups on the street.
	add_npc(START + Vector2(0, -85))
	for i in 30:
		var x := rng.randf_range(140.0, 580.0)
		var y := rng.randf_range(210.0, 1060.0)
		if absf(y - START.y) < 160.0:
			y = 280.0 if y < START.y else 1010.0
		add_npc(Vector2(x, y))

func add_npc(pos: Vector2) -> void:
	if positions.size() >= LIMIT:
		return
	positions.append(pos)
	states.append(SEEK)
	exposure.append(0.0)
	destinations.append(Vector2.ZERO)
	cooldowns.append(0.0)
	homes.append(-1)
	settled.append(0)

func radius() -> float:
	return minf(164.0, 58.0 + sqrt(float(followers)) * 9.0) * lerpf(1.0, 0.45, recovery / RELEASE_RECOVERY)

func finished() -> bool:
	return ended_early or elapsed >= RUN_SECONDS

func finish_walk() -> void:
	if finished():
		return
	ended_early = true
	_let_go_at_end()

func _let_go_at_end() -> void:
	# D004 (founder, 2026-11-30): when the walk ends, everyone still following
	# goes their own way and is counted. It is not a Let go, so releases is unchanged.
	for i in states.size():
		if states[i] == FOLLOW:
			_free(i)
			freed_at_end += 1
	followers = 0
	pressure = 0.0

func speed() -> float:
	# A large crowd is leverage but makes walking harder.
	return (145.0 if gentle else 195.0) * lerpf(1.0, 0.48, pressure / 100.0)

func sites_completed() -> int:
	var count := 0
	for n in site_delivered:
		if n > 0:
			count += 1
	return count

func route_site() -> int:
	for i in ROUTE_POINTS.size():
		if player.distance_to(ROUTE_POINTS[i]) <= ROUTE_RADIUS:
			return i
	return -1

func route_release_count(site: int) -> int:
	if site < 0 or site >= ROUTE_POINTS.size():
		return 0
	if site_delivered[site] > 0 or followers < ROUTE_MIN[site]:
		return 0
	return mini(followers, ROUTE_CAP[site])

func hazard_gain_at(point: Vector2) -> float:
	var gain := 0.0
	for i in route_hazards.size():
		if point.distance_to(route_hazards[i]) <= HAZARD_RADIUS[i]:
			gain += HAZARD_GAIN[i]
	return gain

func in_zone() -> bool:
	if release_rule == RULE_ROUTES:
		return route_site() >= 0
	for place in DESTINATIONS:
		if player.distance_to(place) <= ZONE_RADIUS:
			return true
	return false

func can_release() -> bool:
	if followers == 0 or finished() or recovery > 0.0 or release_rule == RULE_AUTO:
		return false
	if release_rule == RULE_ROUTES:
		return route_release_count(route_site()) > 0
	return release_rule != RULE_ZONES or in_zone()

func _free(i: int, site: int = -1) -> void:
	states[i] = FREE
	freed += 1
	# Each person walks to a nearby ordinary place, rather than orbiting us.
	var side := 0 if positions[i].x < 360.0 else 1
	var section := 0 if positions[i].y < 640.0 else 2
	homes[i] = site if site >= 0 else side + section
	var anchor := DESTINATIONS[homes[i]]
	destinations[i] = anchor + Vector2(rng.randf_range(-20.0, 20.0), rng.randf_range(-55.0, 55.0))

func release() -> int:
	if not can_release():
		return 0
	var before := followers
	var site := route_site() if release_rule == RULE_ROUTES else -1
	var count := route_release_count(site) if release_rule == RULE_ROUTES else followers
	var remaining := count
	for i in states.size():
		if remaining <= 0:
			break
		if states[i] == FOLLOW:
			_free(i, site)
			remaining -= 1
	followers -= count
	releases += 1
	recovery = RELEASE_RECOVERY
	pressure *= float(followers) / float(before)
	if site >= 0:
		site_delivered[site] = count
		delivered += count
		last_site = site
	return count

func _auto_release(dt: float) -> void:
	# Variant C: once attention builds, people peel away one at a time.
	if followers == 0 or pressure < AUTO_START_PRESSURE:
		auto_clock = 0.0
		auto_episode = false
		return
	auto_clock += dt
	while auto_clock >= AUTO_INTERVAL and followers > 0:
		auto_clock -= AUTO_INTERVAL
		for i in states.size():
			if states[i] == FOLLOW:
				pressure -= pressure / float(followers)
				_free(i)
				followers -= 1
				peels += 1
				if not auto_episode:
					auto_episode = true
					releases += 1
				break

func _overload() -> void:
	# Noise interrupts the temporary group, never people already freed.
	for i in states.size():
		if states[i] == FOLLOW:
			states[i] = SEEK
			exposure[i] = 0.0
			cooldowns[i] = 1.8
	followers = 0
	pressure = 25.0
	overloads += 1

func step(dt: float, direction: Vector2) -> void:
	if finished() or dt <= 0.0:
		return
	dt = minf(dt, RUN_SECONDS - elapsed)
	elapsed += dt
	recovery = maxf(0.0, recovery - dt)
	player += direction.limit_length() * speed() * dt
	player = player.clamp(MIN_POS, MAX_POS)
	var quiet := radius()
	for i in positions.size():
		var offset := player - positions[i]
		var dist := offset.length()
		match states[i]:
			SEEK:
				if cooldowns[i] > 0.0:
					cooldowns[i] = maxf(0.0, cooldowns[i] - dt)
					var away := -offset.normalized()
					if away.is_zero_approx():
						away = Vector2.from_angle(float(i) * 2.399963)
					positions[i] = (positions[i] + away * 95.0 * dt).clamp(MIN_POS, MAX_POS)
					continue
				# Distant people mind their own business. Walking discovers new groups;
				# waiting in one place is not an unlimited conversion strategy.
				if dist > 285.0 + pressure * 2.0:
					var drift := Vector2(0.0, sin(elapsed * 0.5 + float(i)) * 10.0)
					positions[i] = (positions[i] + drift * dt).clamp(MIN_POS, MAX_POS)
					exposure[i] = maxf(0.0, exposure[i] - dt)
					continue
				var pursue_speed := (43.0 if gentle else 58.0) + float(i % 4) * 6.0
				positions[i] += offset.normalized() * minf(dist, pursue_speed * dt)
				if recovery <= 0.0 and positions[i].distance_to(player) <= quiet:
					exposure[i] += dt
					if exposure[i] >= CONVERSION_SECONDS:
						states[i] = FOLLOW
						followers += 1
						conversions += 1
				else:
					exposure[i] = maxf(0.0, exposure[i] - dt)
			FOLLOW:
				var angle := float(i) * 2.399963
				var ring := 20.0 + sqrt(float(i % 120)) * 6.5
				var target := (player + Vector2.from_angle(angle) * ring).clamp(MIN_POS, MAX_POS)
				positions[i] = positions[i].move_toward(target, 155.0 * dt)
			FREE:
				if settled[i] == 0:
					positions[i] = positions[i].move_toward(destinations[i], 105.0 * dt)
					if positions[i].distance_squared_to(destinations[i]) < 0.01:
						positions[i] = destinations[i]
						settled[i] = 1
						arrived[homes[i]] += 1
	peak_followers = maxi(peak_followers, followers)
	if release_rule == RULE_AUTO:
		_auto_release(dt)
	# The warning is long enough for a deliberate release, even at high density.
	if followers > 0:
		var gain := minf(9.0, float(followers) * 0.30)
		if release_rule == RULE_ROUTES:
			var extra := hazard_gain_at(player)
			if extra > 0.0:
				hazard_seconds += dt
			gain += extra
		pressure = minf(100.0, pressure + gain * dt * (0.65 if gentle else 1.0))
	else:
		pressure = maxf(0.0, pressure - 6.0 * dt)
	if pressure >= 100.0:
		_overload()
	spawn_clock += dt
	var interval := lerpf(0.50, 0.15, pressure / 100.0)
	while spawn_clock >= interval:
		spawn_clock -= interval
		add_npc(Vector2(rng.randf_range(140.0, 580.0), 190.0 if rng.randf() < 0.5 else 1090.0))
	if finished():
		_let_go_at_end()
