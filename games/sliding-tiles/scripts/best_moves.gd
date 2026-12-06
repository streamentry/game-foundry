extends RefCounted
## Personal best slide count per board, kept only on this device (user://best_moves.json).
## Pure file logic with no scene and no network. A key is the board's key: the journey
## board index as text, or today's daily key. A stored best is only ever lowered.

const FILE_PATH:String="user://best_moves.json"
const MAX_MOVES:float=1000000.0

static func load_all(path:String=FILE_PATH)->Dictionary:
    var result:Dictionary={}
    if not FileAccess.file_exists(path):return result
    var file:=FileAccess.open(path,FileAccess.READ)
    if file==null:return result
    var parser:=JSON.new()
    if parser.parse(file.get_as_text())!=OK:return result
    if typeof(parser.data)!=TYPE_DICTIONARY:return result
    var raw:Dictionary=parser.data
    for key in raw:
        var value:Variant=raw[key]
        if typeof(key)!=TYPE_STRING or typeof(value) not in [TYPE_INT,TYPE_FLOAT]:continue
        var n:float=float(value)
        if not is_finite(n) or floorf(n)!=n or n<1.0 or n>MAX_MOVES:continue
        result[key]=int(n)
    return result

static func best(key:String,path:String=FILE_PATH)->int:
    return int(load_all(path).get(key,0))

## Stores `count` if it beats the saved best. Returns {"best": int, "improved": bool}.
static func record(key:String,count:int,path:String=FILE_PATH)->Dictionary:
    if count<1:return {"best":best(key,path),"improved":false}
    var saved:Dictionary=load_all(path)
    var old:int=int(saved.get(key,0))
    var improved:bool=old==0 or count<old
    var newbest:int=count if old==0 else mini(old,count)
    saved[key]=newbest
    var file:=FileAccess.open(path,FileAccess.WRITE)
    if file==null:
        push_warning("Best moves could not be saved: %s"%str(FileAccess.get_open_error()))
    else:
        file.store_string(JSON.stringify(saved))
        file.close()
    return {"best":newbest,"improved":improved}

static func clear(path:String=FILE_PATH)->void:
    if FileAccess.file_exists(path):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
