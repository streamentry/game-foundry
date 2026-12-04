extends RefCounted
## Turn count, neatest-route par and best turns per board. Static only; the best turns
## live in user://pipe_records.json as {"version":1,"best":{"<key>":turns}}.
const Factory=preload("res://scripts/level_factory.gd")
const Hints=preload("res://scripts/hints.gd")
const FILE_PATH:String="user://pipe_records.json"
const VERSION:int=1
const MAX_TURNS:int=9999


static func _whole(value:Variant,low:int,high:int)->bool:
    if typeof(value) not in [TYPE_INT,TYPE_FLOAT]:return false
    var n:float=float(value)
    return is_finite(n) and floorf(n)==n and n>=low and n<=high


## Fewest presses that turn the board's initial pipes into the reference route.
static func par(index:int)->int:
    var board:Dictionary=Factory.make(index)
    var solution:Array=Factory.reference_solution(index)
    var types:Array=board["types"]
    var initial:Array=board["initial"]
    var total:int=0
    for i in range(types.size()):
        total+=Hints.turns_needed(str(types[i]),int(initial[i]),int(solution[i]))
    return total


## Only string keys with whole-number turns in 1..MAX_TURNS survive; anything else is dropped.
static func load_best()->Dictionary:
    var result:Dictionary={}
    if not FileAccess.file_exists(FILE_PATH):return result
    var file:=FileAccess.open(FILE_PATH,FileAccess.READ)
    if file==null:return result
    var parser:=JSON.new()
    if parser.parse(file.get_as_text())!=OK:return result
    if typeof(parser.data)!=TYPE_DICTIONARY:return result
    var data:Dictionary=parser.data
    var raw_best:Variant=data.get("best",null)
    if typeof(raw_best)!=TYPE_DICTIONARY:return result
    var best_map:Dictionary=raw_best
    for key in best_map.keys():
        if typeof(key)!=TYPE_STRING:continue
        var value:Variant=best_map[key]
        if _whole(value,1,MAX_TURNS):
            result[key]=int(value)
    return result


static func best(key:String)->int:
    return int(load_best().get(key,0))


## Stores `turns` only when it beats the saved best (or there is none). True when it became the new best.
static func record(key:String,turns:int)->bool:
    if turns<1 or turns>MAX_TURNS:return false
    var best_map:Dictionary=load_best()
    var previous:int=int(best_map.get(key,0))
    if previous>0 and turns>=previous:return false
    best_map[key]=turns
    return _save(best_map)


static func _save(best_map:Dictionary)->bool:
    var temp:String=FILE_PATH+".tmp"
    var file:=FileAccess.open(temp,FileAccess.WRITE)
    if file==null:return false
    file.store_string(JSON.stringify({"version":VERSION,"best":best_map}))
    file.flush()
    file.close()
    return DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),
        ProjectSettings.globalize_path(FILE_PATH))==OK


## Test helper: removes the records file.
static func clear_all()->void:
    for path in [FILE_PATH,FILE_PATH+".tmp"]:
        if FileAccess.file_exists(path):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


static func solved_line(turns:int,par_turns:int)->String:
    if turns<=par_turns:
        return str(TranslationServer.translate("Solved in %d turns, the neatest route.")) % [turns]
    return str(TranslationServer.translate("Solved in %d turns. The neatest route takes %d.")) % [turns,par_turns]


static func best_line(best_turns:int)->String:
    if best_turns<=0:return ""
    return str(TranslationServer.translate("Your best here: %d turns.")) % [best_turns]
