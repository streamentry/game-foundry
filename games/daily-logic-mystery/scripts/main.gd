extends "res://scripts/ui.gd"
const R=preload("res://scripts/rules.gd")
var index=0
var a: Array=R.blank()
var history: Array=[]
var files: Dictionary={}
var completed: Array=[]
var guided: Array=[]
var marked: Array=[]
var marks_by_case: Dictionary={}
var excluded: Array=[]
var excluded_by_case: Dictionary={}
var clue_open=true
var library_open=false
var notes_mode=false
var active_group=0
var note="A small case, one clue at a time."
func puzzle() -> Dictionary:
    return R.catalog()[index]
func _ready() -> void:
    setup()
    var s=read_data()
    var i=s.get("level",-1)
    if (i is int or i is float) and i==int(i) and i>=0 and i<R.catalog().size():
        index=int(i)
    if s.get("files") is Dictionary:
        for k in s["files"]:
            if not String(k).is_valid_int():
                continue
            var j=int(k)
            var v=s["files"][k]
            if j>=0 and j<R.catalog().size() and v is Array and R.valid(v,R.catalog()[j]["people"].size()):
                files[str(j)]=v
    if s.get("a") is Array and R.valid(s["a"],puzzle()["people"].size()) and not files.has(str(index)):
        files[str(index)]=s["a"]
    for field in ["completed","guided"]:
        if s.get(field) is Array:
            for j in s[field]:
                if (j is int or j is float) and j==int(j) and j>=0 and j<R.catalog().size():
                    var dest=completed if field=="completed" else guided
                    if not int(j) in dest:
                        dest.append(int(j))
    if s.get("marks") is Dictionary:
        for k in s["marks"]:
            if String(k).is_valid_int():
                var j=int(k)
                if j>=0 and j<R.catalog().size() and s["marks"][k] is Array:
                    var clean: Array=[]
                    for v in s["marks"][k]:
                        if (v is int or v is float) and v==int(v) and v>=0 and v<R.catalog()[j]["text"].size() and not int(v) in clean:
                            clean.append(int(v))
                    marks_by_case[str(j)]=clean
    if s.get("excluded") is Dictionary:
        for k in s["excluded"]:
            if String(k).is_valid_int():
                var j=int(k)
                if j>=0 and j<R.catalog().size() and s["excluded"][k] is Array:
                    var n=R.catalog()[j]["people"].size()
                    var clean: Array=[]
                    for v in s["excluded"][k]:
                        if (v is int or v is float) and v==int(v) and v>=0 and v<2*n*n and not int(v) in clean:
                            clean.append(int(v))
                    excluded_by_case[str(j)]=clean
    zoom=4 if s.get("large_text",false)==true else 0
    restore_case()
    render()
func restore_case() -> void:
    a=files.get(str(index),R.blank(puzzle()["people"].size())).duplicate(true)
    marked=marks_by_case.get(str(index),[]).duplicate()
    excluded=excluded_by_case.get(str(index),[]).duplicate()
    if R.complete(puzzle(),a) and not index in completed:
        completed.append(index)
    active_group=0
    history.clear()
func persist() -> void:
    files[str(index)]=a.duplicate(true)
    marks_by_case[str(index)]=marked.duplicate()
    excluded_by_case[str(index)]=excluded.duplicate()
    if R.complete(puzzle(),a) and not index in completed:
        completed.append(index)
    save_data({"level":index,"a":a,"files":files,"completed":completed,"guided":guided,"marks":marks_by_case,"excluded":excluded_by_case,"large_text":zoom>0})
func level(i: int) -> void:
    persist()
    index=posmod(i,R.catalog().size())
    restore_case()
    library_open=false
    clue_open=true
    notes_mode=false
    note="Case file opened. Every clue matters."
    persist()
    render()
func daily() -> void:
    level(R.CASES.size()+posmod(int(Time.get_unix_time_from_system()/86400),R.FILES.size()))
func snapshot() -> void:
    history.append({"a":a.duplicate(true),"excluded":excluded.duplicate(),"marked":marked.duplicate()})
func restart_case() -> void:
    snapshot()
    a=R.blank(puzzle()["people"].size())
    marked.clear()
    excluded.clear()
    note="Fresh case. Restart can be undone."
    persist()
    render()
func code(g: int,p: int,v: int) -> int:
    var n=puzzle()["people"].size()
    return g*n*n+p*n+v
func choose(g: int,p: int,v: int) -> void:
    snapshot()
    var prior=a[g].find(v)
    a=R.assign(a,g,p,v)
    excluded.erase(code(g,p,v))
    if R.complete(puzzle(),a):
        note="Case closed. Every clue agrees."
    elif prior>=0 and prior!=p:
        note="Choice moved from "+puzzle()["people"][prior]+"."
    else:
        note="Deduction recorded. Check it against your clues."
    persist()
    render()
func toggle_exclusion(g: int,p: int,v: int) -> void:
    if a[g][p]==v:
        note="Clear the confirmed choice before marking it impossible."
        render()
        return
    snapshot()
    var id=code(g,p,v)
    if id in excluded:
        excluded.erase(id)
    else:
        excluded.append(id)
    note="Private pencil note updated. It does not change the answer."
    persist()
    render()
func tap_cell(g: int,p: int,v: int) -> void:
    if notes_mode:
        toggle_exclusion(g,p,v)
    else:
        choose(g,p,v)
func undo() -> void:
    if not history.is_empty():
        var state=history.pop_back()
        a=state["a"]
        excluded=state["excluded"]
        marked=state["marked"]
        note="Undone."
        persist()
        render()
func toggle_mark(i: int) -> void:
    snapshot()
    if i in marked:
        marked.erase(i)
    else:
        marked.append(i)
    persist()
    render()
func toggle_clues() -> void:
    clue_open=not clue_open
    render()
func toggle_library() -> void:
    library_open=not library_open
    render()
func toggle_notes() -> void:
    notes_mode=not notes_mode
    note="Pencil mode: mark possibilities you have ruled out." if notes_mode else "Answer mode: record a confirmed assignment."
    render()
func select_group(g: int) -> void:
    active_group=g
    render()
func check_case() -> void:
    if R.complete(puzzle(),a):
        note="Case closed. Every clue agrees."
    elif R.matching(puzzle(),a).is_empty():
        note="These confirmed answers cannot all be true. Undo or review your clues. Pencil marks are not counted."
    else:
        note="Your confirmed answers are consistent with at least one full solution."
    render()
func hint() -> void:
    var h=R.deduction(puzzle(),a)
    if h["kind"]=="conflict":
        note="No full solution fits your confirmed answers. Review or undo a deduction."
    elif h["kind"]=="solved":
        note="Every clue already agrees."
    elif h["kind"] in ["direct","deduced"]:
        active_group=h["group"]
        var p=puzzle()
        var category=p["x_label"] if active_group==0 else p["y_label"]
        var option=p["x"][h["value"]] if active_group==0 else p["y"][h["value"]]
        note="Clue %d directly links %s to %s." % [h["clue"]+1,p["people"][h["person"]],option] if h["kind"]=="direct" else "Taken together, the clues and your confirmed answers leave only %s for %s's %s." % [option,p["people"][h["person"]],category.to_lower()]
        if not index in guided:
            guided.append(index)
        persist()
    else:
        note="Revisit the clues that connect the two evidence groups."
    render()
func next_case() -> void:
    for k in range(1,R.catalog().size()+1):
        var j=posmod(index+k,R.catalog().size())
        if not j in completed:
            level(j)
            return
    level(index+1)
func render() -> void:
    clear()
    var c=puzzle()
    var n=c["people"].size()
    header("Logic Mystery","THE CASEBOOK · File %02d" % (index+1),render)
    var nav=row(page)
    btn(nav,"Today",daily,true,false,16)
    btn(nav,"Casebook",toggle_library,true,library_open,16)
    btn(nav,"Clues",toggle_clues,true,clue_open,16)
    if library_open:
        label(page,"%d/%d cases closed" % [completed.size(),R.catalog().size()],22)
        for i in range(R.catalog().size()):
            var file=R.catalog()[i]
            btn(page,"%02d · %s%s" % [i+1,file["title"]," ✓" if i in completed else ""],func(): level(i),true,i==index,17)
        return
    label(page,c["title"],27)
    label(page,c["intro"],19)
    label(page,"Each person has one %s and one %s. Use each choice once." % [c["x_label"].to_lower(),c["y_label"].to_lower()],17)
    if clue_open:
        for i in range(c["text"].size()):
            var line=row(page)
            var box=btn(line,"✓" if i in marked else str(i+1),func(): toggle_mark(i),true,i in marked,18)
            box.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
            var text=label(line,c["text"][i],18)
            if i in marked:
                text.add_theme_color_override("font_color",Color("#625B6D"))
    var tabs=row(page)
    btn(tabs,c["x_label"],func(): select_group(0),true,active_group==0)
    btn(tabs,c["y_label"],func(): select_group(1),true,active_group==1)
    btn(page,"Pencil notes" if notes_mode else "Confirmed answers",toggle_notes,true,notes_mode,18)
    var options=c["x"] if active_group==0 else c["y"]
    for p in range(n):
        label(page,c["people"][p],19)
        var cells=grid(page,2 if n==4 else 3)
        for v in range(n):
            var picked=a[active_group][p]==v
            var x=code(active_group,p,v) in excluded
            var text=options[v]+(" ✓" if picked else (" ×" if x else ""))
            btn(cells,text,func(): tap_cell(active_group,p,v),true,picked,17)
    var count=2*n-a[0].count(-1)-a[1].count(-1)
    label(page,"%d/%d confirmed · %d pencil notes" % [count,2*n,excluded.size()],17)
    label(page,note,19)
    if R.complete(c,a):
        label(page,"CASE CLOSED · "+("With guidance" if index in guided else "Independent deduction"),22)
        btn(page,"Open next unsolved case",next_case,true,true,21)
    var controls=row(page)
    btn(controls,"Undo",undo,not history.is_empty(),false,17)
    btn(controls,"Check",check_case,true,false,17)
    btn(controls,"Hint",hint,not R.complete(c,a),false,17)
    btn(page,"Restart this case",restart_case,true,false,16)
