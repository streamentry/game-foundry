extends RefCounted
## Local, offline save: versioned JSON with an atomic temp-and-rename write.
## Loading validates everything; anything unexpected falls back to a fresh game.

const Rules=preload("res://scripts/rules.gd")

const VERSION:int=1
const FILE_PATH:String="user://spark-and-ore_v1.json"


static func fresh_game(seed_value:int=-1)->Dictionary:
	var used:int=seed_value if seed_value>=0 else randi()
	return Rules.new_game(used)


static func load_saved()->Dictionary:
	if not FileAccess.file_exists(FILE_PATH):
		return parse_payload(null)
	var file:=FileAccess.open(FILE_PATH,FileAccess.READ)
	if file==null:
		return parse_payload(null)
	var parser:=JSON.new()
	if parser.parse(file.get_as_text())!=OK:
		return parse_payload(null)
	return parse_payload(parser.data)


## Returns {"game": valid state, "best": int}. Invalid input gives a fresh game and best 0.
static func parse_payload(data:Variant)->Dictionary:
	var fallback:Dictionary={"game":fresh_game(),"best":0}
	if typeof(data)!=TYPE_DICTIONARY:
		return fallback
	var d:Dictionary=data
	if not Rules.whole(d.get("version"),VERSION,VERSION) or not Rules.whole(d.get("best"),0,Rules.MAX_COUNT):
		return fallback
	var game:Dictionary=Rules.validated(d.get("game"))
	if game.is_empty():
		return fallback
	return {"game":game,"best":int(d["best"])}


static func save(game:Dictionary,best:int)->bool:
	var temp:String=FILE_PATH+".tmp"
	var file:=FileAccess.open(temp,FileAccess.WRITE)
	if file==null:
		return false
	file.store_string(JSON.stringify({"version":VERSION,"best":best,"game":game}))
	file.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),
		ProjectSettings.globalize_path(FILE_PATH))==OK
