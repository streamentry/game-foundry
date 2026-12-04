extends SceneTree
## Clue check marks (Rules.clue_report, first_mismatch_text) and the scene wording.
const Factory=preload("res://scripts/level_factory.gd")
const Rules=preload("res://scripts/rules.gd")
const Progress=preload("res://scripts/progress.gd")
const DailyBoard=preload("res://scripts/daily_board.gd")
var checks:int=0
var failures:int=0

func expect(ok:bool,what:String)->void:
    checks+=1
    if not ok:
        failures+=1
        push_error("FAIL: "+what)

func _initialize()->void:
    var watchdog:SceneTreeTimer=create_timer(60.0)
    watchdog.timeout.connect(_watchdog)
    call_deferred("_run")

func _watchdog()->void:
    push_error("Clue report test watchdog: scene check did not exit")
    quit(1)

func _states(report:Array)->Array:
    var out:Array=[]
    for item in report:out.append(str(item["state"]))
    return out

func _run()->void:
    # Board 0 "Oak Stack": foundation 2 printed, clues at 4 (9), 5 (8), 6 (5).
    var board:Dictionary=Factory.make(0)
    var blank:Array=Rules.blank(board)
    var report:Array=Rules.clue_report(board,blank)
    expect(report.size()==3,"board 0 reports its three upper clues")
    expect(_states(report)==["open","open","open"],"blank entries leave every clue open")
    expect(Rules.first_mismatch_text(board,blank)=="","blank entries have no mismatch text")
    expect(Rules.clue_report(board,[0,0,0,0])==Rules.clue_report(board,[0,0,0,0]) and _states(Rules.clue_report(board,[0,0,0,0]))==["open","open","open"],"all-zero entries leave every clue open")

    # Partial entries [2,7,0,0]: clue 4 (2+7=9) is known and matches; 5 and 6 need empty stones.
    var partial:Array=[2,7,0,0]
    report=Rules.clue_report(board,partial)
    expect(_states(report)==["match","open","open"],"partial foundation: only the clue with known stones is checked")
    expect(int(report[0]["pos"])==4 and int(report[0]["computed"])==9 and int(report[0]["printed"])==9,"clue 4 reports computed 9 for printed 9")
    expect(int(report[1]["computed"])==-1 and int(report[2]["computed"])==-1,"open clues report computed -1")

    # Entries [2,0,1,4]: clue 4 open (stone 1 empty), clue 6 known (1+4=5) and matches.
    report=Rules.clue_report(board,[2,0,1,4])
    expect(_states(report)==["open","open","match"],"clue 6 is checked once stones 2 and 3 are known")

    # Wrong foundation [2,8,1,4]: clue 4 gives 10 (printed 9), clue 5 gives 9 (printed 8), clue 6 matches.
    var wrong:Array=[2,8,1,4]
    report=Rules.clue_report(board,wrong)
    expect(_states(report)==["mismatch","mismatch","match"],"wrong foundation marks the disagreeing clues")
    expect(int(report[0]["computed"])==10,"mismatch reports what the stones make")
    var text:String=Rules.first_mismatch_text(board,wrong)
    expect(text.contains("The printed 9") and text.contains("left stone of the middle row") and text.contains("your stones make 10"),
        "first mismatch names the lowest-position clue and the computed value: '%s'"%text)

    # Reference solutions: every clue matches on all 200 boards.
    var all_match:bool=true
    var no_text:bool=true
    for index in range(Factory.COUNT):
        var puzzle:Dictionary=Factory.make(index)
        var answer:Array=Factory.reference_solution(index)
        for item in Rules.clue_report(puzzle,answer):
            if str(item["state"])!="match":all_match=false
        if Rules.first_mismatch_text(puzzle,answer)!="":no_text=false
    expect(all_match,"every printed clue matches on every authored solution (200 boards)")
    expect(no_text,"no mismatch text on any authored solution")

    # Determinism and ascending order of positions.
    expect(Rules.clue_report(board,wrong)==Rules.clue_report(board,wrong),"clue_report is deterministic")
    expect(Rules.first_mismatch_text(board,wrong)==Rules.first_mismatch_text(board,wrong),"first_mismatch_text is deterministic")
    var in_order:bool=true
    for index in range(Factory.COUNT):
        var last:int=-1
        for item in Rules.clue_report(Factory.make(index),Factory.reference_solution(index)):
            if int(item["pos"])<=last:in_order=false
            last=int(item["pos"])
    expect(in_order,"reports are sorted by position ascending")

    # Scene: a wrong full foundation on board 1 names the sum that disagrees.
    DailyBoard.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    var packed:PackedScene=load("res://scenes/main.tscn")
    expect(packed!=null,"project scene loads")
    if packed!=null:
        var app=packed.instantiate()
        root.add_child(app)
        await process_frame
        Progress.set_level(app.state,1)
        app._load_level()
        await process_frame
        var solution:Array=Factory.reference_solution(1)
        var clue_cells:Dictionary=Rules.clues(app.level)
        for i in range(4):
            if clue_cells.has(i):continue
            app._select(i)
            # Wrong digit for every free foundation stone (solution is %s).
            app._enter(int(solution[i])%9+1)
        expect(not Rules.complete(app.level,app.state["entries"]),"wrong foundation is not complete")
        expect(app.feedback.text.contains("your stones make"),"scene feedback names the sum that disagrees: '%s'"%app.feedback.text)
        expect(app.feedback.text.contains("Bottom 4/4"),"scene feedback keeps the status line")
        app.queue_free()
        await process_frame
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    print("Clue report: %d checks, %d failures"%[checks,failures])
    quit(0 if failures==0 else 1)
