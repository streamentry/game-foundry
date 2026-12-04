extends RefCounted
## First-board coach: three steps that advance on the real actions they teach.
## Pure step machine plus a tiny save that remembers the coach is finished.
const FILL:int=0
const CROSS:int=1
const MATCH:int=2
const DONE:int=3
const PATH:String="user://coach.json"

## The step after an event. Events: "filled", "crossed", "solved", "dismissed", "left".
## Solving, dismissing or leaving the first board finishes the coach from any step.
static func step_after(step:int,event:String)->int:
    if step==DONE:return DONE
    if event=="solved" or event=="dismissed" or event=="left":return DONE
    if step==FILL and event=="filled":return CROSS
    if event=="crossed" and (step==FILL or step==CROSS):return MATCH
    return step

## Card text for a step. Empty once the coach is done.
static func text(step:int)->String:
    if step==FILL:
        return _t("Step 1 of 3: Tap a square to fill it.")
    if step==CROSS:
        return _t("Step 2 of 3: Tap a filled square again to cross it out as empty.")
    if step==MATCH:
        return _t("Step 3 of 3: Make every row and column match its numbers.")
    return ""

static func load_done()->bool:
    if not FileAccess.file_exists(PATH):return false
    var data:Variant=JSON.parse_string(FileAccess.get_file_as_string(PATH))
    return typeof(data)==TYPE_DICTIONARY and (data as Dictionary).get("done",false)==true

static func save_done()->bool:
    var file:=FileAccess.open(PATH,FileAccess.WRITE)
    if file==null:return false
    file.store_string(JSON.stringify({"done":true}))
    file.close()
    return true

static func _t(text_value:String)->String:
    return str(TranslationServer.translate(text_value))
