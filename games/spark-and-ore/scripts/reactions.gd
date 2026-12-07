extends RefCounted
## Element table for Spark & Ore: base elements, reaction recipes, the forge
## ladder, tile values, display names, glyphs and the in-game rule text.
## Pure constant data plus lookups. Pair keys are "a|b" with a sorted first.

const BASE:Array=["wood","iron","fire","water","lightning"]
const IDS:Array=["wood","iron","fire","water","lightning","charcoal","steam","shock","steel","lodestone","sapling","tool","machine","engine","airship","wonder"]
const PAIRS:Dictionary={
	"fire|wood":"charcoal",
	"fire|water":"steam",
	"lightning|water":"shock",
	"fire|iron":"steel",
	"iron|lightning":"lodestone",
	"water|wood":"sapling",
	"charcoal|steel":"tool",
}
## Identical goods merge up the forge ladder. Wonder caps the ladder.
const LADDER:Dictionary={"tool":"machine","machine":"engine","engine":"airship","airship":"wonder"}
const VALUE:Dictionary={"charcoal":4,"steam":2,"shock":6,"steel":8,"lodestone":8,"sapling":2,"tool":16,"machine":32,"engine":64,"airship":128,"wonder":256}
const NAME:Dictionary={
	"wood":"Wood","iron":"Iron","fire":"Fire","water":"Water","lightning":"Lightning",
	"charcoal":"Charcoal","steam":"Steam","shock":"Shock","steel":"Steel","lodestone":"Lodestone",
	"sapling":"Sapling","tool":"Tool","machine":"Machine","engine":"Engine","airship":"Airship","wonder":"Wonder",
}
## One distinct shape per element, drawn by element_glyph.gd (no font glyphs).
const SHAPE:Dictionary={
	"wood":"triangle_up","iron":"square","fire":"diamond","water":"circle","lightning":"triangle_down",
	"charcoal":"small_square","steam":"ring","shock":"hollow_diamond","steel":"hollow_square","lodestone":"magnet",
	"sapling":"sprout","tool":"sun","machine":"triangle_right","engine":"triangle_left","airship":"star","wonder":"hexagon",
}
## Hand-chosen line splits for names that do not fit a tile at 125% or 150% text.
## Each line is its own label with autowrap off, so the engine never breaks a word.
const SPLIT:Dictionary={
	"lightning":["Light-","ning"],"lodestone":["Lode-","stone"],"charcoal":["Char-","coal"],
	"airship":["Air-","ship"],"sapling":["Sap-","ling"],"machine":["Ma-","chine"],
	"engine":["En-","gine"],"wonder":["Won-","der"],
}
const HOW:Array=[
	"Swipe, or press an arrow, to slide every tile. Tiles that meet can react. Each tile reacts at most once per move.",
	"Wood + Fire -> Charcoal (4). Each Wood next to the new Charcoal ignites into Fire.",
	"Water + Fire -> Steam (2). Steam fades after one more move.",
	"Water + Lightning -> Shock (6). Shock removes the Water next to it, then vanishes.",
	"Iron + Fire -> Steel (8).",
	"Iron + Lightning -> Lodestone (8). On your next move, Iron and Steel in its row or column (along your swipe) are pulled toward it. Then it becomes Steel.",
	"Wood + Water -> Sapling (2). It grows into Wood after 3 moves.",
	"Steel + Charcoal -> Tool (16). Tools merge up: Machine (32), Engine (64), Airship (128), Wonder (256).",
	"Identical base elements and every other pair bump instead of merging. A move that changes nothing costs nothing.",
	"Text size (100, 125 or 150%), Reduce motion and High contrast are under Display.",
]


## Result of two tiles meeting in a slide, or "" when they bump.
static func result_for(a:String,b:String)->String:
	if a==b:
		return String(LADDER.get(a,""))
	var key:String=(a+"|"+b) if a<b else (b+"|"+a)
	return String(PAIRS.get(key,""))


static func name_of(id:String)->String:
	return String(NAME.get(id,id))


## Tier number shown on a tile: its listed value, and 1 for base elements.
static func value_of(id:String)->int:
	return int(VALUE.get(id,1))


## Names too wide for a tile even at 100% text: split at every size.
const SPLIT_ALWAYS:Array=["lodestone"]


## Display lines for an element name: whole at 100% unless it is in SPLIT_ALWAYS,
## and hand-chosen split above 100%.
static func name_lines(id:String,scale:float)->PackedStringArray:
	if SPLIT.has(id) and (scale>1.0 or SPLIT_ALWAYS.has(id)):
		return PackedStringArray(SPLIT[id])
	return PackedStringArray([name_of(id)])


## Short rule text for one reaction, pair names sorted alphabetically.
static func describe(a:String,b:String,result:String)->String:
	var pair:Array=[name_of(a),name_of(b)]
	pair.sort()
	return "%s + %s -> %s" % [pair[0],pair[1],name_of(result)]


## One-line summary of a move's event log, for the "last reaction" line.
static func summarize(events:Array)->String:
	var parts:Array=[]
	for raw in events:
		var event:Dictionary=raw
		match String(event["kind"]):
			"react":
				parts.append(describe(String(event["a"]),String(event["b"]),String(event["result"])))
			"ignite":
				parts.append("%d Wood ignited" % int(event["count"]))
			"shock":
				parts.append("Shock cleared %d Water" % int(event["removed"]))
			"expire":
				parts.append("Steam faded")
			"mature":
				parts.append("Sapling grew into Wood")
			"convert":
				parts.append("Lodestone became Steel")
			"pull":
				parts.append("Lodestone pulled %d Iron or Steel" % int(event["count"]))
	if parts.is_empty():
		return "No reaction. Tiles slid and stopped."
	return ", ".join(PackedStringArray(parts))
