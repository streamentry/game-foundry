extends RefCounted
## Display settings in user://spark-and-ore_settings.json. Loading validates
## every field; a missing or odd value falls back to its default (reduce motion
## off, text 100%, high contrast off). Old files without "text_scale" or
## "high_contrast" therefore load with those defaults.

const PATH:String="user://spark-and-ore_settings.json"
const SCALES:Array=[1.0,1.25,1.5]
const AUTOPLAY_MAX:int=200


static func defaults()->Dictionary:
	return {"reduced_motion":false,"text_scale":1.0,"high_contrast":false}


## One of SCALES, or 1.0 for anything else.
static func valid_scale(value:Variant)->float:
	if typeof(value)!=TYPE_FLOAT and typeof(value)!=TYPE_INT:
		return 1.0
	var number:float=float(value)
	for option in SCALES:
		if absf(float(option)-number)<0.001:
			return float(option)
	return 1.0


## Button text for a text size, e.g. "Text size 125%".
static func label_for(scale:float)->String:
	return "Text size %d%%" % roundi(valid_scale(scale)*100.0)


## The next text size in the cycle 100 -> 125 -> 150 -> 100.
static func next_scale(current:float)->float:
	var index:int=0
	for i in range(SCALES.size()):
		if absf(float(SCALES[i])-current)<0.001:
			index=i
	return float(SCALES[(index+1)%SCALES.size()])


## Validated settings from parsed JSON data.
static func parse(data:Variant)->Dictionary:
	var out:Dictionary=defaults()
	if typeof(data)!=TYPE_DICTIONARY:
		return out
	var d:Dictionary=data
	var reduced:Variant=d.get("reduced_motion",false)
	out["reduced_motion"]=typeof(reduced)==TYPE_BOOL and bool(reduced)
	out["text_scale"]=valid_scale(d.get("text_scale",1.0))
	var contrast:Variant=d.get("high_contrast",false)
	out["high_contrast"]=typeof(contrast)==TYPE_BOOL and bool(contrast)
	return out


static func load_settings(path:String=PATH)->Dictionary:
	if not FileAccess.file_exists(path):
		return defaults()
	var file:=FileAccess.open(path,FileAccess.READ)
	if file==null:
		return defaults()
	var parser:=JSON.new()
	if parser.parse(file.get_as_text())!=OK:
		return defaults()
	return parse(parser.data)


static func save_settings(settings:Dictionary,path:String=PATH)->bool:
	var file:=FileAccess.open(path,FileAccess.WRITE)
	if file==null:
		return false
	file.store_string(JSON.stringify({"reduced_motion":typeof(settings["reduced_motion"])==TYPE_BOOL and bool(settings["reduced_motion"]),
		"text_scale":valid_scale(settings["text_scale"]),
		"high_contrast":typeof(settings.get("high_contrast",false))==TYPE_BOOL and bool(settings.get("high_contrast",false))}))
	file.close()
	return true


## Number of debug autoplay moves requested by QA_AUTOPLAY, or 0. Only debug
## builds ever autoplay, and only when the variable is a positive integer.
static func autoplay_request(debug:bool,raw:String)->int:
	if not debug or not raw.is_valid_int():
		return 0
	return clampi(raw.to_int(),0,AUTOPLAY_MAX)
