extends SceneTree
## Shape-not-colour checks for Stillness Detective (checklist A2/X1). Every clue
## has a title and a non-empty mark, and no two clues in a case share a mark
## shape once colour is ignored. Mark colours must reach 3:1 graphical contrast
## (WCAG 1.4.11) against the wall they are drawn on, and against every wall
## colour in the palette.

const Library = preload("res://scripts/case_library.gd")
const Palette = preload("res://scripts/palette.gd")

const MIN_GRAPHICAL_CONTRAST: float = 3.0

var checks: int = 0
var failures: int = 0
var lowest_ratio: float = INF
var lowest_where: String = ""


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	_check_shapes()
	_check_contrast()
	print("Lowest mark contrast: %.2f:1 at %s" % [lowest_ratio, lowest_where])
	print("Stillness Detective marks: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check_shapes() -> void:
	for spec in Library.all():
		var case_id: String = String(spec["id"])
		var seen: Dictionary = {}
		for raw in spec["clues"]:
			var clue: Dictionary = raw
			var id: String = String(clue["id"])
			var label: String = "%s/%s" % [case_id, id]
			var title: String = String(clue.get("title", ""))
			expect(title.strip_edges() != "", "%s has a non-empty title" % label)
			var mark: Array = clue.get("mark", [])
			expect(not mark.is_empty(), "%s has a non-empty mark" % label)
			var signature: String = clue_signature(mark)
			expect(not seen.has(signature),
				"%s has the same mark shape as %s when colour is ignored" % [label, String(seen.get(signature, ""))])
			seen[signature] = id


## Sorted shape signatures of a mark, so the order of shapes does not matter.
func clue_signature(mark: Array) -> String:
	var parts: Array = []
	for shape in mark:
		parts.append(shape_signature(shape))
	parts.sort()
	var out: String = ""
	for part in parts:
		out += String(part) + "|"
	return out


## Shape kind and rounded geometry, colour left out. Positions, sizes, radii and
## points round to whole units; angles keep two decimals.
func shape_signature(shape: Dictionary) -> String:
	var keys: Array = shape.keys()
	keys.sort()
	var out: String = "{"
	for key in keys:
		if String(key) == "c":
			continue
		out += "%s=%s;" % [String(key), _geometry(shape[key], String(key))]
	return out + "}"


func _geometry(value: Variant, key: String) -> String:
	if typeof(value) == TYPE_VECTOR2:
		var v: Vector2 = value
		return "(%d,%d)" % [roundi(v.x), roundi(v.y)]
	if typeof(value) == TYPE_RECT2:
		var r: Rect2 = value
		return "[%d,%d,%d,%d]" % [roundi(r.position.x), roundi(r.position.y), roundi(r.size.x), roundi(r.size.y)]
	if typeof(value) == TYPE_PACKED_VECTOR2_ARRAY:
		var points: PackedVector2Array = value
		var text: String = ""
		for p in points:
			text += "(%d,%d)" % [roundi(p.x), roundi(p.y)]
		return text
	if typeof(value) == TYPE_FLOAT or typeof(value) == TYPE_INT:
		var number: float = float(value)
		if key == "a0" or key == "a1":
			return "%.2f" % number
		return "%d" % roundi(number)
	if typeof(value) == TYPE_BOOL:
		return "1" if value else "0"
	return str(value)


func _check_contrast() -> void:
	var walls: Array = [
		["WALL", Palette.WALL],
		["WALL_BOATHOUSE", Palette.WALL_BOATHOUSE],
		["WALL_ATTIC", Palette.WALL_ATTIC],
		["WALL_SLEEPER", Palette.WALL_SLEEPER],
		["WALL_BOOKBINDER", Palette.WALL_BOOKBINDER],
		["WALL_TEAHOUSE", Palette.WALL_TEAHOUSE],
	]
	for pair in walls:
		var wall: Color = pair[1]
		_judge(contrast(Palette.MARK, wall), "Palette.MARK on Palette.%s" % String(pair[0]))
	for spec in Library.all():
		var case_id: String = String(spec["id"])
		var wall_colour: Color = spec["wall"]
		for raw in spec["clues"]:
			var clue: Dictionary = raw
			var id: String = String(clue["id"])
			for shape in clue["mark"]:
				var drawn: Dictionary = shape
				if not drawn.has("c"):
					continue
				var colour: Color = drawn["c"]
				_judge(contrast(colour, wall_colour), "%s/%s mark #%s on %s wall #%s" % [
					case_id, id, colour.to_html(false), case_id, wall_colour.to_html(false)])


## Records the lowest ratio, and fails the check when a mark is below 3:1.
func _judge(ratio: float, where: String) -> void:
	if ratio < lowest_ratio:
		lowest_ratio = ratio
		lowest_where = where
	expect(ratio >= MIN_GRAPHICAL_CONTRAST,
		"%s contrast is %.2f:1, below %.1f:1" % [where, ratio, MIN_GRAPHICAL_CONTRAST])


## WCAG 2.x contrast ratio between two opaque colours.
static func contrast(a: Color, b: Color) -> float:
	var la: float = luminance(a)
	var lb: float = luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


static func luminance(c: Color) -> float:
	return 0.2126 * _linear(c.r) + 0.7152 * _linear(c.g) + 0.0722 * _linear(c.b)


static func _linear(channel: float) -> float:
	return channel / 12.92 if channel <= 0.03928 else pow((channel + 0.055) / 1.055, 2.4)
