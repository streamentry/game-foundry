extends SceneTree
## Settings validation, text size cycle and the debug autoplay request parser.
const Settings=preload("res://scripts/settings.gd")

const TEST_PATH:String="user://spark-and-ore_settings_check.json"

var checks:int=0
var failures:int=0


func expect(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("FAIL: "+what)


func _initialize()->void:
	call_deferred("_run")


func _run()->void:
	if FileAccess.file_exists(TEST_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))
	var defaults:Dictionary={"reduced_motion":false,"text_scale":1.0,"high_contrast":false}
	expect(Settings.parse(null)==defaults,"missing data gives the defaults")
	expect(Settings.parse([1,2])==defaults,"a non-dictionary gives the defaults")
	expect(Settings.parse({"reduced_motion":true})=={"reduced_motion":true,"text_scale":1.0,"high_contrast":false},
		"an old settings file without text size loads at 100%")
	expect(Settings.parse({"reduced_motion":true,"text_scale":1.5})["high_contrast"]==false,
		"an old settings file without high contrast loads with it off")
	expect(Settings.parse({"high_contrast":"yes"})["high_contrast"]==false,"high contrast must be a true boolean")
	expect(Settings.parse({"high_contrast":1})["high_contrast"]==false,"a number is not a high contrast flag")
	expect(Settings.parse({"high_contrast":true})["high_contrast"]==true,"high contrast true is kept")
	expect(float(Settings.parse({"text_scale":2.0})["text_scale"])==1.0,"a text size outside 100/125/150 falls back to 100%")
	expect(float(Settings.parse({"text_scale":"big"})["text_scale"])==1.0,"a text size that is not a number falls back to 100%")
	expect(float(Settings.parse({"text_scale":1.25})["text_scale"])==1.25,"125% is kept")
	expect(float(Settings.parse({"text_scale":1})["text_scale"])==1.0,"a whole-number 1 is accepted as 100%")
	expect(Settings.parse({"reduced_motion":"yes"})["reduced_motion"]==false,"reduce motion must be a true boolean")
	expect(Settings.next_scale(1.0)==1.25 and Settings.next_scale(1.25)==1.5 and Settings.next_scale(1.5)==1.0,
		"text size cycles 100 -> 125 -> 150 -> 100")
	expect(Settings.label_for(1.25)=="Text size 125%","button label shows the percentage")

	expect(Settings.save_settings({"reduced_motion":true,"text_scale":1.5},TEST_PATH),"settings save")
	expect(Settings.load_settings(TEST_PATH)=={"reduced_motion":true,"text_scale":1.5,"high_contrast":false},"settings round trip")
	expect(Settings.save_settings({"reduced_motion":false,"text_scale":1.0,"high_contrast":true},TEST_PATH),"settings save with high contrast")
	expect(Settings.load_settings(TEST_PATH)["high_contrast"]==true,"high contrast round trip")
	expect(Settings.save_settings({"reduced_motion":false,"text_scale":1.0,"high_contrast":"yes"},TEST_PATH),"settings save with a non-bool flag")
	expect(Settings.load_settings(TEST_PATH)["high_contrast"]==false,"a non-bool high contrast saves as off")
	var file:=FileAccess.open(TEST_PATH,FileAccess.WRITE)
	file.store_string("{not json")
	file.close()
	expect(Settings.load_settings(TEST_PATH)==defaults,"a corrupt settings file loads the defaults")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))
	expect(Settings.load_settings(TEST_PATH)==defaults,"a missing settings file loads the defaults")

	expect(Settings.autoplay_request(true,"")==0,"autoplay: empty variable is off")
	expect(Settings.autoplay_request(true,"abc")==0,"autoplay: text is off")
	expect(Settings.autoplay_request(true,"0")==0 and Settings.autoplay_request(true,"-2")==0,"autoplay: zero or negative is off")
	expect(Settings.autoplay_request(true,"3")==3,"autoplay: a positive integer is the move count")
	expect(Settings.autoplay_request(true,"100000")==Settings.AUTOPLAY_MAX,"autoplay: the count is capped")
	expect(Settings.autoplay_request(false,"5")==0,"autoplay: never active outside debug builds")

	print("Settings: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
