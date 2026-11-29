extends RefCounted
const SEEK := 0
const FOLLOW := 1
const FREE := 2
const LIMIT := 1000
var positions: PackedVector2Array = []
var states: PackedInt32Array = []
var exposure: PackedFloat32Array = []
var player := Vector2(360, 480)
var followers := 0
var freed := 0
var pressure := 0.0
var rng := RandomNumberGenerator.new()
var spawn_clock := 0.0

func reset(seed_value: int = 42) -> void:
	positions.clear()
	states.clear()
	exposure.clear()
	player = Vector2(360, 480)
	followers = 0
	freed = 0
	pressure = 0.0
	spawn_clock = 0.0
	rng.seed = seed_value

func add_npc(pos: Vector2) -> void:
	if positions.size() >= LIMIT:
		return
	positions.append(pos)
	states.append(SEEK)
	exposure.append(0.0)

func radius() -> float:
	return minf(160.0, 55.0 + sqrt(float(followers)) * 8.0)

func release() -> void:
	for i in states.size():
		if states[i] == FOLLOW:
			states[i] = FREE
			freed += 1
	followers = 0
	pressure = 0.0

func step(dt: float, direction: Vector2) -> void:
	player += direction.limit_length() * 185.0 * dt
	player = player.clamp(Vector2(24, 120), Vector2(696, 900))
	var quiet := radius()
	for i in positions.size():
		var offset := player - positions[i]
		var dist := offset.length()
		match states[i]:
			SEEK:
				positions[i] += offset.normalized() * minf(dist, 58.0 * dt)
				if dist <= quiet:
					exposure[i] += dt
					if exposure[i] >= 0.6:
						states[i] = FOLLOW
						followers += 1
				else:
					exposure[i] = maxf(0.0, exposure[i] - dt)
			FOLLOW:
				var angle := float(i) * 2.399963
				var target := player + Vector2.from_angle(angle) * (20.0 + sqrt(float(i % 100)) * 5.0)
				positions[i] = positions[i].move_toward(target, 150.0 * dt)
			FREE:
				var away := -offset.normalized()
				if away == Vector2.ZERO:
					away = Vector2.RIGHT
				positions[i] += away * 95.0 * dt
	pressure = minf(100.0, pressure + float(followers) * 0.08 * dt)
	spawn_clock += dt
	var interval := lerpf(0.65, 0.12, pressure / 100.0)
	if spawn_clock >= interval:
		spawn_clock -= interval
		add_npc(Vector2(rng.randf_range(20, 700), 110.0 if rng.randf() < 0.5 else 930.0))
