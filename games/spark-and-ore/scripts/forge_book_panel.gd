extends RefCounted
## Builds the Forge book panel: a heading, the "n of 16 forged" line, and one row
## per element in Reactions.IDS order. Found elements show their tile, name and
## recipe; unfound ones show a plain empty tile, "Not yet forged" and the recipe.
## Built fresh from the found ids, so the count is always current.

const Reactions=preload("res://scripts/reactions.gd")
const ForgeBook=preload("res://scripts/forge_book.gd")
const ElementGlyph=preload("res://scripts/element_glyph.gd")

const HEADING:String="Forge book"
const NOT_YET:String="Not yet forged"
const FIRST:String="First forged: %s."
const TILE_PX:int=44
const GLYPH_PX:int=28


## "First forged: Steel. " for elements this move made for the first time. Base
## elements arriving on the board do not count. Empty when there is nothing new.
static func first_text(fresh:Array)->String:
	var names:PackedStringArray=PackedStringArray()
	for id in fresh:
		if not Reactions.BASE.has(id):
			names.append(Reactions.name_of(String(id)))
	if names.is_empty():
		return ""
	return (FIRST % ", ".join(names))+" "


## Rounded tray surface shared by the panels.
static func tray(pal:Dictionary)->StyleBoxFlat:
	var shape:=StyleBoxFlat.new()
	shape.bg_color=pal["tray"]
	shape.set_corner_radius_all(16)
	shape.set_content_margin_all(8)
	shape.shadow_color=Color(0,0,0,0.3)
	shape.shadow_size=8
	shape.shadow_offset=Vector2(0,4)
	return shape


## Rounded box for cells, buttons and focus rings: fill, border, margin and corner radius.
static func shape(fill:Color,edge:Color,width:int,margin:int,radius:int)->StyleBoxFlat:
	var box:=StyleBoxFlat.new()
	box.bg_color=fill
	box.border_color=edge
	box.set_border_width_all(width)
	box.set_corner_radius_all(radius)
	box.set_content_margin_all(margin)
	return box


## Button look for every state. A hinted button gets the focus colour as a 3 px border.
static func button_style(button:Button,pal:Dictionary,bg:Color,ink:Color,hinted:bool)->void:
	var edge:Color=pal["focus"] if hinted else pal["cell_edge"]
	var width:int=3 if hinted else 1
	button.add_theme_stylebox_override("normal",shape(bg,edge,width,6,12))
	button.add_theme_stylebox_override("hover",shape(bg.lightened(0.08),edge,width,6,12))
	button.add_theme_stylebox_override("pressed",shape(bg.darkened(0.12),edge,width,6,12))
	button.add_theme_stylebox_override("disabled",shape(bg,edge,width,6,12))
	button.add_theme_stylebox_override("focus",shape(Color.TRANSPARENT,pal["focus"],3,0,12))
	for mode in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		button.add_theme_color_override(mode,ink)
	button.add_theme_color_override("font_disabled_color",pal["muted"])


## The panel, with meta "rows" (the VBox of 16 rows) and "count" (the count label).
## pal is a Palette.colors() dictionary; fs maps a base px size to the scaled size.
static func build(found:Array,pal:Dictionary,fs:Callable)->PanelContainer:
	var panel:=PanelContainer.new()
	panel.add_theme_stylebox_override("panel",tray(pal))
	var column:=VBoxContainer.new()
	column.add_theme_constant_override("separation",8)
	panel.add_child(column)
	column.add_child(_label(HEADING,22,pal["accent"],fs))
	var count:Label=_label(ForgeBook.count_text(found),16,pal["ink"],fs)
	column.add_child(count)
	var rows:=VBoxContainer.new()
	rows.add_theme_constant_override("separation",10)
	var have:Array=ForgeBook.clean(found)
	for id in Reactions.IDS:
		rows.add_child(_row(String(id),have.has(id),pal,fs))
	column.add_child(rows)
	panel.set_meta("rows",rows)
	panel.set_meta("count",count)
	return panel


static func _row(id:String,have:bool,pal:Dictionary,fs:Callable)->HBoxContainer:
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",10)
	var name_text:String=Reactions.name_of(id)
	var recipe:String=ForgeBook.recipe(id)
	row.accessibility_name="%s, %s, made from %s" % [name_text,"forged" if have else "not yet forged",recipe]
	row.add_child(_tile(id,have,pal))
	var text:=VBoxContainer.new()
	text.add_theme_constant_override("separation",0)
	text.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	text.add_child(_label(name_text if have else NOT_YET,16,pal["ink"] if have else pal["muted"],fs))
	text.add_child(_label(recipe,16,pal["muted"],fs,true))
	row.add_child(text)
	return row


## A 44 px square. Found: filled with the element's colour and its glyph, in the
## same ink rule as board tiles (dark ink on light fills). Unfound: plain empty cell.
static func _tile(id:String,have:bool,pal:Dictionary)->PanelContainer:
	var tile:=PanelContainer.new()
	tile.custom_minimum_size=Vector2(TILE_PX,TILE_PX)
	tile.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var shape:=StyleBoxFlat.new()
	shape.bg_color=pal["fills"][id] if have else pal["cell_empty"]
	shape.border_color=pal["cell_edge"]
	shape.set_border_width_all(1)
	shape.set_corner_radius_all(8)
	shape.set_content_margin_all(4)
	tile.add_theme_stylebox_override("panel",shape)
	if have:
		var ink:Color=pal["ink"] if pal["light_ink"].has(id) else pal["ink_dark"]
		var glyph:=ElementGlyph.new()
		glyph.mouse_filter=Control.MOUSE_FILTER_IGNORE
		glyph.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
		glyph.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		glyph.setup(id,ink,float(GLYPH_PX))
		tile.add_child(glyph)
	return tile


static func _label(text:String,px:int,color:Color,fs:Callable,wrap:bool=false)->Label:
	var item:=Label.new()
	item.text=text
	item.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	item.add_theme_font_size_override("font_size",int(fs.call(px)))
	item.add_theme_color_override("font_color",color)
	return item


## A 48 px tall toggle with its own accessible name, used for the Display settings.
static func check(text:String,on:bool,cb:Callable,pal:Dictionary,font_px:int)->CheckButton:
	var box:=CheckButton.new()
	box.text=text
	box.accessibility_name=text
	box.custom_minimum_size=Vector2(0,48)
	box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	box.add_theme_font_size_override("font_size",font_px)
	box.add_theme_color_override("font_color",pal["ink"])
	box.button_pressed=on
	box.toggled.connect(cb)
	return box
