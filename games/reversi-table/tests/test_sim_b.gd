extends "res://tests/sim_games.gd"
## Plays the second half of the Iris/Marek games.


func _run() -> void:
	finish(iris_marek(100, SIM_IRIS_MAREK_GAMES))
