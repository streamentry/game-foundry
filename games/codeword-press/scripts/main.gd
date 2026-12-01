extends "res://scripts/ui.gd"
const R=preload("res://scripts/rules.gd")
var index=0
var selected=0
var a: Array=R.blank(R.LEVELS[0])
var history: Array=[]
var note="Choose a code, then a letter."
func _ready() -> void:
    setup()
    var s=read_data()
    var i=s.get("level",-1)
    if (i is int or i is float) and i>=0 and i<R.LEVELS.size() and s.get("a") is Array and R.valid(R.LEVELS[int(i)],s["a"]):
        index=int(i)
        a=s["a"]
    first_code()
    render()
func first_code() -> void:
    var p=R.LEVELS[index]
    for n in p["codes"]:
        if n>0 and not n in p["givens"]:
            selected=n
            return
func persist() -> void:
    save_data({"level":index,"a":a})
func level(i: int) -> void:
    index=posmod(i,R.LEVELS.size())
    a=R.blank(R.LEVELS[index])
    history.clear()
    first_code()
    note="New cipher."
    persist()
    render()
func choose(n: int) -> void:
    selected=n
    render()
func put(c: String) -> void:
    var next=R.assign(R.LEVELS[index],a,selected,c)
    if next!=a:
        history.append(a.duplicate())
        a=next
        persist()
    note="Solved! Every code agrees." if R.complete(R.LEVELS[index],a) else "Letter assignment updated."
    render()
func undo() -> void:
    if not history.is_empty():
        a=history.pop_back()
        persist()
        note="Undone."
        render()
func render() -> void:
    clear()
    var p=R.LEVELS[index]
    header("Codeword Press","Cipher %d/%d · assisted word bank" % [index+1,R.LEVELS.size()],render)
    var nav=row(page)
    btn(nav,"Daily",func(): level(int(Time.get_unix_time_from_system()/86400)))
    btn(nav,"Restart",func(): level(index))
    var board=grid(page,5)
    for n in p["codes"]:
        var text="■" if n==0 else "%d\n%s" % [n,a[n] if a[n]!="" else "·"]
        btn(board,text,func(): choose(n),n>0,n==selected,19)
    label(page,"Word bank: "+", ".join(p["bank"]),18)
    label(page,"Code %d · %s" % [selected,"given letter" if selected in p["givens"] else "choose a letter"])
    var keys=grid(page,6)
    for c in R.LETTERS:
        btn(keys,c,func(): put(c),not selected in p["givens"],a[selected]==c,20)
    label(page,note)
    var r=row(page)
    btn(r,"Clear",func(): put(""),not selected in p["givens"])
    btn(r,"Undo",undo,not history.is_empty())
    btn(r,"Next",func(): level(index+1),R.complete(p,a))
