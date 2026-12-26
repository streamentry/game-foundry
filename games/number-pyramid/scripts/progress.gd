extends RefCounted
const SafeFile = preload("res://scripts/safe_file.gd")
## Local offline-only, versioned and content-validated state.
const Factory=preload("res://scripts/level_factory.gd")
const Rules=preload("res://scripts/rules.gd")
const VERSION:int=1
const FILE_PATH:String="user://number_pyramid_v1.json"
const MAX_VALUE:int=9

static func fresh()->Dictionary:
    return {"version":VERSION,"level":0,"unlocked":1,
        "entries":Rules.blank(Factory.make(0))}

static func _whole(value:Variant,low:int,high:int)->bool:
    if typeof(value) not in [TYPE_INT,TYPE_FLOAT]:return false
    var n:float=float(value)
    return is_finite(n) and floorf(n)==n and n>=low and n<=high

static func validated(raw:Variant)->Dictionary:
    if typeof(raw)!=TYPE_DICTIONARY:return fresh()
    var data:Dictionary=raw
    if not _whole(data.get("version",null),VERSION,VERSION) or \
            not _whole(data.get("level",null),0,Factory.COUNT-1) or \
            not _whole(data.get("unlocked",null),1,Factory.COUNT):return fresh()
    var index:int=int(data["level"])
    if int(data["unlocked"])<index+1:return fresh()
    if not Rules.valid_entries(Factory.make(index),data.get("entries",null)):return fresh()
    var entries:Array=[]
    for v in data["entries"]:entries.append(int(v))
    var out:Dictionary={"version":VERSION,"level":index,"unlocked":int(data["unlocked"]),
        "entries":entries}
    var parked:Dictionary=_parked(data.get("parked",null),int(data["unlocked"]))
    if not parked.is_empty():out["parked"]=parked
    return out

## Stones left on other journey boards, by board index as text. Anything that is not valid is dropped.
static func _parked(raw:Variant,unlocked:int)->Dictionary:
    var out:Dictionary={}
    if typeof(raw)!=TYPE_DICTIONARY:return out
    for key in raw:
        var text:String=str(key)
        if not text.is_valid_int() or str(int(text))!=text or int(text)<0 or int(text)>=mini(unlocked,Factory.COUNT):continue
        if not Rules.valid_entries(Factory.make(int(text)),raw[key]):continue
        var stones:Array=[]
        for v in raw[key]:stones.append(int(v))
        out[text]=stones
    return out

static func load_saved()->Dictionary:
    if not FileAccess.file_exists(FILE_PATH):return fresh()
    var file:=FileAccess.open(FILE_PATH,FileAccess.READ)
    if file==null:return fresh()
    var parser:=JSON.new()
    if parser.parse(file.get_as_text())!=OK:return fresh()
    return validated(parser.data)

static func save(state:Dictionary)->bool:
    var temp:String=FILE_PATH+".tmp"
    var file:=FileAccess.open(temp,FileAccess.WRITE)
    if file==null:return false
    file.store_string(JSON.stringify(state))
    file.flush()
    file.close()
    if not SafeFile.verified(temp, JSON.stringify(state)):
        return false
    return DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),
        ProjectSettings.globalize_path(FILE_PATH))==OK

static func set_level(state:Dictionary,index:int)->void:
    var parked:Dictionary=state.get("parked",{}).duplicate(true)
    var here:Dictionary=Factory.make(int(state["level"]))
    # A board left half done keeps its stones; a finished one starts afresh, to be played again.
    if state["entries"]!=Rules.blank(here) and not Rules.complete(here,state["entries"]):
        parked[str(int(state["level"]))]=state["entries"].duplicate()
    state["level"]=clampi(index,0,Factory.COUNT-1)
    var kept:Variant=parked.get(str(int(state["level"])),null)
    parked.erase(str(int(state["level"])))
    state["entries"]=kept if kept!=null else Rules.blank(Factory.make(int(state["level"])))
    if parked.is_empty():state.erase("parked")
    else:state["parked"]=parked

static func update(state:Dictionary,index:int,value:int)->bool:
    var board:Dictionary=Factory.make(int(state["level"]))
    var empty:Array=Rules.blank(board)
    if index<0 or index>=empty.size() or value<0 or value>MAX_VALUE:return false
    if int(empty[index])!=0:return false
    var previous:int=int(state["entries"][index])
    state["entries"][index]=value
    if not Rules.valid_entries(board,state["entries"]):
        state["entries"][index]=previous
        return false
    if Rules.complete(board,state["entries"]):
        state["unlocked"]=maxi(int(state["unlocked"]),
            mini(Factory.COUNT,int(state["level"])+2))
    return true

static func can_advance(state:Dictionary)->bool:
    return int(state["level"])+1<Factory.COUNT and int(state["unlocked"])>int(state["level"])+1
