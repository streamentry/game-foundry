extends Node
## Frame-time probe for 100/300/1,000-person streets. Debug builds only, and
## only when UNFOLLOW_PERF is set (desktop: env var; iOS simulator:
## SIMCTL_CHILD_UNFOLLOW_PERF=1). Prints one PERF line per fixture and writes
## user://perf.csv. Numbers from a desktop or simulator are not device evidence.
const FIXTURES := [100, 300, 1000]
const WARMUP := 30
var game: Node
var frames := 300
var fixture := -1
var frame := 0
var last_usec := 0
var frame_ms := PackedFloat32Array()
var cpu_ms := PackedFloat32Array()
var start_n := 0
var rows: Array[String] = ["device,renderer,fixture,start_n,end_n,frames,frame_p50_ms,frame_p95_ms,sim_render_p50_ms,sim_render_p95_ms"]

func _ready() -> void:
	game = get_parent()
	game.playtest.logging = false
	var requested := OS.get_environment("UNFOLLOW_PERF_FRAMES")
	if requested.is_valid_int():
		frames = maxi(30, requested.to_int())
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	game.set_physics_process(false)
	next_fixture()

func next_fixture() -> void:
	fixture += 1
	if fixture >= FIXTURES.size():
		finish()
		return
	game.restart()
	game.model.reset(1000 + fixture)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77 + fixture
	for i in FIXTURES[fixture]:
		game.model.add_npc(Vector2(rng.randf_range(140.0, 580.0), rng.randf_range(200.0, 1080.0)))
	game.last_positions = game.model.positions.duplicate()
	game.begin_walk()
	start_n = game.model.positions.size()
	frame = 0
	frame_ms.clear()
	cpu_ms.clear()
	last_usec = Time.get_ticks_usec()

func _process(_delta: float) -> void:
	if fixture >= FIXTURES.size():
		return
	var now := Time.get_ticks_usec()
	var interval := float(now - last_usec) / 1000.0
	last_usec = now
	# Walk a slow loop so pursuit, conversion and walk cycles all run.
	var angle := float(frame) * 0.01
	game.holding = true
	game.target = Vector2(360, 640) + Vector2(cos(angle) * 180.0, sin(angle) * 300.0)
	if game.paused:
		game.paused = false
	var t0 := Time.get_ticks_usec()
	game._physics_process(1.0 / 60.0)
	var cost := float(Time.get_ticks_usec() - t0) / 1000.0
	if game.model.finished():
		game.model.elapsed = 0.0
	frame += 1
	if frame > WARMUP:
		frame_ms.append(interval)
		cpu_ms.append(cost)
	if frame >= WARMUP + frames:
		record()
		next_fixture()

func percentile(values: PackedFloat32Array, p: float) -> float:
	var sorted := values.duplicate()
	sorted.sort()
	return sorted[clampi(int(round(p * float(sorted.size() - 1))), 0, sorted.size() - 1)]

func record() -> void:
	var device := "%s %s" % [OS.get_name(), OS.get_model_name()]
	var renderer := RenderingServer.get_video_adapter_name()
	var line := "%s,%s,%d,%d,%d,%d,%.2f,%.2f,%.2f,%.2f" % [device, renderer, FIXTURES[fixture], start_n, game.model.positions.size(), frame_ms.size(), percentile(frame_ms, 0.5), percentile(frame_ms, 0.95), percentile(cpu_ms, 0.5), percentile(cpu_ms, 0.95)]
	rows.append(line)
	print("PERF ", line)
	save_rows()

func save_rows() -> void:
	# Written after every fixture so a slow or killed run keeps partial results.
	var file := FileAccess.open("user://perf.csv", FileAccess.WRITE)
	if file:
		file.store_string("\n".join(rows) + "\n")

func finish() -> void:
	save_rows()
	print("PERF_DONE ", ProjectSettings.globalize_path("user://perf.csv"))
	get_tree().quit()
