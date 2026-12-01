extends "res://scripts/ui.gd"
const R=preload("res://scripts/rules.gd")
var index=0
var selected=0
var a: Array=R.blank(R.PUZZLES[0])
var history: Array=[]
var note="Solve a clue to reveal part of the passage."
func _ready() -> void:
    setup()
    var s=read_data()
    var i=s.get("level",-1)
    if (i is int or i is float) and i>=0 and i<R.PUZZLES.size() and s.get("a") is Array and R.valid(R.PUZZLES[int(i)],s["a"]):
        index=int(i)
        a=s["a"]
    render()
func persist() -> void:
    save_data({"level":index,"a":a})
func level(i: int) -> void:
    index=posmod(i,R.PUZZLES.size())
    selected=0
    a=R.blank(R.PUZZLES[index])
    history.clear()
    note="New passage."
    persist()
    render()
func pick(i: int) -> void:
    selected=i
    render()
func type_letter(c: String) -> void:
    var limit=R.PUZZLES[index]["items"][selected]["answer"].length()
    if c!="" and a[selected].length()>=limit:
        note="This answer is full. Use backspace or clear."
        render()
        return
    history.append(a.duplicate())
    if c=="":
        a[selected]=a[selected].substr(0,maxi(0,a[selected].length()-1))
    else:
        a[selected]+=c
    if R.complete(R.PUZZLES[index],a):
        note="Passage revealed. All clues agree!"
    else:
        note="Letters linked to the passage."
    persist()
    render()
func undo() -> void:
    if not history.is_empty():
        a=history.pop_back()
        persist()
        note="Undone."
        render()
func clear_answer() -> void:
    history.append(a.duplicate())
    a[selected]=""
    persist()
    render()
func check_answers() -> void:
    note="Solved!" if R.complete(R.PUZZLES[index],a) else "Review the clues and the revealed passage."
    render()
func render() -> void:
    clear()
    var p=R.PUZZLES[index]
    header("Acrostic Notes","Passage %d/%d · original mini puzzle" % [index+1,R.PUZZLES.size()],render)
    var nav=row(page)
    btn(nav,"Daily",func(): level(int(Time.get_unix_time_from_system()/86400)))
    btn(nav,"Restart",func(): level(index))
    label(page,R.reveal(p,a),24)
    for i in range(p["items"].size()):
        var item=p["items"][i]
        var slots=a[i]+"·".repeat(item["answer"].length()-a[i].length())
        label(page,"%d. %s (%d)" % [i+1,item["clue"],item["answer"].length()],18)
        var positions: Array[String]=[]
        for position_index in item["positions"]:
            positions.append(str(position_index+1))
        label(page,"Passage positions: "+", ".join(positions),15)
        btn(page,slots,func(): pick(i),true,selected==i,22)
    label(page,"Answer %d" % (selected+1),20)
    var keys=grid(page,6)
    for c in R.LETTERS:
        btn(keys,c,func(): type_letter(c),true,false,20)
    var editing=row(page)
    btn(editing,"Backspace",func(): type_letter(""),a[selected]!="",false,16)
    btn(editing,"Clear",clear_answer,a[selected]!="",false,16)
    btn(editing,"Undo",undo,not history.is_empty(),false,16)
    label(page,note)
    var actions=row(page)
    btn(actions,"Check",check_answers)
    btn(actions,"Next",func(): level(index+1),R.complete(p,a))
