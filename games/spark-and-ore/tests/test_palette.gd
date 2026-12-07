extends SceneTree
## Palette contrast gates: WCAG maths, every text pair in both modes, the
## standard palette matching main.gd's original colours, and fill coverage.
const Palette=preload("res://scripts/palette.gd")

const FILL_IDS:Array=["wood","iron","fire","water","lightning","charcoal","steam","shock",
	"steel","lodestone","sapling","tool","machine","engine","airship","wonder"]

var checks:int=0
var failures:int=0


func expect(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("FAIL: "+what)


func _initialize()->void:
	call_deferred("_run")


func _run()->void:
	expect(absf(Palette.contrast(Color.BLACK,Color.WHITE)-21.0)<0.01,"black on white is 21:1")
	expect(absf(Palette.contrast(Color.WHITE,Color.BLACK)-21.0)<0.01,"contrast is symmetric")
	var c:=Color("#C8A26B")
	expect(absf(Palette.contrast(c,c)-1.0)<0.0001,"a colour against itself is 1:1")

	var high:Dictionary=Palette.colors(true)
	var standard:Dictionary=Palette.colors(false)

	var lowest:float=99.0
	var lowest_label:String=""
	for pair in Palette.pairs(true):
		var ratio:float=Palette.contrast(pair[1],pair[2])
		expect(ratio>=7.0,"high contrast %s is %.2f:1, needs 7.0" % [pair[0],ratio])
		if ratio<lowest:
			lowest=ratio
			lowest_label=pair[0]
	print("lowest high-contrast pair: %s %.2f:1" % [lowest_label,lowest])

	for pair in Palette.pairs(false):
		var ratio:float=Palette.contrast(pair[1],pair[2])
		expect(ratio>=4.5,"standard %s is %.2f:1, needs 4.5" % [pair[0],ratio])

	# The standard palette must be exactly the colours main.gd used before the split.
	expect(standard["bg"]==Color("#2B2622"),"standard bg matches main.gd")
	expect(standard["tray"]==Color("#2F2823"),"standard tray matches main.gd")
	expect(standard["cell_empty"]==Color("#4E443B"),"standard cell_empty matches main.gd")
	expect(standard["cell_edge"]==Color("#6A5C50"),"standard cell_edge matches main.gd")
	expect(standard["button"]==Color("#4B4039"),"standard button matches main.gd")
	expect(standard["ink"]==Color("#F4EBDD"),"standard ink matches main.gd")
	expect(standard["ink_dark"]==Color("#1E1712"),"standard ink_dark matches main.gd")
	expect(standard["muted"]==Color("#D9CBB8"),"standard muted matches main.gd")
	expect(standard["accent"]==Color("#F0A03C"),"standard accent matches main.gd")
	expect(standard["focus"]==Color("#FFE27A"),"standard focus matches main.gd")
	expect(int(standard["edge_width"])==1,"standard edge width is 1")
	expect(int(high["edge_width"])==2,"high contrast edge width is 2")
	var expected_fills:Dictionary={"wood":"#C8A26B","iron":"#AEB9C2","fire":"#E9703F","water":"#6DB3DB",
		"lightning":"#F4E07A","charcoal":"#14100E","steam":"#E4EEF2","shock":"#B9A2E8","steel":"#7F8B97",
		"lodestone":"#6B4C8A","sapling":"#A8D27E","tool":"#E0B84C","machine":"#C98A4A","engine":"#8A4E2E",
		"airship":"#8FB0D6","wonder":"#F2C4E6"}
	for id in expected_fills:
		expect(standard["fills"][id]==Color(expected_fills[id]),"standard fill %s matches main.gd" % id)
	expect(Array(standard["light_ink"])==["charcoal","lodestone","engine"],"standard light ink list matches main.gd")

	for palette in [standard,high]:
		var fills:Dictionary=palette["fills"]
		expect(fills.size()==16,"palette has 16 fills")
		for id in FILL_IDS:
			expect(fills.has(id),"fill %s is present" % id)
	var seen:Dictionary={}
	var distinct:bool=true
	for id in FILL_IDS:
		var hex:String=high["fills"][id].to_html(false)
		if seen.has(hex):
			distinct=false
		seen[hex]=id
	expect(distinct,"high-contrast fills are pairwise distinct")

	print("test_palette: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)
