extends SceneTree
## Skyline thumbnails: the pure height rules for every board, and a thumbnail that draws
## without errors and never takes taps away from its tile.
const SkylineThumb = preload("res://scripts/skyline_thumb.gd")
const Factory = preload("res://scripts/level_factory.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var fixture: Array = [3, 1, 2, 4, 4, 3, 1, 2, 2, 4, 3, 1, 1, 2, 4, 3]
	expect(SkylineThumb.bar_heights(fixture) == fixture, "a known fixture keeps its heights")
	expect(SkylineThumb.bar_heights([0, 9, -2, 4]) == [0, 4, 0, 4], "heights clamp to 0..4")
	for i in range(Factory.COUNT):
		var bars: Array = SkylineThumb.bar_heights(Factory.reference_solution(i))
		var inside := bars.size() == 16
		for value in bars:
			inside = inside and int(value) >= 1 and int(value) <= 4
		expect(inside, "board %d thumbnail heights are 16 values in 1..4" % i)

	var thumb = SkylineThumb.new()
	thumb.size = Vector2(56, 56)
	thumb.set_board(fixture)
	root.add_child(thumb)
	await process_frame
	expect(thumb.heights == fixture, "the drawn thumbnail keeps the solved heights")
	thumb.queue_free()

	var button := Button.new()
	button.size = Vector2(64, 96)
	root.add_child(button)
	var attached: Control = SkylineThumb.attach(button, fixture)
	await process_frame
	expect(attached.mouse_filter == Control.MOUSE_FILTER_IGNORE, "a thumbnail ignores the mouse")
	expect(attached.get_parent() == button, "the thumbnail sits inside its tile")
	expect(attached.heights == fixture, "the attached thumbnail carries the solved heights")
	button.queue_free()
	await process_frame

	print("skyline thumb checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
