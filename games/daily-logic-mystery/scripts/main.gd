extends "res://scripts/ui.gd"
const R = preload("res://scripts/rules.gd")
var index = 0
var a: Array = R.blank()
var history: Array = []
var note = "Read the clues and make your deductions."
func _ready() -> void:
    setup()
    var s = read_data()
    var i = s.get("level",-1)
    if (i is int or i is float) and i>=0 and i<R.CASES.size() and s.get("a") is Array and R.valid(s["a"]):
        index=int(i)
        a=s["a"]
    render()
func persist() -> void:
    save_data({"level":index,"a":a})
func level(i: int) -> void:
    index=posmod(i,R.CASES.size())
    a=R.blank()
    history.clear()
    note="Fresh case."
    persist()
    render()
func choose(g: int,p: int,v: int) -> void:
    history.append(a.duplicate(true))
    a=R.assign(a,g,p,v)
    note="Case solved! All clues agree." if R.complete(R.CASES[index],a) else "Deduction recorded. Review all clues."
    persist()
    render()
func undo() -> void:
    if not history.is_empty():
        a=history.pop_back()
        persist()
        note="Undone."
        render()
func render() -> void:
    clear()
    var c=R.CASES[index]
    header("Logic Mystery","Case %d/%d · %s" % [index+1,R.CASES.size(),c["title"]],render)
    var nav=row(page)
    btn(nav,"Daily",func(): level(int(Time.get_unix_time_from_system()/86400)))
    btn(nav,"Restart",func(): level(index))
    label(page,"Each person has one distinct choice from each category.",18)
    for i in range(c["text"].size()):
        label(page,"%d. %s" % [i+1,c["text"][i]],18)
    for g in range(2):
        label(page,"Evidence A" if g==0 else "Evidence B",22)
        var options=c["x"] if g==0 else c["y"]
        for p in range(3):
            label(page,c["people"][p],18)
            var cells=grid(page,3)
            for v in range(3):
                var picked=a[g][p]==v
                btn(cells,options[v]+(" ✓" if picked else ""),func(): choose(g,p,v),true,picked,15)
    label(page,note)
    var r=row(page)
    btn(r,"Undo",undo,not history.is_empty())
    btn(r,"Next case",func(): level(index+1),R.complete(c,a))
