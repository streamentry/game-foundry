extends SceneTree
const R = preload("res://scripts/rules.gd")
const G = preload("res://scripts/guide.gd")
var failures = 0
func check(ok: bool, description: String) -> void:
    if not ok:
        push_error(description)
        failures += 1
func _initialize() -> void:
    var empty := G.progress([])
    check(empty.size()==7,"progress has seven sets")
    var names: Array = []
    var none_done := true
    var all_zero := true
    for e in empty:
        names.append(e["name"])
        none_done = none_done and not e["done"]
        all_zero = all_zero and e["have"]==0
    check(names==["Brights","Boar, deer, butterfly","Red poetry","Blue ribbons","Animals","Ribbons","Plain cards"],"progress order")
    check(none_done and all_zero,"empty progress")
    check(G.progress([0,8,28])[0]["done"],"three brights done")
    check(G.progress([0,8,40])[0]["have"]==3 and not G.progress([0,8,40])[0]["done"],"rain bright blocks three brights")
    check(G.progress([0,8,28,40])[0]["done"],"four brights with rain done")
    check(G.progress([20,24])[1]["have"]==2 and not G.progress([20,24])[1]["done"],"boar two not done")
    check(G.progress([20,24,36])[1]["done"],"boar set done")
    check(G.progress([1,5,9])[2]["done"],"red poetry done")
    check(G.progress([21,33,37])[3]["done"],"blue ribbons done")
    check(G.progress([4,12,16,20,24])[4]["done"],"animals done at five")
    check(G.nearest([1,5])["name"]=="Red poetry" and G.nearest([1,5])["have"]==2,"nearest red poetry")
    check(G.nearest_text([])=="","nearest text empty")
    check(G.nearest_text([1,5])=="Nearest set: Red poetry, 2 of 3","nearest text value")
    check(G.nearest([])=={},"nearest empty")
    check(G.nearest([20,21])["name"]=="Boar, deer, butterfly","tie keeps earlier set")
    var s := G.suggest([0,40],[1])
    check(s["card"]==0 and [0,40].has(s["card"]),"suggest picks hand card")
    check(s["reason"]=="Pine captures the Pine ribbon." and s["captures"]==1,"suggest capture reason")
    var safe := G.suggest([0],[10])
    check(safe["reason"].contains("No card in your hand matches") and safe["captures"]==0,"suggest no-match reason")
    check(G.suggest([],[1])=={},"suggest empty hand")
    check(G.progress([0,8,28])==G.progress([0,8,28]),"progress deterministic")
    check(G.suggest([0,40],[1])==G.suggest([0,40],[1]),"suggest deterministic")
    print("Failures: ",failures)
    quit(0 if failures == 0 else 1)
