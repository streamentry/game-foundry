extends SceneTree
const R=preload("res://scripts/rules.gd")
const MAIN := "res://scenes/main.tscn"
const SAVE_PATH := "user://playtest_v1.json"
const MAX_LOGGED := 20
var failures=0
var logged=0
func check(ok: bool,what: String) -> void:
    if not ok:
        failures+=1
        if logged<MAX_LOGGED:
            logged+=1
            push_error(what)
func _initialize() -> void:
    call_deferred("run")
func _delete_save() -> void:
    if FileAccess.file_exists(SAVE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
func run() -> void:
    # CI isolates XDG_DATA_HOME. This test writes a local playtest save and removes it at the end.
    # Start from a clean save so level 0 opens blank and the run is deterministic.
    _delete_save()
    await _undo_stress()
    await _old_save_compat()
    _delete_save()
    print("JOURNEY_FAILURES: ",failures)
    quit(0 if failures==0 else 1)

func _undo_stress() -> void:
    var scene=load(MAIN).instantiate()
    root.add_child(scene)
    await process_frame
    scene.level(0)
    var p=R.LEVELS[0]
    var codes: Array=[]
    for c in p["codes"]:
        if c>0 and not c in p["givens"] and not c in codes:
            codes.append(c)
    var rng=RandomNumberGenerator.new()
    rng.seed=20261202
    var stack: Array=[]
    for step in range(1000):
        # Bands: put 0.45, erase 0.15, undo 0.40.
        var roll=rng.randf()
        if roll<0.45:
            scene.choose(codes[rng.randi() % codes.size()])
            var before: Array=scene.a.duplicate()
            var hsize: int=scene.history.size()
            var letter: String=char(65+rng.randi() % 26)
            scene.put(letter)
            if scene.history.size()==hsize+1:
                stack.append(before)
        elif roll<0.60:
            scene.choose(codes[rng.randi() % codes.size()])
            var before_e: Array=scene.a.duplicate()
            var hsize_e: int=scene.history.size()
            scene.erase()
            if scene.history.size()==hsize_e+1:
                stack.append(before_e)
        else:
            if not stack.is_empty():
                var expected: Array=stack.pop_back()
                scene.undo()
                check(scene.a==expected,"step %d: undo did not restore the expected board" % step)
            else:
                var unchanged: Array=scene.a.duplicate()
                scene.undo()
                check(scene.a==unchanged,"step %d: undo with empty stack changed the board" % step)
        check(scene.history.size()==stack.size(),"step %d: history size %d differs from expected stack %d" % [step, scene.history.size(), stack.size()])
        check(R.valid(p,scene.a),"step %d: board is no longer valid" % step)
    scene.queue_free()
    await process_frame

func _old_save_compat() -> void:
    var p2=R.LEVELS[2]
    var board: Array=R.blank(p2)
    for n in range(1,27):
        if n in p2["codes"] and not n in p2["givens"] and p2["answer"][n]!="":
            board[n]=p2["answer"][n]
            break
    var writer=load(MAIN).instantiate()
    root.add_child(writer)
    await process_frame
    # Write a version-1 save in the old format, with exactly these keys.
    writer.save_data({"level": 2, "a": board, "boards": {"0": R.LEVELS[0]["answer"]}, "solved": [0], "coach": 3, "reduced_motion": false})
    writer.queue_free()
    await process_frame
    var scene=load(MAIN).instantiate()
    root.add_child(scene)
    await process_frame
    check(scene.index==2,"old save restores level index 2 (got %d)" % scene.index)
    check(scene.solved.has(0),"old save restores solved level 0")
    check(scene.boards.has("0"),"old save restores boards entry \"0\"")
    check(scene.a==board,"old save restores the saved board on level 2")
    scene.queue_free()
    await process_frame
