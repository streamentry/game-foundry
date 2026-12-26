extends "res://tests/test_ai.gd"
## The computer, part B: sharp at the reduced playout count against steady over 30 games
## (alternating colours, no head start). Helpers come from test_ai.gd.
## Prints one final line: checks=N failures=M. Exit 1 on any failure.


func _initialize() -> void:
	var started := Time.get_ticks_msec()
	test_sharp_beats_steady()
	_check_games(_run_games("steady", "steady", 16), "steady v steady")
	print("run_ms=%d" % (Time.get_ticks_msec() - started))
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func test_sharp_beats_steady() -> void:
	var started := Time.get_ticks_msec()
	var results := _run_games("sharp", "steady", 30)
	_check_games(results, "sharp v steady")
	var won := _wins(results, "sharp")
	print("sharp (%d playouts) beat steady %d of %d games in %d ms" % [SHARP_TEST_PLAYOUTS, won, results.size(), Time.get_ticks_msec() - started])
	expect(results.size() == 30 and won >= 21, "sharp at %d playouts beats steady at least 70%% of 30 games (%d)" % [SHARP_TEST_PLAYOUTS, won])
