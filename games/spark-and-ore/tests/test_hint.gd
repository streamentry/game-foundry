extends SceneTree
## Hint checks: legal changing suggestions, determinism, reason text, a forced
## reaction, a no-move board, and a simulation against a seeded random policy.
const Rules=preload("res://scripts/rules.gd")
const Hint=preload("res://scripts/hint.gd")

const FIRST_SEED:int=1000
const CHECK_SEEDS:int=50
const SIM_SEEDS:int=200
const MOVE_CAP:int=400
const NO_MOVE_REASON:String="No move is left. Undo or start a new board."

var checks:int=0
var failures:int=0


func expect(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("FAIL: "+what)


func is_ascii(text:String)->bool:
	for i in range(text.length()):
		if text.unicode_at(i)>127:
			return false
	return true


func median(values:Array)->float:
	var sorted:Array=values.duplicate()
	sorted.sort()
	return float(sorted[sorted.size()/2])


func hint_policy_moves(seed_value:int)->int:
	var state:Dictionary=Rules.new_game(seed_value)
	while not bool(state["over"]) and int(state["moves"])<MOVE_CAP:
		var dir:int=int(Hint.suggest(state)["dir"])
		if dir<0:
			break
		state=Rules.apply_move(state,dir)["state"]
	return int(state["moves"])


func random_policy_moves(seed_value:int)->int:
	var policy:RandomNumberGenerator=RandomNumberGenerator.new()
	policy.seed=seed_value
	var state:Dictionary=Rules.new_game(seed_value)
	while not bool(state["over"]) and int(state["moves"])<MOVE_CAP:
		var options:Array=[]
		for d in range(Rules.UP,Rules.RIGHT+1):
			if bool(Rules.resolve(state,d)["changed"]):
				options.append(d)
		if options.is_empty():
			break
		var pick:int=int(options[policy.randi_range(0,options.size()-1)])
		state=Rules.apply_move(state,pick)["state"]
	return int(state["moves"])


func _initialize()->void:
	for seed_value in range(FIRST_SEED,FIRST_SEED+CHECK_SEEDS):
		var label:String="seed %d" % seed_value
		var state:Dictionary=Rules.new_game(seed_value)
		var before:String=var_to_str(state)
		var rng_before:int=int(state["rng"])
		var first:Dictionary=Hint.suggest(state)
		var second:Dictionary=Hint.suggest(state)

		var dir:int=int(first["dir"])
		expect(dir>=Rules.UP and dir<=Rules.RIGHT,label+": suggests a direction 0..3")
		if dir>=Rules.UP and dir<=Rules.RIGHT:
			expect(bool(Rules.resolve(state,dir)["changed"]),label+": suggested move changes the board")
		expect(var_to_str(state)==before,label+": input state unchanged")
		expect(int(state["rng"])==rng_before,label+": rng unchanged")
		expect(var_to_str(first)==var_to_str(second),label+": suggest is deterministic")

		var reason:String=String(first["reason"])
		expect(reason.begins_with("Hint: "),label+": reason starts with Hint: ")
		expect(reason.length()<=80,label+": reason at most 80 characters")
		expect(is_ascii(reason),label+": reason is ASCII")

	var forced:Dictionary=Rules.blank_state(7,5)
	var forced_cells:Array=forced["cells"]
	forced_cells[0]={"id":"fire","age":0}
	forced_cells[1]={"id":"wood","age":0}
	var forced_hint:Dictionary=Hint.suggest(forced)
	var forced_dir:int=int(forced_hint["dir"])
	expect(forced_dir==Rules.LEFT or forced_dir==Rules.RIGHT,"forced reaction: suggests Left or Right")
	expect(String(forced_hint["reason"]).contains("Charcoal"),"forced reaction: reason names Charcoal")

	var stuck:Dictionary=Rules.blank_state(11,4)
	var stuck_cells:Array=stuck["cells"]
	for r in range(4):
		for c in range(4):
			var id:String="wood" if (r+c)%2==0 else "iron"
			stuck_cells[r*4+c]={"id":id,"age":0}
	expect(Rules.is_game_over(stuck),"no-move board: game over by rules")
	var stuck_hint:Dictionary=Hint.suggest(stuck)
	expect(int(stuck_hint["dir"])==-1,"no-move board: dir is -1")
	expect(String(stuck_hint["reason"])==NO_MOVE_REASON,"no-move board: reason says no move is left")

	var hint_moves:Array=[]
	var random_moves:Array=[]
	for seed_value in range(FIRST_SEED,FIRST_SEED+SIM_SEEDS):
		hint_moves.append(hint_policy_moves(seed_value))
		random_moves.append(random_policy_moves(seed_value))
	var hint_median:float=median(hint_moves)
	var random_median:float=median(random_moves)
	print("Hint policy: median moves %.1f over %d games" % [hint_median,SIM_SEEDS])
	print("Random policy: median moves %.1f over %d games" % [random_median,SIM_SEEDS])
	expect(hint_median>random_median,"simulation: hint median above random median")

	print("test_hint: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)
