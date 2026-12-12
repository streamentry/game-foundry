extends SceneTree
const Factory=preload("res://scripts/level_factory.gd")
const Rules=preload("res://scripts/rules.gd")
const Progress=preload("res://scripts/progress.gd")
const DailyBoard=preload("res://scripts/daily_board.gd")
var checks:int=0
var failures:int=0

func expect(ok:bool,message:String)->void:
    checks+=1
    if not ok:
        failures+=1
        push_error("FAIL: "+message)

func _initialize()->void:
    var watchdog:SceneTreeTimer=create_timer(25.0)
    watchdog.timeout.connect(_watchdog)
    call_deferred("_run")

func _watchdog()->void:
    push_error("Word check watchdog: UI playthrough did not exit; inspect preceding runtime error")
    quit(1)

func _clear_save()->void:
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))

func _run()->void:
    DailyBoard.clear_all()
    _clear_save()
    var packed:PackedScene=load("res://scenes/main.tscn")
    expect(packed!=null,"project scene loads")
    if packed==null:
        quit(1)
        return
    var app=packed.instantiate()
    root.add_child(app)
    await process_frame

    # Not a word yet: a wrong vowel in a full phrase is named, marked and announced.
    var board:Dictionary=app.level
    var answer:Array=Factory.reference_solution(0)
    var bad_entries:Array=[]
    for slot in range(answer.size()):
        for value in range(1,6):
            if value==int(answer[slot]):continue
            var candidate:Array=answer.duplicate()
            candidate[slot]=value
            if not Rules.unaccepted_words(board,candidate).is_empty():
                bad_entries=candidate
                break
        if not bad_entries.is_empty():break
    expect(not bad_entries.is_empty(),"board 0 has one wrong vowel that makes a word not accepted")
    app._restart()
    for i in range(bad_entries.size()):
        app._set_entry(i,int(bad_entries[i]))
    var bad_word:int=Rules.unaccepted_words(board,bad_entries)[0]
    expect(app.feedback.text.contains("not on the word list"),"wrong word names the not-on-list message")
    expect(bool(app.word_marks[bad_word].get_meta("_unaccepted",false)),"bad word row carries the mark")
    var other_marked:bool=false
    for i in range(app.word_marks.size()):
        if i!=bad_word and bool(app.word_marks[i].get_meta("_unaccepted",false)):other_marked=true
    expect(not other_marked,"only the bad word row is marked")
    var named:int=0
    for i in range(app.cells.size()):
        if app.cell_word_index[i]==bad_word:
            named+=1
            expect(app.cells[i].accessibility_name.contains("not a word yet"),"vowel in bad word says not a word yet")
    expect(named>0,"bad word has vowel cells")

    # Fixing the slot solves the board and clears the mark.
    var fix_slot:int=-1
    for i in range(bad_entries.size()):
        if int(bad_entries[i])!=int(answer[i]):fix_slot=i
    app._set_entry(fix_slot,int(answer[fix_slot]))
    expect(Rules.complete(board,app.state["entries"]),"fixing the vowel solves board 0")
    expect(not app.feedback.text.contains("not on the word list"),"solved board drops the not-on-list message")
    var any_marked:bool=false
    for mark in app.word_marks:
        if bool(mark.get_meta("_unaccepted",false)):any_marked=true
    expect(not any_marked,"solved board clears every mark")
    expect(not app.feedback.text.contains("another accepted phrase"),"authored solve gives no alternative note")

    # Another accepted phrase: the note names the garden's own reading.
    var alt_board:int=-1
    for b in range(1,Factory.COUNT):
        if not Rules.alternative_fill(Factory.make(b),Factory.reference_solution(b)).is_empty():
            alt_board=b
            break
    expect(alt_board>=1,"some board has another accepted fill")
    if alt_board<1:
        _finish(app)
        return
    Progress.set_level(app.state,alt_board)
    app.state["unlocked"]=alt_board+1
    app._load_level()
    var alt:Array=Rules.alternative_fill(app.level,Factory.reference_solution(alt_board))
    for i in range(alt.size()):
        app._set_entry(i,int(alt[i]))
    expect(Rules.complete(app.level,app.state["entries"]),"alternative fill is accepted by the rules")
    expect(app.feedback.text.contains("another accepted phrase"),"alternative solve names another accepted phrase")
    app._restart()
    var authored:Array=Factory.reference_solution(alt_board)
    for i in range(authored.size()):
        app._set_entry(i,int(authored[i]))
    expect(Rules.complete(app.level,app.state["entries"]),"authored answer solves the alternative board")
    expect(not app.feedback.text.contains("another accepted phrase"),"authored solve on that board gives no alternative note")
    _finish(app)

func _finish(app)->void:
    app.queue_free()
    await process_frame
    _clear_save()
    DailyBoard.clear_all()
    print("WordCheck: %d checks, %d failures"%[checks,failures])
    quit(0 if failures==0 else 1)
