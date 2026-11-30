extends "res://scripts/ui.gd"
const R=preload("res://scripts/rules.gd")
const PACK_START=24
var index=0
var selected=0
var placed: Array=R.blank()
var undo_stack: Array=[]
var solved: Array=[]
var boards: Dictionary={}
var assisted: Array=[]
var focus_mode=false
var note="Choose a word that fits the green slot."
var show_library=false
var help_open=false
func puzzle() -> Dictionary:
    return R.catalog()[index]
func _ready() -> void:
    setup()
    var s=read_data()
    var i=s.get("level",-1)
    if (i is int or i is float) and i==int(i) and i>=0 and i<R.catalog().size():
        index=int(i)
    if s.get("boards") is Dictionary:
        for k in s["boards"]:
            if not String(k).is_valid_int():
                continue
            var n=int(k)
            var a=s["boards"][k]
            if n>=0 and n<R.catalog().size() and a is Array and not R.board(R.catalog()[n],a).is_empty():
                boards[str(n)]=a
    if s.get("placed") is Array and not R.board(puzzle(),s["placed"]).is_empty() and not boards.has(str(index)):
        boards[str(index)]=s["placed"]
    if s.get("solved") is Array:
        for n in s["solved"]:
            if (n is int or n is float) and n==int(n) and n>=0 and n<R.catalog().size() and not int(n) in solved:
                solved.append(int(n))
    if s.get("assisted") is Array:
        for n in s["assisted"]:
            if (n is int or n is float) and n==int(n) and n>=0 and n<R.catalog().size() and not int(n) in assisted:
                assisted.append(int(n))
    zoom=4 if s.get("large_text",false)==true else 0
    placed=boards.get(str(index),R.blank(puzzle())).duplicate()
    if R.complete(puzzle(),placed) and not index in solved:
        solved.append(index)
    first_empty()
    render()
func first_empty() -> void:
    selected=maxi(0,placed.find(-1))
func persist() -> void:
    boards[str(index)]=placed.duplicate()
    if R.complete(puzzle(),placed) and not index in solved:
        solved.append(index)
    save_data({"level":index,"placed":placed,"boards":boards,"solved":solved,"assisted":assisted,"large_text":zoom>0})
func level(i: int) -> void:
    persist()
    index=posmod(i,R.catalog().size())
    placed=boards.get(str(index),R.blank(puzzle())).duplicate()
    first_empty()
    undo_stack.clear()
    show_library=false
    focus_mode=false
    note="Welcome back." if placed!=R.blank(puzzle()) else "Every word belongs somewhere."
    persist()
    render()
func daily() -> void:
    var day=int(Time.get_unix_time_from_system()/86400)
    level(PACK_START+posmod(day,R.EDITIONS.size()))
func restart_puzzle() -> void:
    undo_stack.append(placed.duplicate())
    placed=R.blank(puzzle())
    first_empty()
    note="Fresh page. You can undo the restart."
    persist()
    render()
func select_slot(i: int) -> void:
    if i>=0 and i<placed.size():
        selected=i
        render()
func put(i: int) -> void:
    var a=placed.duplicate()
    a[selected]=i
    if R.board(puzzle(),a).is_empty():
        note="A crossing letter disagrees, or that word is already used."
    elif a!=placed:
        undo_stack.append(placed.duplicate())
        placed=a
        if R.complete(puzzle(),placed):
            note="Beautifully fitted. Every crossing agrees."
        else:
            note="Word placed. Find the next crossing."
            first_empty()
        persist()
    render()
func erase() -> void:
    if placed[selected]!=-1:
        undo_stack.append(placed.duplicate())
        placed[selected]=-1
        note="Slot cleared."
        persist()
    render()
func undo() -> void:
    if not undo_stack.is_empty():
        placed=undo_stack.pop_back()
        first_empty()
        note="Undone."
        persist()
        render()
func slot_name(i: int) -> String:
    var across=1 if index<PACK_START else 3
    return "Across %d" % (i+1) if i<across else "Down %d" % (i-across+1)
func hint() -> void:
    var h=R.hint(puzzle(),placed)
    if h["kind"]=="solved":
        note="All done."
    elif h["kind"]=="dead_end":
        note="The current words leave no full solution. Undo or clear an earlier word."
    else:
        selected=h["slot"]
        var options: Array[String]=[]
        for i in h["options"]:
            options.append(puzzle()["words"][i])
        note="%s: only %s fits the visible letters." % [slot_name(selected),options[0]] if h["kind"]=="forced" else "%s has %d locally fitting choices: %s. Compare the crossing letters." % [slot_name(selected),options.size(),", ".join(options)]
        if not index in assisted:
            assisted.append(index)
        persist()
    render()
func next() -> void:
    for offset in range(1,R.catalog().size()+1):
        var n=posmod(index+offset,R.catalog().size())
        if not n in solved:
            level(n)
            return
    level(index+1)
func toggle_library() -> void:
    show_library=not show_library
    render()
func toggle_help() -> void:
    help_open=not help_open
    render()
func toggle_focus() -> void:
    focus_mode=not focus_mode
    render()
func render() -> void:
    clear()
    var d=puzzle()
    var sl=R.slots(d)
    header("Daily Fill-In","THE CROSSWORD ROOM · Edition %02d" % (index+1),render)
    var nav=row(page)
    btn(nav,"Today",daily,true,false,17)
    btn(nav,"Library",toggle_library,true,show_library,17)
    btn(nav,"How to",toggle_help,true,help_open,17)
    if help_open:
        label(page,"Fit every word into the grid, once each. Shared squares must have the same letter. Pick a slot with the buttons or board, then tap a word. Clear and undo are always available.",17)
    if show_library:
        label(page,"%d / %d puzzles completed" % [solved.size(),R.catalog().size()],21)
        var library=grid(page,5)
        for i in range(R.catalog().size()):
            btn(library,str(i+1)+(" ✓" if i in solved else ""),func(): level(i),true,i==index,15)
        return
    var filled=placed.size()-placed.count(-1)
    label(page,"%s · %d/%d words placed" % ["Pocket puzzle" if index<PACK_START else "Full lattice",filled,placed.size()],18)
    var board=grid(page,5)
    board.add_theme_constant_override("h_separation",3)
    board.add_theme_constant_override("v_separation",3)
    var b=R.board(d,placed)
    var given: Array=[]
    for cell in R.given_cells(d):
        given.append(cell[0])
    for p in range(25):
        var slot=-1
        for k in range(sl.size()):
            if p in sl[k]:
                slot=k
                if k==selected:
                    break
        var txt=b[p] if b[p]!="" else ("·" if slot>=0 else "")
        var tile=btn(board,txt,func(): select_slot(slot),slot>=0,p in sl[selected],29)
        tile.custom_minimum_size=Vector2(48,58)
        if slot<0:
            tile.add_theme_stylebox_override("disabled",style(INK,INK))
        elif p in given:
            tile.add_theme_color_override("font_color",Color("#6C4930"))
            tile.tooltip_text="Given letter "+txt
        else:
            tile.tooltip_text="Cell "+str(p+1)+", "+slot_name(slot)
    label(page,"Selected: "+slot_name(selected),18)
    var choices=grid(page,3 if placed.size()==6 else 2)
    for k in range(placed.size()):
        btn(choices,slot_name(k)+(" ✓" if placed[k]!=-1 else ""),func(): select_slot(k),true,k==selected,15)
    var bank_top=row(page)
    label(bank_top,"Word bank",21)
    btn(bank_top,"Fit filter",toggle_focus,true,focus_mode,15)
    var fit=R.fits(d,placed,selected)
    var bank=grid(page,2)
    for i in range(d["words"].size()):
        var used=i in placed and placed[selected]!=i
        if focus_mode and not i in fit and not used:
            continue
        var text=d["words"][i]+(" ✓" if used else "")
        btn(bank,text,func(): put(i),not used,placed[selected]==i,23)
    label(page,note,18)
    if R.complete(d,placed):
        label(page,"EDITION COMPLETE · "+("With guidance" if index in assisted else "Independent solve"),21)
        btn(page,"Open next puzzle",next,true,true,22)
    var actions=row(page)
    btn(actions,"Clear",erase,placed[selected]>=0,false,17)
    btn(actions,"Undo",undo,not undo_stack.is_empty(),false,17)
    btn(actions,"Hint",hint,not R.complete(d,placed),false,17)
    btn(page,"Restart this puzzle",restart_puzzle,true,false,16)
