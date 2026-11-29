extends SceneTree
## Greedy and random policy simulations over the same 200 seeds as test_sim.gd
## (seeds 1000 to 1199). Measurement only: this script never changes game rules.
##
## The greedy policy is OPTIMISTIC: its one-ply look-ahead calls the real move
## function, so it sees the seeded spawn that follows each candidate swipe.
## Score of a candidate result:
##   points gained
##   + 10 x empty cells
##   + 6 x adjacent reacting pairs (orthogonal neighbours whose two tiles would react if they met)
##   - 1000 if the result is game over.
## Ties keep the earlier direction in the order up, left, right, down.
const Rules=preload("res://scripts/rules.gd")
const Reactions=preload("res://scripts/reactions.gd")

const GAMES:int=200
const MOVE_CAP:int=2000
const GAME_OVER_PENALTY:int=1000
const EMPTY_WEIGHT:int=10
const PAIR_WEIGHT:int=6
const TIE_ORDER:Array=[Rules.UP,Rules.LEFT,Rules.RIGHT,Rules.DOWN]

var checks:int=0
var failures:int=0


func expect(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("FAIL: "+what)


func empty_cells(state:Dictionary)->int:
	var n:int=0
	for cell in state["cells"]:
		if (cell as Dictionary).is_empty():
			n+=1
	return n


func _reacts(a:Dictionary,b:Dictionary)->int:
	if a.is_empty() or b.is_empty():
		return 0
	return 1 if Reactions.result_for(String(a["id"]),String(b["id"]))!="" else 0


## Adjacent pairs of tiles that would react if they met in a slide.
func reacting_pairs(state:Dictionary)->int:
	var cells:Array=state["cells"]
	var dim:int=int(state["size"])
	var n:int=0
	for i in range(cells.size()):
		var row:int=i/dim
		var col:int=i%dim
		if col+1<dim:
			n+=_reacts(cells[i],cells[i+1])
		if row+1<dim:
			n+=_reacts(cells[i],cells[i+dim])
	return n


func score_result(before:Dictionary,after:Dictionary)->int:
	var s:int=int(after["score"])-int(before["score"])
	s+=EMPTY_WEIGHT*empty_cells(after)
	s+=PAIR_WEIGHT*reacting_pairs(after)
	if bool(after["over"]):
		s-=GAME_OVER_PENALTY
	return s


func highest_tier(state:Dictionary)->int:
	var best:int=0
	for cell in state["cells"]:
		if not (cell as Dictionary).is_empty():
			best=maxi(best,Reactions.value_of(String(cell["id"])))
	return best


## Result of the best changing swipe by greedy score, or {} when none changes the board.
func greedy_move(state:Dictionary)->Dictionary:
	var best:Dictionary={}
	var best_score:int=0
	for d in TIE_ORDER:
		var result:Dictionary=Rules.apply_move(state,d)
		if not bool(result["changed"]):
			continue
		var s:int=score_result(state,result["state"])
		if best.is_empty() or s>best_score:
			best=result
			best_score=s
	return best


func check_step(before:Dictionary,after:Dictionary,label:String)->void:
	expect(not Rules.validated(after).is_empty(),label+": state stays valid after every move")
	expect(bool(after["over"])==Rules.is_game_over(after),label+": over flag matches the rules")
	expect(int(after["moves"])==int(before["moves"])+1,label+": a changing move counts once")


func outcome(state:Dictionary,peak:int)->Dictionary:
	return {"moves":int(state["moves"]),"score":int(state["score"]),"tier":peak,"capped":not bool(state["over"])}


func play_greedy(seed_value:int)->Dictionary:
	var label:String="greedy game %d" % seed_value
	var state:Dictionary=Rules.new_game(seed_value)
	expect(not Rules.validated(state).is_empty(),label+" starts valid")
	var peak:int=highest_tier(state)
	while not bool(state["over"]) and int(state["moves"])<MOVE_CAP:
		var step:Dictionary=greedy_move(state)
		if step.is_empty():
			expect(Rules.is_game_over(state),label+": no changing move means game over")
			break
		var nxt:Dictionary=step["state"]
		check_step(state,nxt,label)
		state=nxt
		peak=maxi(peak,highest_tier(state))
	return outcome(state,peak)


## Uniform choice among the changing swipes, from a seeded policy RNG.
func play_random(seed_value:int)->Dictionary:
	var label:String="random game %d" % seed_value
	var policy:RandomNumberGenerator=RandomNumberGenerator.new()
	policy.seed=seed_value
	var state:Dictionary=Rules.new_game(seed_value)
	var peak:int=highest_tier(state)
	while not bool(state["over"]) and int(state["moves"])<MOVE_CAP:
		var options:Array=[]
		for d in TIE_ORDER:
			if bool(Rules.resolve(state,d)["changed"]):
				options.append(d)
		if options.is_empty():
			expect(Rules.is_game_over(state),label+": no changing move means game over")
			break
		var pick:int=int(options[policy.randi_range(0,options.size()-1)])
		var nxt:Dictionary=Rules.apply_move(state,pick)["state"]
		check_step(state,nxt,label)
		state=nxt
		peak=maxi(peak,highest_tier(state))
	return outcome(state,peak)


func summarize(label:String,rows:Array)->void:
	var moves:Array=[]
	var scores:Array=[]
	var tiers:Array=[]
	var mean:float=0.0
	var capped:int=0
	for row in rows:
		moves.append(int(row["moves"]))
		scores.append(int(row["score"]))
		tiers.append(int(row["tier"]))
		mean+=float(row["moves"])
		if bool(row["capped"]):
			capped+=1
	moves.sort()
	scores.sort()
	tiers.sort()
	mean/=float(rows.size())
	var mid:int=rows.size()/2
	print("%s: median moves %.1f, mean %.1f, min %d, max %d, median score %d, median best tier %d, capped %d" % [
		label,float(moves[mid]),mean,moves[0],moves[moves.size()-1],scores[mid],tiers[mid],capped])


func _initialize()->void:
	call_deferred("_run")


func _run()->void:
	print("Note: the greedy policy is optimistic; its look-ahead sees the seeded spawn after each candidate swipe.")
	var greedy_rows:Array=[]
	var random_rows:Array=[]
	for g in range(GAMES):
		var seed_value:int=1000+g
		greedy_rows.append(play_greedy(seed_value))
		random_rows.append(play_random(seed_value))
	summarize("Greedy",greedy_rows)
	summarize("Random",random_rows)
	print("GreedySim: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
