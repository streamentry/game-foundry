extends SceneTree
## Pure rule checks: reactions, ignition, timers, Shock, Lodestone, forge ladder,
## bumps, merge-once, scores, spawns, game over, immutability and determinism.
const Rules=preload("res://scripts/rules.gd")
const Reactions=preload("res://scripts/reactions.gd")

var checks:int=0
var failures:int=0


func expect(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("FAIL: "+what)


## Builds a 4x4 state from four rows of ids ("" is empty). Ages are optional by index.
func board(rows:Array,ages:Dictionary={}) -> Dictionary:
	var state:Dictionary=Rules.blank_state(7)
	for i in range(16):
		var id:String=rows[i/4][i%4]
		if id!="":
			state["cells"][i]={"id":id,"age":int(ages.get(i,0))}
	return state


func ids(state:Dictionary)->Array:
	var out:Array=[]
	for cell in state["cells"]:
		out.append(String((cell as Dictionary).get("id","")))
	return out


func age_at(state:Dictionary,idx:int)->int:
	return int((state["cells"][idx] as Dictionary).get("age",-1))


func row_ids(state:Dictionary,r:int)->Array:
	return ids(state).slice(r*4,r*4+4)


func changing_dir(state:Dictionary)->int:
	for d in range(4):
		if bool(Rules.resolve(state,d)["changed"]):
			return d
	return -1


func dir_vector(d:int)->Vector2:
	match d:
		Rules.UP:
			return Vector2(0,-1)
		Rules.DOWN:
			return Vector2(0,1)
		Rules.LEFT:
			return Vector2(-1,0)
	return Vector2(1,0)


func _initialize()->void:
	_check_pairs_both_orders()
	_check_bumps()
	_check_ignition()
	_check_steam()
	_check_sapling()
	_check_shock()
	_check_lodestone()
	_check_forge_ladder()
	_check_merge_once()
	_check_scores()
	_check_spawns()
	_check_game_over()
	_check_immutable_and_deterministic()
	_check_swipe_and_validation()
	print("Rules: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check_pairs_both_orders()->void:
	for key in Reactions.PAIRS.keys():
		var parts:Array=String(key).split("|")
		var result:String=Reactions.PAIRS[key]
		expect(Reactions.result_for(parts[0],parts[1])==result and Reactions.result_for(parts[1],parts[0])==result,
			"table lookup symmetric for %s" % key)
		for order in [[parts[0],parts[1]],[parts[1],parts[0]]]:
			var state:Dictionary=board([[order[0],order[1],"",""],["","","",""],["","","",""],["","","",""]])
			var r:Dictionary=Rules.resolve(state,Rules.LEFT)
			expect(bool(r["changed"]),"%s reacts when %s meets %s" % [result,order[0],order[1]])
			var head:String=ids(r["state"])[0]
			if result=="shock":
				expect(head=="","shock vanishes right after the slide (%s first)" % order[0])
			else:
				expect(head==result,"%s + %s gives %s (got %s)" % [order[0],order[1],result,head])
			expect(int(r["state"]["score"])==Reactions.value_of(result),"score for %s equals its value" % result)
	expect(Reactions.result_for("iron","lodestone")=="","iron does not react with lodestone")
	expect(Reactions.result_for("charcoal","charcoal")=="","charcoal bumps with charcoal")
	expect(Reactions.result_for("fire","lightning")=="","unlisted pair bumps")


func _check_bumps()->void:
	var same:Array=[["wood","wood"],["iron","iron"],["water","water"],["charcoal","charcoal"],["wonder","wonder"],["steam","steam"]]
	for pair in same:
		var r:Dictionary=Rules.resolve(board([[pair[0],pair[1],"",""],["","","",""],["","","",""],["","","",""]]),Rules.LEFT)
		expect(not bool(r["changed"]),"identical %s bump, no change" % pair[0])
	var r2:Dictionary=Rules.resolve(board([["wood","iron","",""],["","","",""],["","","",""],["","","",""]]),Rules.LEFT)
	expect(not bool(r2["changed"]),"wood and iron bump into a still board")
	var r3:Dictionary=Rules.resolve(board([["","wood","wood",""],["","","",""],["","","",""],["","","",""]]),Rules.LEFT)
	expect(row_ids(r3["state"],0)==["wood","wood","",""],"identical wood bumps and stops next to each other")


func _check_ignition()->void:
	var chain:Dictionary=board([["wood","fire","wood","wood"],["","","",""],["","","",""],["","","",""]])
	var r:Dictionary=Rules.resolve(chain,Rules.LEFT)
	expect(row_ids(r["state"],0)==["charcoal","fire","wood",""],"charcoal ignites one neighbour only, no chain")
	var second:Dictionary=board([["wood","fire","",""],["wood","","",""],["","","",""],["","","",""]])
	var r2:Dictionary=Rules.resolve(second,Rules.LEFT)
	expect(ids(r2["state"])[4]=="fire","wood below the new charcoal ignites")
	var made:Dictionary=Rules.resolve(board([["iron","fire","",""],["","","",""],["","","",""],["","","",""]]),Rules.LEFT)
	expect(ids(made["state"])[0]=="steel" and not ids(made["state"]).has("fire"),"non-charcoal reaction does not ignite")


func _check_steam()->void:
	var s:Dictionary=board([["water","fire","",""],["","","",""],["","","",""],["","","",""]])
	var r:Dictionary=Rules.resolve(s,Rules.LEFT)
	expect(ids(r["state"])[0]=="steam" and age_at(r["state"],0)==1,"steam made with one move left")
	var r2:Dictionary=Rules.resolve(r["state"],Rules.RIGHT)
	expect(not ids(r2["state"]).has("steam"),"steam vanishes at the end of the next changing move")
	var still:Dictionary=board([["steam","","",""],["","","",""],["","","",""],["","","",""]],{0:1})
	var kept:Dictionary=Rules.apply_move(still,Rules.LEFT)
	expect(not bool(kept["changed"]) and var_to_str(kept["state"])==var_to_str(still),
		"no-change move leaves steam timers and rng untouched")


func _check_sapling()->void:
	var s:Dictionary=board([["wood","water","",""],["","","",""],["","","",""],["","","",""]])
	var r:Dictionary=Rules.resolve(s,Rules.LEFT)
	expect(ids(r["state"])[0]=="sapling" and age_at(r["state"],0)==3,"sapling starts at 3 moves")
	var r1:Dictionary=Rules.resolve(r["state"],Rules.RIGHT)
	expect(age_at(r1["state"],3)==2,"sapling counts down on the first changing move")
	var r2:Dictionary=Rules.resolve(r1["state"],Rules.LEFT)
	expect(age_at(r2["state"],0)==1,"sapling at 1 after the second changing move")
	var r3:Dictionary=Rules.resolve(r2["state"],Rules.RIGHT)
	expect(ids(r3["state"])[3]=="wood","sapling becomes wood after the third changing move")


func _check_shock()->void:
	var s:Dictionary=board([["lightning","water","",""],["water","","",""],["","","",""],["","","",""]])
	var r:Dictionary=Rules.resolve(s,Rules.LEFT)
	var after:Array=ids(r["state"])
	expect(after[0]=="" and after[4]=="","shock removes the adjacent water and vanishes")
	var log_kinds:Array=[]
	for e in r["log"]:
		log_kinds.append(String(e["kind"]))
	expect(log_kinds.has("shock"),"shock logged")


func _check_lodestone()->void:
	# Iron pulled toward the lodestone; wood follows the swipe; lodestone becomes steel.
	var s:Dictionary=board([["","","",""],["wood","iron","","lodestone"],["","","",""],["","","",""]])
	var r:Dictionary=Rules.resolve(s,Rules.RIGHT)
	expect(row_ids(r["state"],1)==["","wood","iron","steel"],
		"lodestone pulls iron adjacent, wood slides, lodestone becomes steel (got %s)" % str(row_ids(r["state"],1)))
	# Fresh lodestone waits one swipe before it pulls.
	var made:Dictionary=Rules.resolve(board([["iron","lightning","",""],["","","",""],["","","",""],["","","",""]]),Rules.LEFT)
	expect(ids(made["state"])[0]=="lodestone" and age_at(made["state"],0)==0,"new lodestone is pending, not yet steel")
	var next:Dictionary=Rules.resolve(made["state"],Rules.RIGHT)
	expect(ids(next["state"])[3]=="steel","pending lodestone converts after the next changing swipe")
	# Vertical swipe pulls the column.
	var down:Dictionary=board([["","iron","",""],["","","",""],["","","",""],["","lodestone","",""]])
	var rd:Dictionary=Rules.resolve(down,Rules.DOWN)
	expect(ids(rd["state"])[9]=="iron" and ids(rd["state"])[13]=="steel","vertical swipe pulls iron down the column")
	# Steel is pulled too.
	var steel:Dictionary=board([["steel","","","lodestone"],["","","",""],["","","",""],["","","",""]])
	var rs:Dictionary=Rules.resolve(steel,Rules.RIGHT)
	expect(ids(rs["state"])[2]=="steel" and ids(rs["state"])[3]=="steel","steel is pulled and then converted lodestone is steel")


func _check_forge_ladder()->void:
	var tools:Dictionary=Rules.resolve(board([["tool","tool","",""],["","","",""],["","","",""],["","","",""]]),Rules.LEFT)
	expect(ids(tools["state"])[0]=="machine" and int(tools["state"]["score"])==32,"tool + tool -> machine (32)")
	var made:Dictionary=Rules.resolve(board([["charcoal","steel","",""],["","","",""],["","","",""],["","","",""]]),Rules.LEFT)
	expect(ids(made["state"])[0]=="tool" and int(made["state"]["score"])==16,"steel + charcoal -> tool (16)")
	var wonder:Dictionary=Rules.resolve(board([["wonder","wonder","",""],["","","",""],["","","",""],["","","",""]]),Rules.LEFT)
	expect(not bool(wonder["changed"]),"wonder caps the ladder and bumps")
	var air:Dictionary=Rules.resolve(board([["airship","airship","",""],["","","",""],["","","",""],["","","",""]]),Rules.LEFT)
	expect(ids(air["state"])[0]=="wonder" and int(air["state"]["score"])==256,"airship + airship -> wonder (256)")


func _check_merge_once()->void:
	var r:Dictionary=Rules.resolve(board([["wood","fire","fire",""],["","","",""],["","","",""],["","","",""]]),Rules.LEFT)
	expect(row_ids(r["state"],0)==["charcoal","fire","",""],"a tile reacts at most once per move")


func _check_scores()->void:
	var total:int=0
	var s:Dictionary=board([["iron","fire","",""],["","","",""],["","","",""],["","","",""]])
	var r:Dictionary=Rules.resolve(s,Rules.LEFT)
	expect(int(r["state"]["score"])==8,"iron + fire adds steel's 8")
	var counted:int=0
	for e in r["log"]:
		if String(e["kind"])=="react":
			counted+=1
	expect(counted==1,"one reaction logged")
	total+=int(r["state"]["score"])
	expect(total==8,"score sums listed values")


func _check_spawns()->void:
	var st:Dictionary=Rules.blank_state(12345)
	var counts:Dictionary={}
	for i in range(5000):
		var out:Dictionary=Rules.spawn(st)
		for cell in out["cells"]:
			if not (cell as Dictionary).is_empty():
				var id:String=cell["id"]
				counts[id]=int(counts.get(id,0))+1
		st["rng"]=out["rng"]
		st["cells"]=Rules.blank_state(0)["cells"]
	expect(counts.size()==5,"only the five base elements spawn")
	for id in Reactions.BASE:
		var n:int=int(counts.get(id,0))
		expect(n>=880 and n<=1120,"base spawn %s near 20%% (got %d of 5000)" % [id,n])
	var full:Dictionary=Rules.blank_state(3)
	for i in range(16):
		full["cells"][i]={"id":"wood","age":0}
	expect(var_to_str(Rules.spawn(full))==var_to_str(full),"no empty cell, nothing spawns")


func _check_game_over()->void:
	var checker:Array=[]
	for r in range(4):
		var row:Array=[]
		for c in range(4):
			row.append("wood" if (r+c)%2==0 else "iron")
		checker.append(row)
	var locked:Dictionary=board(checker)
	expect(Rules.is_game_over(locked),"full board with no equal or reacting neighbours is over")
	var stalled:Dictionary=Rules.apply_move(locked,Rules.LEFT)
	expect(not bool(stalled["changed"]) and var_to_str(stalled["state"])==var_to_str(locked),
		"stalled board ignores moves unchanged")
	expect(not Rules.is_game_over(Rules.new_game(9)),"a new game is not over")


func _check_immutable_and_deterministic()->void:
	var s:Dictionary=Rules.new_game(5)
	var before:String=var_to_str(s)
	for d in range(4):
		Rules.apply_move(s,d)
	expect(var_to_str(s)==before,"apply_move never changes its input")
	expect(var_to_str(Rules.new_game(42))==var_to_str(Rules.new_game(42)),"same seed, same game")
	expect(var_to_str(Rules.new_game(42))!=var_to_str(Rules.new_game(43)),"different seeds differ")
	var a:Dictionary=Rules.new_game(77)
	var b:Dictionary=Rules.new_game(77)
	for step in range(30):
		var d:int=changing_dir(a)
		if d<0:
			break
		a=Rules.apply_move(a,d)["state"]
		b=Rules.apply_move(b,d)["state"]
	expect(var_to_str(a)==var_to_str(b),"same seed and moves give the same board")
	var start:Dictionary=Rules.new_game(8)
	var d0:int=changing_dir(start)
	var first:String=var_to_str(Rules.apply_move(start,d0)["state"])
	var undone:Dictionary=start
	var second:String=var_to_str(Rules.apply_move(undone,d0)["state"])
	expect(first==second,"undo to a saved state replays the same spawn (rng restored)")


func _check_swipe_and_validation()->void:
	expect(Rules.swipe_direction(Vector2(-60,5))==Rules.LEFT,"left swipe")
	expect(Rules.swipe_direction(Vector2(60,0))==Rules.RIGHT,"right swipe")
	expect(Rules.swipe_direction(Vector2(0,-50))==Rules.UP,"up swipe")
	expect(Rules.swipe_direction(Vector2(0,50))==Rules.DOWN,"down swipe")
	expect(Rules.swipe_direction(Vector2(30,-10))==-1,"short swipe ignored")
	expect(Rules.swipe_direction(Vector2(39,0))==-1,"swipe under 40 px ignored")
	var good:Dictionary=Rules.new_game(3)
	expect(not Rules.validated(good).is_empty(),"valid state accepted")
	var json_round:Variant=JSON.parse_string(JSON.stringify(good))
	expect(var_to_str(Rules.validated(json_round))==var_to_str(good),"JSON float numbers convert back to ints")
	var unknown:Dictionary=good.duplicate(true)
	for i in range(16):
		if (unknown["cells"][i] as Dictionary).is_empty():
			unknown["cells"][i]={"id":"dragon","age":0}
			break
	expect(Rules.validated(unknown).is_empty(),"unknown element id rejected")
	var negative:Dictionary=good.duplicate(true)
	for i in range(16):
		if not (negative["cells"][i] as Dictionary).is_empty():
			negative["cells"][i]["age"]=-1
			break
	expect(Rules.validated(negative).is_empty(),"negative age rejected")
	var short:Dictionary=good.duplicate(true)
	short["cells"].pop_back()
	expect(Rules.validated(short).is_empty(),"wrong cell count rejected")
	var zero_rng:Dictionary=good.duplicate(true)
	zero_rng["rng"]=0
	expect(Rules.validated(zero_rng).is_empty(),"zero rng rejected")
	var steam_bad:Dictionary=board([["steam","","",""],["","","",""],["","","",""],["","","",""]],{0:2})
	steam_bad["over"]=false
	expect(Rules.validated(steam_bad).is_empty(),"steam age 2 between moves rejected")
	var lying:Dictionary=good.duplicate(true)
	lying["over"]=true
	expect(Rules.validated(lying).is_empty(),"game-over flag must match the board")
