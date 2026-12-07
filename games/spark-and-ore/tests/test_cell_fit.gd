extends SceneTree
## Every element, at 100/125/150% text: each rendered line of the tile's name and
## info is one label with autowrap off, and fits the cell's text width measured
## with Font.get_string_size. Cells may grow taller, never wider.
const Main=preload("res://scripts/main.gd")
const Reactions=preload("res://scripts/reactions.gd")

const TEXT_MARGIN:float=8.0   # PanelContainer content margin 4 px on each side (ForgePanel.shape margin 4 in main.gd _paint)

var checks:int=0
var failures:int=0


func expect(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("FAIL: "+what)


func _initialize()->void:
	call_deferred("_run")


func _ages(id:String)->Array:
	match id:
		"steam":
			return [1]
		"sapling":
			return [3]
		"lodestone":
			return [0,1]
	return [0]


func _run()->void:
	var packed:PackedScene=load("res://scenes/main.tscn")
	var app:Node=packed.instantiate()
	root.add_child(app)
	await process_frame
	var font:Font=ThemeDB.fallback_font
	var widest:Dictionary={}
	for scale in [1.0,1.25,1.5]:
		app.qa_reset(20261129)
		app.qa_set_text_scale(scale)
		await process_frame
		var panel:PanelContainer=app.cell_parts[0]["panel"]
		var width:float=panel.custom_minimum_size.x-TEXT_MARGIN
		for id in Reactions.IDS:
			for age in _ages(id):
				app.game["cells"][0]={"id":id,"age":age}
				app._refresh()
				var boxes:Array=[app.cell_parts[0]["name"],app.cell_parts[0]["info"]]
				for box in boxes:
					for child in (box as VBoxContainer).get_children():
						var label:Label=child
						var size:int=label.get_theme_font_size("font_size")
						expect(label.autowrap_mode==TextServer.AUTOWRAP_OFF,"%s at %d%%: line '%s' has autowrap off" % [id,int(scale*100),label.text])
						expect(size>=16,"%s at %d%%: font %d px is at least 16" % [id,int(scale*100),size])
						var need:float=font.get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
						expect(need<=width,"%s at %d%%: line '%s' needs %.1f px, cell text width is %.1f" % [id,int(scale*100),label.text,need,width])
						widest[scale]=maxf(float(widest.get(scale,0.0)),need)
				expect(panel.custom_minimum_size.x==Main.CELL_PX,"%s at %d%%: cell width stays %d px" % [id,int(scale*100),Main.CELL_PX])
	for scale in [1.0,1.25,1.5]:
		print("Widest line at %d%%: %.1f px of %.1f px available" % [int(scale*100),float(widest[scale]),Main.CELL_PX-TEXT_MARGIN])
	app.queue_free()
	await process_frame
	print("Cell fit: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
