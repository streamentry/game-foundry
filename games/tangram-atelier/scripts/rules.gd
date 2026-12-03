extends RefCounted
## Tangram Atelier rules: pure geometry, no nodes, no randomness. DESIGN.md §Rules.
## A placement is {type, rot, flip, x, y}: rot = 45-degree steps clockwise about the piece
## centroid, flip mirrors in x before rotating, (x, y) is where the centroid sits.

const Figures = preload("res://scripts/figures.gd")

## Canonical vertices, x right, y down. The seven pieces together form a 4 x 4 square.
const PIECES := {
	"LT": [Vector2(0, 0), Vector2(4, 0), Vector2(2, 2)],
	"MT": [Vector2(0, 0), Vector2(2, 0), Vector2(0, 2)],
	"ST": [Vector2(0, 0), Vector2(2, 0), Vector2(1, 1)],
	"SQ": [Vector2(1, 0), Vector2(2, 1), Vector2(1, 2), Vector2(0, 1)],
	"PG": [Vector2(0, 0), Vector2(2, 0), Vector2(3, 1), Vector2(1, 1)],
}
const COUNTS := {"LT": 2, "MT": 1, "ST": 2, "SQ": 1, "PG": 1}
const PIECE_NAMES := {
	"LT": "Large triangle",
	"MT": "Medium triangle",
	"ST": "Small triangle",
	"SQ": "Square",
	"PG": "Parallelogram",
}
const SNAP_TOL := 0.45
const SAMPLE := 0.05
const DILATE := 0.03
const EPS := 1e-6


## Vertices of a placed piece, in the figure's units.
static func vertices(p: Dictionary) -> PackedVector2Array:
	var base: Array = PIECES[p["type"]]
	var c := _centroid(base)
	var angle := float(int(p["rot"])) * PI / 4.0
	var cs := cos(angle)
	var sn := sin(angle)
	var flip := bool(p["flip"])
	var out := PackedVector2Array()
	for v in base:
		var d: Vector2 = v - c
		if flip:
			d.x = -d.x
		out.append(Vector2(float(p["x"]), float(p["y"])) + Vector2(d.x * cs - d.y * sn, d.x * sn + d.y * cs))
	return out


static func _centroid(pts: Array) -> Vector2:
	var s := Vector2.ZERO
	for v in pts:
		s += v
	return s / float(pts.size())


## Same piece type and the same vertex set within `tol` (unordered; symmetry is implicit:
## a square's and a parallelogram's vertex sets repeat under their own symmetry, triangles have none).
static func same_shape(a: Dictionary, b: Dictionary, tol: float) -> bool:
	if a.get("type") != b.get("type"):
		return false
	var va := vertices(a)
	var vb := vertices(b)
	if va.size() != vb.size():
		return false
	return _match(va, vb, [], 0, tol)


static func _match(va: PackedVector2Array, vb: PackedVector2Array, used: Array, i: int, tol: float) -> bool:
	if i == va.size():
		return true
	for j in range(vb.size()):
		if used.has(j) or va[i].distance_to(vb[j]) > tol:
			continue
		used.append(j)
		var ok := _match(va, vb, used, i + 1, tol)
		used.pop_back()
		if ok:
			return true
	return false


## Index of the first unfilled slot (an index into figure.pieces) that `piece` snaps into, or -1.
## `filled` holds slot indices already locked.
static func snap_slot(figure: Dictionary, filled: Array, piece: Dictionary) -> int:
	var slots: Array = figure.get("pieces", [])
	for i in range(slots.size()):
		if filled.has(i):
			continue
		if same_shape(slots[i], piece, SNAP_TOL):
			return i
	return -1


## Problems with a figure's hidden arrangement; empty when it is a valid tangram figure.
static func validate(figure: Dictionary) -> Array:
	var problems: Array = []
	var slots: Array = figure.get("pieces", [])
	var counts := {"LT": 0, "MT": 0, "ST": 0, "SQ": 0, "PG": 0}
	var polys: Array = []
	for p in slots:
		counts[p["type"]] = int(counts.get(p["type"], 0)) + 1
		polys.append(vertices(p))
	if slots.size() != 7:
		problems.append("%d pieces, need 7" % slots.size())
	for k in COUNTS:
		if counts[k] != COUNTS[k]:
			problems.append("%s count %d, need %d" % [k, counts[k], COUNTS[k]])
	if polys.is_empty():
		return problems
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for poly in polys:
		for v in poly:
			lo = lo.min(v)
			hi = hi.max(v)
	lo -= Vector2(0.1, 0.1)
	hi += Vector2(0.1, 0.1)
	var nx := int(ceil((hi.x - lo.x) / SAMPLE))
	var ny := int(ceil((hi.y - lo.y) / SAMPLE))
	var covered := PackedByteArray()
	covered.resize(nx * ny)
	var halo := PackedByteArray()
	halo.resize(nx * ny)
	var overlaps := 0
	var area_cells := 0
	for j in range(ny):
		for i in range(nx):
			var s := lo + Vector2((i + 0.5) * SAMPLE, (j + 0.5) * SAMPLE)
			var inside := 0
			var near := false
			for poly in polys:
				if _strictly_inside(poly, s):
					inside += 1
				if _inside_or_near(poly, s, DILATE):
					near = true
			var idx := j * nx + i
			if inside >= 1 or _any_inclusive(polys, s):
				covered[idx] = 1
				area_cells += 1
			if near:
				halo[idx] = 1
			if inside >= 2:
				overlaps += 1
	if overlaps > 0:
		problems.append("%d sample points inside two pieces (overlap)" % overlaps)
	var area := area_cells * SAMPLE * SAMPLE
	# Grid sampling with inclusive edges over-counts boundary samples by up to ~0.3 on lattice-aligned
	# figures. The smallest piece has area 1, so a missing or doubled piece is still caught at 0.5.
	if absf(area - 16.0) > 0.5:
		problems.append("covered area %.2f, need 16" % area)
	if not _connected(halo, nx, ny):
		problems.append("figure is not one connected shape")
	return problems


static func _any_inclusive(polys: Array, s: Vector2) -> bool:
	for poly in polys:
		if _inside_or_near(poly, s, 0.0):
			return true
	return false


static func _strictly_inside(poly: PackedVector2Array, s: Vector2) -> bool:
	var pos := 0
	var neg := 0
	for k in range(poly.size()):
		var a: Vector2 = poly[k]
		var b: Vector2 = poly[(k + 1) % poly.size()]
		var cr := (b - a).cross(s - a)
		if cr > EPS:
			pos += 1
		elif cr < -EPS:
			neg += 1
		else:
			return false
	return pos == poly.size() or neg == poly.size()


## Convex polygon test allowing the boundary, or within `dist` of it.
static func _inside_or_near(poly: PackedVector2Array, s: Vector2, dist: float) -> bool:
	var pos := 0
	var neg := 0
	for k in range(poly.size()):
		var a: Vector2 = poly[k]
		var b: Vector2 = poly[(k + 1) % poly.size()]
		var cr := (b - a).cross(s - a)
		if cr > EPS:
			pos += 1
		elif cr < -EPS:
			neg += 1
		if dist > 0.0 and absf(cr) / maxf((b - a).length(), EPS) <= dist:
			var t := clampf((s - a).dot(b - a) / maxf((b - a).length_squared(), EPS), 0.0, 1.0)
			if (a + (b - a) * t).distance_to(s) <= dist:
				return true
	return pos == 0 or neg == 0


static func _connected(mask: PackedByteArray, nx: int, ny: int) -> bool:
	var start := -1
	var total := 0
	for idx in range(mask.size()):
		if mask[idx] == 1:
			total += 1
			if start < 0:
				start = idx
	if start < 0:
		return false
	var seen := PackedByteArray()
	seen.resize(mask.size())
	var stack: Array = [start]
	seen[start] = 1
	var reached := 0
	while not stack.is_empty():
		var idx: int = stack.pop_back()
		reached += 1
		var i := idx % nx
		var j := idx / nx
		for n in [[i + 1, j], [i - 1, j], [i, j + 1], [i, j - 1]]:
			if n[0] < 0 or n[1] < 0 or n[0] >= nx or n[1] >= ny:
				continue
			var k: int = n[1] * nx + n[0]
			if mask[k] == 1 and seen[k] == 0:
				seen[k] = 1
				stack.append(k)
	return reached == total


static func figures() -> Array:
	return Figures.all()


## Plain-language name of a piece, with its turn: "Large triangle, turned 90°".
static func describe(p: Dictionary) -> String:
	var turn := (int(p["rot"]) * 45) % 360
	var text: String = PIECE_NAMES.get(p["type"], "Piece")
	if p["type"] == "PG" and bool(p["flip"]):
		text += ", flipped"
	if turn != 0:
		text += ", turned %d°" % turn
	return text
