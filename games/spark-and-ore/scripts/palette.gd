extends RefCounted
## Colour palettes for the standard and high-contrast display modes, plus the
## WCAG contrast maths used to check them. Pure data and functions: no scene,
## no nodes. main.gd reads its colours from here.

## Standard palette (the Forge look). Text pairs are checked at 4.5:1 or better.
const STANDARD:Dictionary={
	"bg":Color("#2B2622"),"tray":Color("#2F2823"),"cell_empty":Color("#4E443B"),
	"cell_edge":Color("#6A5C50"),"button":Color("#4B4039"),"ink":Color("#F4EBDD"),
	"ink_dark":Color("#1E1712"),"muted":Color("#D9CBB8"),"accent":Color("#F0A03C"),
	"focus":Color("#FFE27A"),"edge_width":1,
	"fills":{
		"wood":Color("#C8A26B"),"iron":Color("#AEB9C2"),"fire":Color("#E9703F"),
		"water":Color("#6DB3DB"),"lightning":Color("#F4E07A"),"charcoal":Color("#14100E"),
		"steam":Color("#E4EEF2"),"shock":Color("#B9A2E8"),"steel":Color("#7F8B97"),
		"lodestone":Color("#6B4C8A"),"sapling":Color("#A8D27E"),"tool":Color("#E0B84C"),
		"machine":Color("#C98A4A"),"engine":Color("#8A4E2E"),"airship":Color("#8FB0D6"),
		"wonder":Color("#F2C4E6"),
	},
	"light_ink":["charcoal","lodestone","engine"],
}

## High-contrast palette: every text pair is 7:1 or better. Fills keep their
## hue family and are lightened (or darkened, for the three light-ink fills)
## only as far as the 7:1 target needs.
const HIGH_CONTRAST:Dictionary={
	"bg":Color("#0E0B09"),"tray":Color("#16110E"),"cell_empty":Color("#2A231E"),
	"cell_edge":Color("#F4EBDD"),"button":Color("#2A231E"),"ink":Color("#FFFFFF"),
	"ink_dark":Color("#000000"),"muted":Color("#EADFCF"),"accent":Color("#FFB347"),
	"focus":Color("#FFE27A"),"edge_width":2,
	"fills":{
		"wood":Color("#C8A26B"),"iron":Color("#AEB9C2"),"fire":Color("#EB7E51"),
		"water":Color("#6DB3DB"),"lightning":Color("#F4E07A"),"charcoal":Color("#14100E"),
		"steam":Color("#E4EEF2"),"shock":Color("#B9A2E8"),"steel":Color("#929DA7"),
		"lodestone":Color("#644781"),"sapling":Color("#A8D27E"),"tool":Color("#E0B84C"),
		"machine":Color("#CC8F52"),"engine":Color("#7B4629"),"airship":Color("#8FB0D6"),
		"wonder":Color("#F2C4E6"),
	},
	"light_ink":["charcoal","lodestone","engine"],
}


## Relative luminance of a colour with sRGB linearisation (WCAG 2.x).
static func luminance(c:Color)->float:
	return 0.2126*_linear(c.r)+0.7152*_linear(c.g)+0.0722*_linear(c.b)


static func _linear(channel:float)->float:
	return channel/12.92 if channel<=0.03928 else pow((channel+0.055)/1.055,2.4)


## WCAG 2.x contrast ratio between two colours, from 1.0 to 21.0.
static func contrast(a:Color,b:Color)->float:
	var la:float=luminance(a)
	var lb:float=luminance(b)
	return (maxf(la,lb)+0.05)/(minf(la,lb)+0.05)


## Palette for the chosen mode. A fresh copy, so callers may not mutate the constants.
static func colors(high_contrast:bool)->Dictionary:
	var source:Dictionary=HIGH_CONTRAST if high_contrast else STANDARD
	return source.duplicate(true)


## Every text-on-background pair the game draws, as [label, text, background].
static func pairs(high_contrast:bool)->Array:
	var p:Dictionary=colors(high_contrast)
	var fills:Dictionary=p["fills"]
	var out:Array=[
		["ink on background",p["ink"],p["bg"]],
		["muted on background",p["muted"],p["bg"]],
		["accent on background",p["accent"],p["bg"]],
		["ink on tray",p["ink"],p["tray"]],
		["ink on button",p["ink"],p["button"]],
		["dark ink on accent button",p["ink_dark"],p["accent"]],
		["ink on empty cell",p["ink"],p["cell_empty"]],
	]
	for id in fills:
		var text:Color=p["ink"] if p["light_ink"].has(id) else p["ink_dark"]
		out.append(["tile text on %s" % id,text,fills[id]])
	return out
