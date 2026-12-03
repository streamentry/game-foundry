extends SceneTree
const R = preload("res://scripts/rules.gd")
func _initialize() -> void:
	var errors := 0
	if R.BOARDS.size() != 24 or R.legal(3,0,6) or R.legal(24,3,5):
		errors += 1
	for mask: int in R.BOARDS:
		for t: int in R.TARGETS:
			var board := mask
			var limit := R.count(mask)
			for k in range(limit-1):
				var m := R.hint(board,t,{})
				if not R.legal(board,m.x,m.y):
					errors += 1
					break
				var before := R.count(board)
				board = R.jump(board,m.x,m.y)
				if R.count(board) != before-1:
					errors += 1
			if board != (1 << t):
				errors += 1
	if R.daily_index(0) != 0 or R.daily_index(86400) != 1:
		errors += 1
	print("Marble Fork: ",errors," errors")
	quit(1 if errors else 0)
