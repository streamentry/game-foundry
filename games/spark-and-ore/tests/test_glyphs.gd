extends SceneTree
## Every character the game can display must exist in the Godot fallback font
## (ThemeDB.fallback_font). Element shapes are drawn with _draw(), so the only
## text that needs the font is what this test collects.
const Main=preload("res://scripts/main.gd")
const Rules=preload("res://scripts/rules.gd")
const Reactions=preload("res://scripts/reactions.gd")
const Settings=preload("res://scripts/settings.gd")

var checks:int=0
var failures:int=0


func expect(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("FAIL: "+what)


func _initialize()->void:
	call_deferred("_run")


func _all_nodes(node:Node)->Array:
	var out:Array=[node]
	for child in node.get_children(true):
		out.append_array(_all_nodes(child))
	return out


## Text shown by the scene right now: labels, buttons, dialog texts.
func _scene_text(app:Node)->Array:
	var out:Array=[]
	for node in _all_nodes(app):
		if node is Label or node is Button:
			out.append(String(node.get("text")))
		if node is AcceptDialog:
			var dialog:AcceptDialog=node
			out.append(dialog.title)
			out.append(dialog.dialog_text)
			out.append(dialog.ok_button_text)
		if node is Control and (node as Control).get_theme_font("font") is SystemFont:
			failures+=1
			push_error("FAIL: a control uses a SystemFont")
	return out


func _event_text()->Array:
	var out:Array=[]
	out.append(Reactions.summarize([]))
	out.append(Reactions.summarize([{"kind":"react","a":"fire","b":"wood","result":"charcoal"}]))
	out.append(Reactions.summarize([{"kind":"ignite","count":2}]))
	out.append(Reactions.summarize([{"kind":"shock","removed":3}]))
	out.append(Reactions.summarize([{"kind":"expire"}]))
	out.append(Reactions.summarize([{"kind":"mature"}]))
	out.append(Reactions.summarize([{"kind":"convert"}]))
	out.append(Reactions.summarize([{"kind":"pull","count":4}]))
	for pair in Reactions.PAIRS.keys():
		var parts:PackedStringArray=String(pair).split("|")
		out.append(Reactions.describe(parts[0],parts[1],String(Reactions.PAIRS[pair])))
	return out


func _run()->void:
	var packed:PackedScene=load("res://scenes/main.tscn")
	var app:Node=packed.instantiate()
	root.add_child(app)
	await process_frame
	app.qa_reset(20261129)
	var strings:Array=_scene_text(app)
	app.qa_play_moves(12)
	strings.append_array(_scene_text(app))
	app.qa_set_text_scale(1.5)
	strings.append_array(_scene_text(app))
	app.qa_set_text_scale(1.0)
	strings.append_array(Main.TEXTS)
	strings.append_array(Reactions.HOW)
	strings.append_array(_event_text())
	for id in Reactions.IDS:
		strings.append(Reactions.name_of(id))
		strings.append(Main.info_text(id,0))
		strings.append(Main.info_text(id,2))
		strings.append(Main.cell_label(1,1,{"id":id,"age":0}))
	for scale in Settings.SCALES:
		strings.append(Settings.label_for(float(scale)))
	strings.append("Text size 150%")

	var fallback:Font=ThemeDB.fallback_font
	var missing:Array=[]
	var non_ascii:Dictionary={}
	for text in strings:
		for ch in String(text):
			var code:int=ch.unicode_at(0)
			if code>127:
				non_ascii[ch]=true
			if not fallback.has_char(code):
				if not missing.has(ch):
					missing.append(ch)
	expect(missing.is_empty(),"every displayed character exists in the fallback font (missing: %s)" % ",".join(PackedStringArray(missing)))
	var seen:Array=non_ascii.keys()
	print("Glyph set checked: %d strings, %d non-ASCII characters %s, all in the fallback font: %s" % [
		strings.size(),seen.size(),str(seen),str(missing.is_empty())])

	var shapes:Dictionary={}
	for id in Reactions.IDS:
		expect(Reactions.SHAPE.has(id),"element %s has a drawn shape" % id)
		shapes[Reactions.SHAPE.get(id,"")]=true
	expect(shapes.size()==Reactions.IDS.size(),"every element has its own shape (%d distinct)" % shapes.size())
	print("Drawn shapes: %d distinct, one per element" % shapes.size())

	app.queue_free()
	await process_frame
	print("Glyphs: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
