extends RefCounted
## Local, offline save: versioned JSON with an atomic temp-and-rename write.
## Loading validates everything; anything unexpected falls back to a fresh game.

const Rules=preload("res://scripts/rules.gd")
const ForgeBook=preload("res://scripts/forge_book.gd")

const VERSION:int=1
const FILE_PATH:String="user://spark-and-ore_v1.json"


static func fresh_game(seed_value:int=-1)->Dictionary:
	var used:int=seed_value if seed_value>=0 else randi()
	return Rules.new_game(used)


## Returns {"game", "best", "found", "recovered"}. recovered is true only when a save
## file exists but cannot be used. A missing file gives recovered false.
static func load_saved()->Dictionary:
	if not FileAccess.file_exists(FILE_PATH):
		return parse_payload(null)
	var file:=FileAccess.open(FILE_PATH,FileAccess.READ)
	if file==null:
		return _fallback(true)
	var parser:=JSON.new()
	if parser.parse(file.get_as_text())!=OK:
		return _fallback(true)
	return _from_data(parser.data,true)


## Invalid input gives a fresh game, best 0 and the fresh board as found.
## recovered is true only when data was given (not null) and is invalid.
static func parse_payload(data:Variant)->Dictionary:
	return _from_data(data,data!=null)


static func _from_data(data:Variant,recovered_on_fail:bool)->Dictionary:
	if typeof(data)!=TYPE_DICTIONARY:
		return _fallback(recovered_on_fail)
	var d:Dictionary=data
	if not Rules.whole(d.get("version"),VERSION,VERSION) or not Rules.whole(d.get("best"),0,Rules.MAX_COUNT):
		return _fallback(recovered_on_fail)
	var game:Dictionary=Rules.validated(d.get("game"))
	if game.is_empty():
		return _fallback(recovered_on_fail)
	return {"game":game,"best":int(d["best"]),
		"found":ForgeBook.merged(ForgeBook.clean(d.get("found",[])),game),"recovered":false}


static func _fallback(recovered:bool)->Dictionary:
	var game:Dictionary=fresh_game()
	return {"game":game,"best":0,"found":ForgeBook.on_board(game),"recovered":recovered}


static func save(game:Dictionary,best:int,found:Array=[])->bool:
	var temp:String=FILE_PATH+".tmp"
	var file:=FileAccess.open(temp,FileAccess.WRITE)
	if file==null:
		return false
	file.store_string(JSON.stringify({"version":VERSION,"best":best,"game":game,"found":ForgeBook.clean(found)}))
	file.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),
		ProjectSettings.globalize_path(FILE_PATH))==OK
