extends "res://tests/sim_games.gd"
## Plays the first half of the Iris/Marek games.


func _run() -> void:
	finish(iris_marek(0, 100))
