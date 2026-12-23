extends "res://tests/test_locales.gd"
## The locale gate again on the Dots and Operators screens. A file of its own keeps each run well
## inside the time limit of tools/run_game_tests.sh.


func _initialize() -> void:
	shots = ["dots_start", "dots_hint", "dots_help", "dots_boards", "ops_start", "ops_hint", "ops_help", "ops_win"]
	super()
