extends SceneTree

const Bridge = preload("res://review_bridge.gd")

var failures := 0
var invoke_calls := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		push_error("FAIL: " + label)
		failures += 1


func _mock_invoke() -> bool:
	invoke_calls += 1
	return true


func _initialize() -> void:
	var path := "user://test_foundry_review_bridge.json"
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

	var bridge := Bridge.new(path, _mock_invoke)
	check(bridge.load_state(), "fresh install load_state")
	check(not bridge.is_disabled(), "not disabled on fresh install")
	check(not bridge.maybe_request_review(1, true, 100), "never asks at launch")
	check(invoke_calls == 0, "zero native calls at launch")

	check(bridge.record_completion(1, 100), "day 1 completion")
	check(not bridge.maybe_request_review(1, true, 100), "day 1 not eligible")
	check(bridge.record_completion(2, 101), "day 2 completion")
	check(not bridge.maybe_request_review(1, true, 101), "day 2 not eligible")
	check(bridge.record_completion(3, 102), "day 3 completion")
	check(not bridge.maybe_request_review(1, true, 102, true), "child-directed suppressed")
	check(invoke_calls == 0, "still zero native calls after child suppression")

	check(bridge.record_completion(4, 103), "day 4 completion")
	check(bridge.maybe_request_review(1, true, 103), "eligible invokes native bridge")
	check(invoke_calls == 1, "exactly one native call")
	check(not bridge.maybe_request_review(1, true, 103), "never retries same pause")

	# Restart persistence check
	var restarted := Bridge.new(path, _mock_invoke)
	check(restarted.load_state(), "reloaded persisted state")
	check(restarted.record_completion(5, 222), "day 119 after attempt")
	check(not restarted.maybe_request_review(2, true, 222), "120-day cooldown holds across restart")
	check(restarted.record_completion(6, 223), "day 120 after attempt")
	check(not restarted.maybe_request_review(1, true, 223), "same release blocked")
	check(restarted.record_completion(7, 224), "later session day 121")
	check(restarted.maybe_request_review(2, true, 224), "new release after 120 days succeeds")
	check(invoke_calls == 2, "second native call after cooldown + version bump")

	# Rounds count themselves, across a restart
	var again := Bridge.new(path, _mock_invoke)
	check(again.load_state(), "reloaded before counting")
	check(again.record_round(225), "a round counts itself")
	check(again.record_round(225), "a second round on the same day counts")
	check(not Bridge.new(path + ".none").maybe_request_review(9, true, 225), "no store channel, no request")

	# Without the store library the attempt must not be spent
	check(not Bridge.AndroidReview.supported(), "not supported off Android")
	var source := FileAccess.get_file_as_string("res://review_android.gd")
	check(source.get_slice("static func supported()", 1).get_slice("static func request_review()", 0).contains("wrap(FACTORY) != null"), "support requires Google's library, not only the engine")

	# Corrupt file disables safely
	var fh := FileAccess.open(path, FileAccess.WRITE)
	fh.store_string("{corrupt")
	fh.close()
	var broken := Bridge.new(path, _mock_invoke)
	check(not broken.load_state(), "corrupt file rejected")
	check(broken.is_disabled(), "gate disabled on corrupt file")

	# Day ordinal monotonicity across year boundary
	var dec31 := Bridge.local_day_ordinal({"year": 2026, "month": 12, "day": 31})
	var jan01 := Bridge.local_day_ordinal({"year": 2027, "month": 1, "day": 1})
	check(jan01 == dec31 + 1, "monotonic day ordinal across year boundary")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("test_review_bridge failures = ", failures)
	quit(1 if failures else 0)
