extends SceneTree
const Factory=preload("res://scripts/level_factory.gd")
var checks:int=0
var failures:int=0

func expect(ok:bool,message:String)->void:
    checks+=1
    if not ok:
        failures+=1
        push_error("FAIL: "+message)

func _initialize()->void:
    var readme:String=FileAccess.get_file_as_string("res://README.md")
    var design:String=FileAccess.get_file_as_string("res://DESIGN.md")
    expect(readme.length()>0,"README.md is readable")
    expect(design.length()>0,"DESIGN.md is readable")
    expect(readme.contains(str(Factory.COUNT)+" original boards"),"README states "+str(Factory.COUNT)+" original boards")
    expect(not readme.contains("60 original"),"README does not state the old 60-board count")
    expect(readme.contains("6 to 26"),"README states solution depths from 6 to 26 moves")
    expect(not readme.contains("28 moves"),"README does not state the old 28-move maximum")
    expect(design.contains(str(Factory.COUNT)+" authored"),"DESIGN states "+str(Factory.COUNT)+" authored starts")
    print("Docs truth: %d checks, %d failures"%[checks,failures])
    quit(1 if failures>0 else 0)
