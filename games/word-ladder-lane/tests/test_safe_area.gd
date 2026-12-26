extends SceneTree
## Safe-area inset math for real iPhone geometry, and that the game screen and the sheets
## are wired to the helper.
const SafeArea = preload("res://scripts/safe_area.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _clean() -> void:
	for file in DirAccess.get_files_at("user://"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + file))


func near(a: float, b: float) -> bool:
	return absf(a - b) < 0.6


func _initialize() -> void:
	var watchdog := create_timer(55.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: safe area watchdog, the test did not finish")
		quit(1))
	_clean()
	# iPhone 17 Pro portrait: 1206x2622 px, safe area 62 pt top / 34 pt bottom at 3x.
	var scale := 1206.0 / 414.0
	var vis := Vector2(414.0, 2622.0 / scale)
	var i: Dictionary = SafeArea.compute(Rect2(0, 186, 1206, 2622 - 186 - 102), Vector2.ZERO, Vector2(scale, scale), vis)
	expect(near(i["top"], 63.85), "Dynamic Island top inset in canvas units, got %s" % i["top"])
	expect(near(i["bottom"], 35.01), "home indicator bottom inset, got %s" % i["bottom"])
	expect(near(i["left"], 0.0) and near(i["right"], 0.0), "no side insets in portrait")
	# iPhone SE: no safe-area insets.
	var se := 750.0 / 414.0
	var j: Dictionary = SafeArea.compute(Rect2(0, 0, 750, 1334), Vector2.ZERO, Vector2(se, se), Vector2(414, 1334 / se))
	expect(near(j["top"], 0.0) and near(j["bottom"], 0.0), "home-button phone has no insets")
	# Letterboxed canvas: bars already clear the notch, so no extra inset.
	var k: Dictionary = SafeArea.compute(Rect2(0, 100, 1000, 1800), Vector2(0, 150), Vector2(2, 2), Vector2(500, 850))
	expect(near(k["top"], 0.0) and near(k["bottom"], 0.0), "letterbox bars cover the unsafe area")
	# No platform safe area: zero insets.
	var z: Dictionary = SafeArea.compute(Rect2(), Vector2.ZERO, Vector2.ONE, Vector2(414, 896))
	expect(near(z["top"], 0.0), "empty safe rect yields zero")
	var main_src := FileAccess.get_file_as_string("res://scripts/main.gd")
	expect(main_src.contains("SafeArea.attach(game)"), "main.gd insets its game screen")
	var sheets_src := FileAccess.get_file_as_string("res://scripts/sheets.gd")
	expect(sheets_src.contains("SafeArea.attach(inside)"), "sheets.gd insets the help and menu sheets")
	_clean()
	print("safe area checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
