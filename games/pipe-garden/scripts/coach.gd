extends RefCounted
## Three-step first-board coach. Offline, deterministic, persisted in user://coach.json.
## Steps: 0 = turn a pipe, 1 = join the green pipes, 2 = use a hint. Done once the player
## has used a hint or solved a board while coached.

const FILE_PATH:String="user://coach.json"
const LAST_STEP:int=2

var step:int=0
var done:bool=false
var turns_in_step:int=0


static func _whole(value:Variant,low:int,high:int)->bool:
    if typeof(value) not in [TYPE_INT,TYPE_FLOAT]:return false
    var n:float=float(value)
    return is_finite(n) and floorf(n)==n and n>=low and n<=high


## Fills the fields from disk. Missing or invalid data leaves the coach at step 0, not done.
func load_from_disk()->void:
    reset_fields()
    if not FileAccess.file_exists(FILE_PATH):return
    var file:=FileAccess.open(FILE_PATH,FileAccess.READ)
    if file==null:return
    var parser:=JSON.new()
    if parser.parse(file.get_as_text())!=OK:return
    if typeof(parser.data)!=TYPE_DICTIONARY:return
    var data:Dictionary=parser.data
    var raw_step:Variant=data.get("step",null)
    var raw_done:Variant=data.get("done",null)
    if not _whole(raw_step,0,LAST_STEP) or typeof(raw_done)!=TYPE_BOOL:return
    step=int(raw_step)
    done=bool(raw_done)


func save()->bool:
    var temp:String=FILE_PATH+".tmp"
    var file:=FileAccess.open(temp,FileAccess.WRITE)
    if file==null:return false
    file.store_string(JSON.stringify({"step":step,"done":done}))
    file.flush()
    file.close()
    return DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),
        ProjectSettings.globalize_path(FILE_PATH))==OK


## Feeds one player event ("turn", "hint" or "solve") to the coach. Returns true when the
## step or the done state changed.
func advance_on(event:String,connected_gain:int=0)->bool:
    if done:return false
    var before_step:int=step
    var before_done:bool=done
    if step==0:
        if event=="turn":
            _enter_step(1)
        elif event=="solve":
            done=true
    elif step==1:
        if event=="turn":
            turns_in_step+=1
            if connected_gain>0 or turns_in_step>=3:_enter_step(2)
        elif event=="hint" or event=="solve":
            _enter_step(2)
    elif step==2:
        if event=="hint" or event=="solve":
            done=true
    var changed:bool=step!=before_step or done!=before_done
    if changed:save()
    return changed


func _enter_step(next:int)->void:
    step=next
    turns_in_step=0


## The line to show now; empty once the coach is finished.
func text()->String:
    if done:return ""
    if step==0:
        return str(TranslationServer.translate("Tap a pipe to turn it."))
    if step==1:
        return str(TranslationServer.translate("Green pipes carry water from the end piece. Join them all into one route."))
    return str(TranslationServer.translate("Stuck? Hint shows where to look."))


## "Step 1 of 3" style label; empty once the coach is finished.
func counter()->String:
    if done:return ""
    return str(TranslationServer.translate("Step %d of 3")) % [step+1]


func reset_fields()->void:
    step=0
    done=false
    turns_in_step=0


## Test helper: back to the start and no file left behind.
func reset()->void:
    reset_fields()
    for path in [FILE_PATH,FILE_PATH+".tmp"]:
        if FileAccess.file_exists(path):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
