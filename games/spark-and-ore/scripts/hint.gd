extends RefCounted
## Hint for Spark & Ore: suggests the swipe to try next, using only the pure
## rules. It calls Rules.resolve only, never apply_move or spawn, so it cannot
## see the next random spawn. It never changes the state it is given.

const Rules=preload("res://scripts/rules.gd")
const Reactions=preload("res://scripts/reactions.gd")

const DIR_WORD:Array=["Up","Down","Left","Right"]
## Ties keep the earlier direction in the order up, left, right, down.
const TIE_ORDER:Array=[Rules.UP,Rules.LEFT,Rules.RIGHT,Rules.DOWN]
const POINTS_WEIGHT:int=3
const EMPTY_WEIGHT:int=10
const REACT_WEIGHT:int=5
const PAIR_WEIGHT:int=6
const MAX_REASON:int=80
const NO_MOVE_REASON:String="No move is left. Undo or start a new board."


## Best changing swipe for the state, with a short reason. dir is -1 when no
## swipe changes the board.
static func suggest(state:Dictionary)->Dictionary:
	var best_dir:int=-1
	var best_score:int=0
	var best_step:Dictionary={}
	for d in TIE_ORDER:
		var step:Dictionary=Rules.resolve(state,d)
		if not bool(step["changed"]):
			continue
		var s:int=_score(state,step)
		if best_dir<0 or s>best_score:
			best_dir=d
			best_score=s
			best_step=step
	if best_dir<0:
		return {"dir":-1,"reason":NO_MOVE_REASON}
	return {"dir":best_dir,"reason":_reason(best_dir,best_step)}


static func _score(before:Dictionary,step:Dictionary)->int:
	var after:Dictionary=step["state"]
	var gained:int=int(after["score"])-int(before["score"])
	var s:int=POINTS_WEIGHT*gained+EMPTY_WEIGHT*_empty_count(after)
	s+=REACT_WEIGHT*_react_count(step["log"])
	s+=PAIR_WEIGHT*_reacting_pairs(after)
	return s


static func _empty_count(state:Dictionary)->int:
	var n:int=0
	for cell in state["cells"]:
		if (cell as Dictionary).is_empty():
			n+=1
	return n


static func _react_count(events:Array)->int:
	var n:int=0
	for raw in events:
		var event:Dictionary=raw
		if String(event["kind"])=="react":
			n+=1
	return n


static func _reacts(a:Dictionary,b:Dictionary)->bool:
	if a.is_empty() or b.is_empty():
		return false
	return Reactions.result_for(String(a["id"]),String(b["id"]))!=""


## Orthogonal neighbour pairs whose two tiles would react if they met.
static func _reacting_pairs(state:Dictionary)->int:
	var cells:Array=state["cells"]
	var dim:int=int(state["size"])
	var n:int=0
	for i in range(cells.size()):
		var row:int=i/dim
		var col:int=i%dim
		if col+1<dim and _reacts(cells[i],cells[i+1]):
			n+=1
		if row+1<dim and _reacts(cells[i],cells[i+dim]):
			n+=1
	return n


## Names the first reaction of the swipe when it fits in MAX_REASON characters,
## otherwise says how many cells stay free.
static func _reason(dir:int,step:Dictionary)->String:
	var word:String=DIR_WORD[dir]
	for raw in step["log"]:
		var event:Dictionary=raw
		if String(event["kind"])!="react":
			continue
		var result:String=String(event["result"])
		var text:String="Hint: %s. %s (+%d)" % [
			word,Reactions.describe(String(event["a"]),String(event["b"]),result),Reactions.value_of(result)]
		if text.length()<=MAX_REASON:
			return text
		break
	return "Hint: %s keeps %d cells free." % [word,_empty_count(step["state"])]
