extends SceneTree
## Clue cells confirm themselves: a matched line gets a success edge and muted ink,
## and the row and column of the current square get a focus ring.
const Factory=preload("res://scripts/level_factory.gd")
const Progress=preload("res://scripts/progress.gd")
const PAPER:Color=Color("#F7F0E1")
const SOFT:Color=Color("#EAE1CB")
const INK:Color=Color("#27343D")
const INK_MUTED:Color=Color("#5B6670")
const SUCCESS:Color=Color("#2F6B5A")
const FOCUS:Color=Color("#2B5F8C")
const NORMAL_CONTRAST:float=4.5
var checks:int=0
var failures:int=0

func expect(ok:bool,message:String)->void:
    checks+=1
    if not ok:
        failures+=1
        push_error("FAIL: "+message)

func _initialize()->void:
    var watchdog:SceneTreeTimer=create_timer(18.0)
    watchdog.timeout.connect(_watchdog)
    call_deferred("_run")

func _watchdog()->void:
    push_error("Clue state test watchdog: UI playthrough did not exit; inspect preceding runtime error")
    quit(1)

func _box(button:Button)->StyleBoxFlat:
    return button.get_theme_stylebox("disabled") as StyleBoxFlat

func _linear(v:float)->float:
    return v/12.92 if v<=0.03928 else pow((v+0.055)/1.055,2.4)

func _luminance(c:Color)->float:
    return 0.2126*_linear(c.r)+0.7152*_linear(c.g)+0.0722*_linear(c.b)

func _contrast(a:Color,b:Color)->float:
    var hi:float=maxf(_luminance(a),_luminance(b))
    var lo:float=minf(_luminance(a),_luminance(b))
    return (hi+0.05)/(lo+0.05)

func _has_focus_ring(button:Button)->bool:
    var box:StyleBoxFlat=_box(button)
    return box.border_color==FOCUS and box.border_width_left==2 and box.border_width_top==2 \
        and box.border_width_right==2 and box.border_width_bottom==2

func _run()->void:
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    if FileAccess.file_exists("user://settings.json"):  # tap mode starts as Cycle
        DirAccess.remove_absolute(ProjectSettings.globalize_path("user://settings.json"))
    var packed:PackedScene=load("res://scenes/main.tscn")
    expect(packed!=null,"project scene loads")
    if packed==null:
        quit(1)
        return
    var app=packed.instantiate()
    root.add_child(app)
    await process_frame
    var n:int=int(app.level["size"])
    expect(n==5,"first board is 5x5")
    expect(app.row_clues.size()==n and app.col_clues.size()==n,"every row and column clue is tracked")
    expect(app.current_cell==-1,"no square is current before a tap")
    var answer:Array=Factory.reference_solution(0)
    for col in range(n):
        expect(app._set_entry(col,int(answer[col])),"reference mark %d is accepted" % col)
    var row0:StyleBoxFlat=_box(app.row_clues[0])
    expect(row0.bg_color==PAPER,"matched row clue uses paper background")
    expect(row0.border_color==SUCCESS and row0.border_width_right==3,"matched row clue shows a 3 px success edge on the board side")
    expect(app.row_clues[0].get_theme_color("font_disabled_color")==INK_MUTED,"matched clue ink is muted")
    var entries:Array=app._entries()
    for i in range(n):
        expect((_box(app.row_clues[i]).bg_color==PAPER)==app._line_done(entries,i,false),
            "row clue %d style follows whether its line matches" % i)
        expect((_box(app.col_clues[i]).bg_color==PAPER)==app._line_done(entries,i,true),
            "column clue %d style follows whether its line matches" % i)
    app._undo()
    expect(_box(app.row_clues[0]).bg_color==SOFT,"Undo returns the row clue to its normal style")
    expect(_box(app.row_clues[0]).border_width_right==1,"normal clue keeps a 1 px border")
    app._tap(7)
    expect(app.current_cell==7,"tap records the current square")
    expect(_has_focus_ring(app.row_clues[1]),"row of the current square has a focus ring")
    expect(_has_focus_ring(app.col_clues[2]),"column of the current square has a focus ring")
    expect(not _has_focus_ring(app.row_clues[0]),"a line that is not current has no focus ring")
    expect(not _has_focus_ring(app.col_clues[0]),"another column is not marked current")
    for clue in app.row_clues+app.col_clues:
        expect(int(clue.get_theme_font_size("font_size"))>=16,"clue text is at least 16 px")
    var contrast:float=_contrast(INK_MUTED,PAPER)
    expect(contrast>=NORMAL_CONTRAST,"muted clue ink on paper reaches 4.5:1 (got %.2f)" % contrast)
    expect(_contrast(INK,SOFT)>=NORMAL_CONTRAST,"clue ink on soft clue background reaches 4.5:1")
    app.queue_free()
    await process_frame
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    print("Clue state: %d checks, %d failures"%[checks,failures])
    quit(0 if failures==0 else 1)
