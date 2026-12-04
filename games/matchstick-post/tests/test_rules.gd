extends SceneTree
const Rules=preload("res://scripts/rules.gd")
func _initialize() -> void:
	var failures := 0
	var puzzles := Rules.load_puzzles()
	if puzzles.size()!=28:
		failures+=1
	for p in puzzles:
		var actual := Rules.solutions(p["digits"],p["op"]).keys()
		actual.sort()
		var expected: Array = p["answers"].duplicate()
		expected.sort()
		if actual!=expected or Rules.correct(p["digits"],p["op"]) or actual.is_empty():
			failures+=1
	if Rules.move([1,2,3],-1,3)!=[] or Rules.move([1,2,3],1,1)!=[]:
		failures+=1
	if Rules.daily_index(86400,28)!=1 or Rules.daily_index(0,0)!=-1:
		failures+=1
	print("Matchstick rule failures: ",failures)
	quit(1 if failures else 0)
