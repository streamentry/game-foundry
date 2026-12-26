extends SceneTree
## The simulation is split over files: none of the 200 + 10 games may be left out.
const Sim = preload("res://tests/sim_games.gd")


func _initialize() -> void:
	var a := FileAccess.get_file_as_string("res://tests/test_sim_a.gd")
	var b := FileAccess.get_file_as_string("res://tests/test_sim_b.gd")
	var o := FileAccess.get_file_as_string("res://tests/test_sim_odile.gd")
	var ok: bool = a.contains("iris_marek(0, 100)") and b.contains("iris_marek(100, SIM_IRIS_MAREK_GAMES)") \
		and o.contains("odile()") and Sim.SIM_IRIS_MAREK_GAMES == 200 and Sim.SIM_ODILE_GAMES == 10
	if not ok:
		push_error("FAIL: a part of the simulation is missing")
	print("sim parts checks=1 failures=%d" % (0 if ok else 1))
	quit(0 if ok else 1)
