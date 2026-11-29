extends SceneTree
## Seeded random-policy simulation: 200 games, each ends in game over or 2000 moves.
## Checks every state is valid and that the game-over flag matches the board.
## Prints median run length and how often each reaction fired. Fails only on invalid states.
const Rules=preload("res://scripts/rules.gd")

const GAMES:int=200
const MOVE_CAP:int=2000
const STOP_RULE_MEDIAN:int=30

var failures:int=0


func _initialize()->void:
	var lengths:Array=[]
	var fired:Dictionary={}
	var capped:int=0
	var total_moves:int=0
	for g in range(GAMES):
		var seed_value:int=1000+g
		var state:Dictionary=Rules.new_game(seed_value)
		var policy:RandomNumberGenerator=RandomNumberGenerator.new()
		policy.seed=seed_value
		var moves:int=0
		while not bool(state["over"]) and moves<MOVE_CAP:
			var options:Array=[]
			for d in range(4):
				if bool(Rules.resolve(state,d)["changed"]):
					options.append(d)
			if options.is_empty():
				failures+=1
				push_error("FAIL: game %d not over but no move changes the board" % seed_value)
				break
			var pick:int=int(options[policy.randi_range(0,options.size()-1)])
			var step:Dictionary=Rules.apply_move(state,pick)
			state=step["state"]
			moves+=1
			for event in step["log"]:
				var kind:String=String(event["kind"])
				var key:String=kind
				if kind=="react":
					key="react:"+String(event["result"])
				fired[key]=int(fired.get(key,0))+1
			if Rules.validated(state).is_empty():
				failures+=1
				push_error("FAIL: invalid state in game %d after move %d" % [seed_value, moves])
				break
		if not bool(state["over"]) and moves>=MOVE_CAP:
			capped+=1
		lengths.append(moves)
		total_moves+=moves
	lengths.sort()
	var median:float=float(lengths[lengths.size()/2])
	print("Sim: %d games, %d total moves, median run %.1f moves, %d hit the %d-move cap" % [GAMES,total_moves,median,capped,MOVE_CAP])
	if median<STOP_RULE_MEDIAN:
		print("Stop-rule warning: median run is under %d moves (too punishing)" % STOP_RULE_MEDIAN)
	var keys:Array=fired.keys()
	keys.sort()
	for key in keys:
		print("  %s fired %d times" % [key,int(fired[key])])
	print("Sim: %d failures" % failures)
	quit(0 if failures == 0 else 1)
