extends "res://scripts/ui.gd"
const R = preload("res://scripts/rules.gd")
var index = 0
var selected = 0
var placed: Array = R.blank()
var undo_stack: Array = []
var note = "Choose a slot, then a word."
func _ready() -> void:
    setup()
    var s = read_data()
    var i = s.get("level",-1)
    if (i is int or i is float) and i >= 0 and i < R.LEVELS.size() and s.get("placed") is Array and not R.board(R.LEVELS[int(i)],s["placed"]).is_empty():
        index = int(i)
        placed = s["placed"]
    render()
func persist() -> void:
    save_data({"level":index,"placed":placed})
func level(i: int) -> void:
    index = posmod(i,R.LEVELS.size())
    selected = 0
    placed = R.blank()
    undo_stack.clear()
    note = "Fresh puzzle."
    persist()
    render()
func select_slot(i: int) -> void:
    selected = i
    render()
func put(i: int) -> void:
    var a = placed.duplicate()
    a[selected] = i
    if R.board(R.LEVELS[index],a).is_empty():
        note = "That word conflicts or is already used."
    else:
        undo_stack.append(placed.duplicate())
        placed = a
        note = "Solved! Every crossing agrees." if R.complete(R.LEVELS[index],placed) else "Placed."
        for k in range(4):
            if placed[k] == -1:
                selected = k
                break
        persist()
    render()
func erase() -> void:
    undo_stack.append(placed.duplicate())
    placed[selected] = -1
    note = "Slot cleared."
    persist()
    render()
func undo() -> void:
    if not undo_stack.is_empty():
        placed = undo_stack.pop_back()
        note = "Undone."
        persist()
        render()
func render() -> void:
    clear()
    var data = R.LEVELS[index]
    header("Daily Fill-In","Puzzle %d / %d · all words used once" % [index+1,R.LEVELS.size()],render)
    var nav = row(page)
    btn(nav,"Daily",func(): level(int(Time.get_unix_time_from_system()/86400)))
    btn(nav,"Restart",func(): level(index))
    var g = grid(page,5)
    var b = R.board(data,placed)
    for p in range(25):
        var slot = -1
        for k in range(4):
            if p in R.SLOTS[k]:
                slot = k
                if k == selected:
                    break
        var v = b[p] if b[p] != "" else ("·" if slot >= 0 else "■")
        btn(g,v,func(): select_slot(slot),slot >= 0,p in R.SLOTS[selected],24)
    var choices = grid(page,2)
    for k in range(4):
        btn(choices,"Across" if k == 0 else "Down %d" % k,func(): select_slot(k),true,k==selected)
    label(page,"Word bank")
    var bank = grid(page,2)
    for i in range(4):
        btn(bank,data["words"][i],func(): put(i),not (i in placed) or placed[selected]==i)
    label(page,note)
    var r = row(page)
    btn(r,"Clear",erase,placed[selected]>=0)
    btn(r,"Undo",undo,not undo_stack.is_empty())
    btn(r,"Next",func(): level(index+1),R.complete(data,placed))
