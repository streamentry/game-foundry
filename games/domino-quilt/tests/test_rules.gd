extends SceneTree
const R = preload("res://scripts/rules.gd")
func _initialize() -> void:
	var items := R.load_puzzles()
	var ok := items.size() == 24
	for p in items:
		ok = ok and R.solved(p,p.solution)
		ok = ok and not R.can_add(int(p.w)-1,int(p.w),p,[])
		ok = ok and not R.can_add(-1,0,p,[])
		var pair: Array = R.hint(p,[])
		ok = ok and pair.size() == 2 and R.can_add(int(pair[0]),int(pair[1]),p,[])
		ok = ok and not R.can_add(int(pair[0]),int(pair[1]),p,[pair])
		ok = ok and R.share_text(p).contains("Reply")
	print("PASS" if ok else "FAIL")
	quit(0 if ok else 1)
