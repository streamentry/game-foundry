extends RefCounted
## Forge book: which of the 16 elements the player has found, and the recipe line for each.
## Pure functions over ids and board states. Inputs are never changed.

const Reactions=preload("res://scripts/reactions.gd")

## Every element in the book, in display order.
const ORDER:Array=Reactions.IDS


## Unique known element ids from a raw value, in Reactions.IDS order. Non-arrays give [].
static func clean(raw:Variant)->Array:
	if typeof(raw)!=TYPE_ARRAY:
		return []
	var seen:Dictionary={}
	for v in raw:
		if typeof(v)==TYPE_STRING and Reactions.IDS.has(v):
			seen[v]=true
	var out:Array=[]
	for id in Reactions.IDS:
		if seen.has(id):
			out.append(id)
	return out


## Known ids currently on the board, in Reactions.IDS order, each once.
static func on_board(state:Dictionary)->Array:
	var cells:Variant=state.get("cells",[])
	if typeof(cells)!=TYPE_ARRAY:
		return []
	var ids:Array=[]
	for cell in cells:
		if typeof(cell)==TYPE_DICTIONARY and not (cell as Dictionary).is_empty():
			ids.append((cell as Dictionary).get("id"))
	return clean(ids)


## Everything found so far plus everything on the board.
static func merged(found:Array,state:Dictionary)->Array:
	var all:Array=[]
	if typeof(found)==TYPE_ARRAY:
		all.append_array(found)
	all.append_array(on_board(state))
	return clean(all)


## Ids on the board that are not in found yet, in Reactions.IDS order.
static func newly_found(found:Array,state:Dictionary)->Array:
	var have:Array=clean(found)
	var out:Array=[]
	for id in on_board(state):
		if not have.has(id):
			out.append(id)
	return out


## Short ASCII line describing how an element is made. Empty for unknown ids.
static func recipe(id:String)->String:
	if Reactions.BASE.has(id):
		return "Arrives on the board"
	for key in Reactions.PAIRS.keys():
		if String(Reactions.PAIRS[key])==id:
			var names:Array=[]
			for part in String(key).split("|"):
				names.append(Reactions.name_of(part))
			names.sort()
			return "%s + %s" % [names[0],names[1]]
	for prev in Reactions.LADDER.keys():
		if String(Reactions.LADDER[prev])==id:
			return "Two %ss" % Reactions.name_of(String(prev))
	return ""


## Progress line such as "3 of 16 forged".
static func count_text(found:Array)->String:
	return "%d of %d forged" % [clean(found).size(),Reactions.IDS.size()]
