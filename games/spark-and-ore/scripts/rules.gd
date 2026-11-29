extends RefCounted
## Pure rules for Spark & Ore: no Node access, no file access, no UI.
## Public functions return new dictionaries and never change their input.
## A cell is {} when empty, otherwise {"id": String, "age": int}.
## Directions: 0 Up, 1 Down, 2 Left, 3 Right.
## Event log entries are Dictionaries with a "kind" key (see reactions.gd).

const Reactions=preload("res://scripts/reactions.gd")

const VERSION:int=1
const MIN_SIZE:int=3
const MAX_SIZE:int=5
const DEFAULT_SIZE:int=4
const UP:int=0
const DOWN:int=1
const LEFT:int=2
const RIGHT:int=3
const MIN_SWIPE:float=40.0
const RNG_FALLBACK:int=0x9E3779B9
const MAX_AGE:int=3
const MAX_COUNT:int=999999999
## Ages a tile may carry in a saved state, between two moves.
const STORED_AGES:Dictionary={"steam":[1],"sapling":[1,2,3],"lodestone":[0]}
## Age a reaction gives the tile it creates. Fresh Lodestones are not yet pending.
const NEW_AGE:Dictionary={"steam":1,"sapling":3,"lodestone":1}


static func blank_state(seed_value:int,dim:int=DEFAULT_SIZE)->Dictionary:
	var n:int=dim if dim>=MIN_SIZE and dim<=MAX_SIZE else DEFAULT_SIZE
	var cells:Array=[]
	for i in range(n*n):
		cells.append({})
	var rng:int=seed_value & 0xFFFFFFFF
	if rng==0:
		rng=RNG_FALLBACK
	return {"version":VERSION,"size":n,"cells":cells,"score":0,"moves":0,"rng":rng,"over":false}


static func new_game(seed_value:int,options:Dictionary={})->Dictionary:
	var start:Dictionary=blank_state(seed_value,int(options.get("size",DEFAULT_SIZE)))
	var state:Dictionary=spawn(spawn(start))
	state["over"]=is_game_over(state)
	return state


## Full move: slide and react, then one spawn. A move that changes nothing
## returns a copy of the input with changed=false, no spawn and no timer tick.
static func apply_move(state:Dictionary,dir:int)->Dictionary:
	var step:Dictionary=resolve(state,dir)
	if not bool(step["changed"]):
		return {"state":state.duplicate(true),"changed":false,"log":[]}
	var after:Dictionary=spawn(step["state"])
	after["moves"]=int(after["moves"])+1
	after["over"]=is_game_over(after)
	return {"state":after,"changed":true,"log":step["log"]}


## Slide, reactions, post-slide effects and timers. No spawn, no move counter.
static func resolve(state:Dictionary,dir:int)->Dictionary:
	var work:Dictionary=state.duplicate(true)
	var events:Array=[]
	if dir<UP or dir>RIGHT:
		return {"state":work,"changed":false,"log":events}
	var dim:int=int(work["size"])
	var cells:Array=work["cells"]
	var before:String=signature(cells)
	_tick(cells)
	var fixed:Dictionary=_pull_lodestones(cells,dim,dir==LEFT or dir==RIGHT,events)
	var charcoal:Array=[]
	for line in _lines(dim,dir):
		_slide_line(work,line,fixed,charcoal,events)
	if signature(cells)==before:
		return {"state":state.duplicate(true),"changed":false,"log":[]}
	_ignite(cells,dim,charcoal,events)
	_shock(cells,dim,events)
	_expire(cells,events)
	_mature(cells,events)
	_convert(cells,events)
	return {"state":work,"changed":true,"log":events}


static func is_game_over(state:Dictionary)->bool:
	for dir in range(UP,RIGHT+1):
		if bool(resolve(state,dir)["changed"]):
			return false
	return true


## Adds one base element to a random empty cell. Returns a new state.
static func spawn(state:Dictionary)->Dictionary:
	var out:Dictionary=state.duplicate(true)
	var cells:Array=out["cells"]
	var empty:Array=[]
	for i in range(cells.size()):
		if (cells[i] as Dictionary).is_empty():
			empty.append(i)
	if empty.is_empty():
		return out
	var slot:int=int(empty[_next(out)%empty.size()])
	var element:String=Reactions.BASE[_next(out)%Reactions.BASE.size()]
	cells[slot]={"id":element,"age":0}
	return out


static func swipe_direction(delta:Vector2)->int:
	if absf(delta.x)>=MIN_SWIPE and absf(delta.x)>absf(delta.y):
		return RIGHT if delta.x>0.0 else LEFT
	if absf(delta.y)>=MIN_SWIPE and absf(delta.y)>absf(delta.x):
		return DOWN if delta.y>0.0 else UP
	return -1


## Returns a clean copy of a saved or in-memory state, or {} when it is invalid.
## Accepts JSON numbers (floats) and converts them to ints.
static func validated(raw:Variant)->Dictionary:
	if typeof(raw)!=TYPE_DICTIONARY:
		return {}
	var d:Dictionary=raw
	if not whole(d.get("version"),VERSION,VERSION) or not whole(d.get("size"),MIN_SIZE,MAX_SIZE):
		return {}
	if not whole(d.get("score"),0,MAX_COUNT) or not whole(d.get("moves"),0,MAX_COUNT):
		return {}
	if not whole(d.get("rng"),1,0xFFFFFFFF) or typeof(d.get("over"))!=TYPE_BOOL:
		return {}
	if typeof(d.get("cells"))!=TYPE_ARRAY:
		return {}
	var dim:int=int(d["size"])
	var raw_cells:Array=d["cells"]
	if raw_cells.size()!=dim*dim:
		return {}
	var cells:Array=[]
	for v in raw_cells:
		var cell:Dictionary=_clean_cell(v)
		if cell.has("invalid"):
			return {}
		cells.append(cell)
	var state:Dictionary={"version":VERSION,"size":dim,"cells":cells,"score":int(d["score"]),
		"moves":int(d["moves"]),"rng":int(d["rng"]),"over":bool(d["over"])}
	if bool(state["over"])!=is_game_over(state):
		return {}
	return state


static func whole(value:Variant,low:int,high:int)->bool:
	if typeof(value)!=TYPE_INT and typeof(value)!=TYPE_FLOAT:
		return false
	var number:float=float(value)
	return is_finite(number) and floorf(number)==number and number>=float(low) and number<=float(high)


## Stable text of the board ids, used to detect whether a slide moved anything.
static func signature(cells:Array)->String:
	var parts:PackedStringArray=PackedStringArray()
	for cell in cells:
		parts.append(String((cell as Dictionary).get("id","-")))
	return ",".join(parts)


static func _clean_cell(v:Variant)->Dictionary:
	if typeof(v)!=TYPE_DICTIONARY:
		return {"invalid":true}
	var d:Dictionary=v
	if d.is_empty():
		return {}
	var id:Variant=d.get("id")
	if typeof(id)!=TYPE_STRING or not Reactions.IDS.has(id):
		return {"invalid":true}
	if not whole(d.get("age"),0,MAX_AGE):
		return {"invalid":true}
	var age:int=int(d["age"])
	var allowed:Array=STORED_AGES.get(id,[0])
	if not allowed.has(age):
		return {"invalid":true}
	return {"id":String(id),"age":age}


static func _next(state:Dictionary)->int:
	var x:int=int(state["rng"])
	x=(x^(x<<13))&0xFFFFFFFF
	x=x^(x>>17)
	x=(x^(x<<5))&0xFFFFFFFF
	state["rng"]=x
	return x


static func _id(cell:Variant)->String:
	return String((cell as Dictionary).get("id",""))


static func _is_steel_group(cell:Variant)->bool:
	var id:String=_id(cell)
	return id=="iron" or id=="steel"


static func _is_pending(cell:Variant)->bool:
	var d:Dictionary=cell
	return not d.is_empty() and d["id"]=="lodestone" and int(d["age"])==0


## Steam and Sapling count down one per changing move. Ticks run before the slide.
static func _tick(cells:Array)->void:
	for i in range(cells.size()):
		var cell:Dictionary=cells[i]
		if cell.is_empty():
			continue
		var id:String=cell["id"]
		if id=="steam" or id=="sapling":
			cells[i]={"id":id,"age":maxi(0,int(cell["age"])-1)}


## Each line runs from its leading edge to its trailing edge.
static func _lines(dim:int,dir:int)->Array:
	var out:Array=[]
	var horizontal:bool=dir==LEFT or dir==RIGHT
	var forward:bool=dir==LEFT or dir==UP
	for a in range(dim):
		var line:Array=[]
		for b in range(dim):
			var along:int=b if forward else dim-1-b
			line.append(a*dim+along if horizontal else along*dim+a)
		out.append(line)
	return out


static func _through(idx:int,dim:int,horizontal:bool)->Array:
	var row:int=idx/dim
	var col:int=idx%dim
	var line:Array=[]
	for k in range(dim):
		line.append(row*dim+k if horizontal else k*dim+col)
	return line


## A pending Lodestone pulls every Iron and Steel on its swipe line toward itself,
## one step at a time, stopping next to it or behind any tile. Returns the set of
## pulled cells, which then stay put for the slide.
static func _pull_lodestones(cells:Array,dim:int,horizontal:bool,events:Array)->Dictionary:
	var fixed:Dictionary={}
	for idx in range(cells.size()):
		if not _is_pending(cells[idx]):
			continue
		var line:Array=_through(idx,dim,horizontal)
		var home:int=line.find(idx)
		while _pull_step(cells,line,home):
			pass
		for slot in line:
			if _is_steel_group(cells[slot]):
				fixed[slot]=true
	if not fixed.is_empty():
		events.append({"kind":"pull","count":fixed.size()})
	return fixed


static func _pull_step(cells:Array,line:Array,home:int)->bool:
	for k in range(line.size()):
		if absi(k-home)<=1 or not _is_steel_group(cells[line[k]]):
			continue
		var nk:int=k+signi(home-k)
		if (cells[line[nk]] as Dictionary).is_empty():
			cells[line[nk]]=cells[line[k]]
			cells[line[k]]={}
			return true
	return false


## Compacts one line toward its leading edge. Fixed cells are walls that never
## move or react. Equal tiles that already reacted this move only bump.
static func _slide_line(work:Dictionary,line:Array,fixed:Dictionary,charcoal:Array,events:Array)->void:
	var cells:Array=work["cells"]
	var out:Dictionary={}
	var placed:Array=[]
	var reacted:Dictionary={}
	var next_pos:int=0
	for pos in range(line.size()):
		var idx:int=line[pos]
		var cell:Dictionary=cells[idx]
		if fixed.has(idx):
			out[idx]=cell
			placed.clear()
			next_pos=pos+1
			continue
		if cell.is_empty():
			continue
		if not placed.is_empty() and not reacted.has(placed.back()):
			var last:int=placed.back()
			var result:String=_react(work,out[last],cell,events)
			if result!="":
				out[last]={"id":result,"age":int(NEW_AGE.get(result,0))}
				reacted[last]=true
				if result=="charcoal":
					charcoal.append(last)
				continue
		var slot:int=line[next_pos]
		out[slot]=cell
		placed.append(slot)
		next_pos+=1
	for idx in line:
		cells[idx]=out.get(idx,{})


static func _react(work:Dictionary,a:Dictionary,b:Dictionary,events:Array)->String:
	var result:String=Reactions.result_for(String(a["id"]),String(b["id"]))
	if result=="":
		return ""
	work["score"]=int(work["score"])+Reactions.value_of(result)
	events.append({"kind":"react","a":a["id"],"b":b["id"],"result":result})
	return result


static func _neighbors(idx:int,dim:int)->Array:
	var out:Array=[]
	var row:int=idx/dim
	var col:int=idx%dim
	if row>0:
		out.append(idx-dim)
	if row<dim-1:
		out.append(idx+dim)
	if col>0:
		out.append(idx-1)
	if col<dim-1:
		out.append(idx+1)
	return out


## Wood next to a Charcoal made this move becomes Fire. Fire made here does not chain.
static func _ignite(cells:Array,dim:int,charcoal:Array,events:Array)->void:
	var targets:Dictionary={}
	for c in charcoal:
		for nb in _neighbors(c,dim):
			if _id(cells[nb])=="wood":
				targets[nb]=true
	for nb in targets.keys():
		cells[nb]={"id":"fire","age":0}
	if not targets.is_empty():
		events.append({"kind":"ignite","count":targets.size()})


## A Shock exists only inside the move that made it: it clears adjacent Water, then vanishes.
static func _shock(cells:Array,dim:int,events:Array)->void:
	for idx in range(cells.size()):
		if _id(cells[idx])!="shock":
			continue
		var removed:int=0
		for nb in _neighbors(idx,dim):
			if _id(cells[nb])=="water":
				cells[nb]={}
				removed+=1
		cells[idx]={}
		events.append({"kind":"shock","removed":removed})


static func _expire(cells:Array,events:Array)->void:
	for idx in range(cells.size()):
		var cell:Dictionary=cells[idx]
		if _id(cell)=="steam" and int(cell["age"])<=0:
			cells[idx]={}
			events.append({"kind":"expire"})


static func _mature(cells:Array,events:Array)->void:
	for idx in range(cells.size()):
		var cell:Dictionary=cells[idx]
		if _id(cell)=="sapling" and int(cell["age"])<=0:
			cells[idx]={"id":"wood","age":0}
			events.append({"kind":"mature"})


## A Lodestone that was pending before this move becomes Steel. One made this move
## (age 1) becomes pending for the next move (age 0).
static func _convert(cells:Array,events:Array)->void:
	for idx in range(cells.size()):
		var cell:Dictionary=cells[idx]
		if _id(cell)!="lodestone":
			continue
		if int(cell["age"])==0:
			cells[idx]={"id":"steel","age":0}
			events.append({"kind":"convert"})
		else:
			cells[idx]={"id":"lodestone","age":0}
