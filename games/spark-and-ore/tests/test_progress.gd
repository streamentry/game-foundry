extends SceneTree
## Save round trip, atomic write, and rejection of tampered or corrupt data.
const Rules=preload("res://scripts/rules.gd")
const Progress=preload("res://scripts/progress.gd")
const ForgeBook=preload("res://scripts/forge_book.gd")

var checks:int=0
var failures:int=0


func expect(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("FAIL: "+what)


func _wipe()->void:
	for suffix in ["",".tmp"]:
		var path:String=Progress.FILE_PATH+suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _write_text(text:String)->void:
	var file:=FileAccess.open(Progress.FILE_PATH,FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _initialize()->void:
	_wipe()
	var empty:Dictionary=Progress.load_saved()
	expect(empty["best"]==0 and not Rules.validated(empty["game"]).is_empty(),"missing file gives a fresh valid game")

	var game:Dictionary=Progress.fresh_game(99)
	expect(Progress.save(game,42),"save succeeds")
	expect(not FileAccess.file_exists(Progress.FILE_PATH+".tmp"),"temp file renamed away, no leftover")
	var loaded:Dictionary=Progress.load_saved()
	expect(int(loaded["best"])==42,"best score round trips")
	expect(var_to_str(loaded["game"])==var_to_str(game),"game state round trips exactly")

	var moved:Dictionary=game
	for d in range(4):
		var step:Dictionary=Rules.apply_move(moved,d)
		if bool(step["changed"]):
			moved=step["state"]
			break
	Progress.save(moved,int(moved["score"]))
	expect(var_to_str(Progress.load_saved()["game"])==var_to_str(moved),"mid-game state resumes exactly")

	_write_text("{not json")
	var corrupt:Dictionary=Progress.load_saved()
	expect(int(corrupt["best"])==0 and not Rules.validated(corrupt["game"]).is_empty(),"corrupt JSON falls back to a fresh game")

	var payload:Variant=JSON.parse_string(JSON.stringify({"version":VERSION_OK(),"best":7,"game":game}))
	expect(int(Progress.parse_payload(payload)["best"])==7,"well-formed payload accepted")

	var unknown:Dictionary=JSON.parse_string(JSON.stringify({"version":1,"best":7,"game":game}))
	for i in range(16):
		if (unknown["game"]["cells"][i] as Dictionary).is_empty():
			unknown["game"]["cells"][i]={"id":"dragon","age":0}
			break
	expect(int(Progress.parse_payload(unknown)["best"])==0,"unknown element id resets to fresh")

	var negative:Dictionary=JSON.parse_string(JSON.stringify({"version":1,"best":7,"game":game}))
	for i in range(16):
		if not (negative["game"]["cells"][i] as Dictionary).is_empty():
			negative["game"]["cells"][i]["age"]=-2
			break
	expect(int(Progress.parse_payload(negative)["best"])==0,"negative age resets to fresh")

	var wrong_version:Dictionary=JSON.parse_string(JSON.stringify({"version":2,"best":7,"game":game}))
	expect(int(Progress.parse_payload(wrong_version)["best"])==0,"unknown save version resets to fresh")

	var bad_best:Dictionary=JSON.parse_string(JSON.stringify({"version":1,"best":-5,"game":game}))
	expect(int(Progress.parse_payload(bad_best)["best"])==0,"negative best rejected")

	var stale_steam:Dictionary=JSON.parse_string(JSON.stringify({"version":1,"best":3,"game":game}))
	stale_steam["game"]["cells"][0]={"id":"steam","age":9}
	expect(int(Progress.parse_payload(stale_steam)["best"])==0,"impossible steam timer rejected")

	_write_text(JSON.stringify({"version":1,"best":5,"game":{"size":4}}))
	expect(int(Progress.load_saved()["best"])==0,"file with partial game falls back to fresh")

	var found_in:Array=["steel","wood"]
	Progress.save(game,42,found_in)
	var with_found:Dictionary=Progress.load_saved()
	expect(var_to_str(with_found["found"])==var_to_str(ForgeBook.merged(found_in,game)),"found round trips through save and load")

	_write_text(JSON.stringify({"version":1,"best":7,"game":game}))
	var old_save:Dictionary=Progress.load_saved()
	expect(var_to_str(old_save["found"])==var_to_str(ForgeBook.on_board(game)),"old save without found derives it from the board")
	expect(int(old_save["best"])==7,"old save without found keeps its best")

	_write_text(JSON.stringify({"version":1,"best":7,"game":game,"found":["wood","dragon",5,"wood","iron",null,"iron",true]}))
	var junk:Dictionary=Progress.load_saved()
	expect(var_to_str(junk["found"])==var_to_str(ForgeBook.merged(["wood","iron"],game)),"junk found entries are dropped and duplicates removed")

	_wipe()
	expect(not bool(Progress.load_saved()["recovered"]),"missing file gives recovered false")

	_write_text("{not json")
	expect(bool(Progress.load_saved()["recovered"]),"corrupt JSON gives recovered true")

	Progress.save(game,42)
	expect(not bool(Progress.load_saved()["recovered"]),"valid save gives recovered false")

	_write_text(JSON.stringify({"version":1,"best":5,"game":{"size":4}}))
	expect(bool(Progress.load_saved()["recovered"]),"valid JSON with an invalid payload gives recovered true")

	_wipe()
	print("Progress: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func VERSION_OK()->int:
	return Progress.VERSION
