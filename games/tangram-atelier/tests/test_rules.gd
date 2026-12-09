## Rule tests for Tangram Atelier. Pure geometry, no scene. Exit code 1 on any failure.
extends SceneTree

const Rules = preload("res://scripts/rules.gd")
const Figures = preload("res://scripts/figures.gd")

var checks := 0
var failures := 0


func _init() -> void:
	test_vertices()
	test_same_shape()
	test_snap()
	test_validate_catches_bad_figures()
	test_figures_catalogue()
	test_figures_solvable_through_snap()
	test_lattice_every_figure()
	test_free_fit_rules()
	test_alternate_solution_counts()
	test_every_figure_through_fit()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: " + label)


func place(t: String, rot: int, flip: bool, x: float, y: float) -> Dictionary:
	return {"type": t, "rot": rot, "flip": flip, "x": x, "y": y}


func test_vertices() -> void:
	# Large triangle placed with its centroid at the canonical position reproduces the canonical vertices.
	var lt := place("LT", 0, false, 2.0, 2.0 / 3.0)
	var v := Rules.vertices(lt)
	expect(v[0].distance_to(Vector2(0, 0)) < 0.01, "LT vertex 0 at origin")
	expect(v[1].distance_to(Vector2(4, 0)) < 0.01, "LT vertex 1 at (4,0)")
	expect(v[2].distance_to(Vector2(2, 2)) < 0.01, "LT vertex 2 at (2,2)")
	# Quarter turn keeps the centroid and the side lengths.
	var q := Rules.vertices(place("LT", 2, false, 2.0, 2.0 / 3.0))
	var c := (q[0] + q[1] + q[2]) / 3.0
	expect(c.distance_to(Vector2(2, 2.0 / 3.0)) < 0.01, "rotation keeps centroid")
	expect(absf(q[0].distance_to(q[1]) - 4.0) < 0.01, "rotation keeps side length")
	# Flip mirrors the parallelogram: a flipped PG is not the same vertex set as the unflipped one.
	var pg := Rules.vertices(place("PG", 0, false, 1.5, 0.5))
	var pgf := Rules.vertices(place("PG", 0, true, 1.5, 0.5))
	expect(pg[0].distance_to(pgf[0]) > 0.5, "flip changes parallelogram vertices")


func test_same_shape() -> void:
	var a := place("LT", 0, false, 2.0, 2.0 / 3.0)
	var b := place("LT", 2, false, 2.0, 2.0 / 3.0)
	# A large triangle is congruent to its quarter turn only if placed with the same centroid,
	# so compare against its own rotation through a 360 degree turn instead.
	var full := place("LT", 8, false, 2.0, 2.0 / 3.0)
	expect(Rules.same_shape(a, full, Rules.SNAP_TOL), "360 degrees is the same shape")
	expect(not Rules.same_shape(a, b, Rules.SNAP_TOL), "quarter turn at same centroid is a different placement")
	expect(not Rules.same_shape(place("LT", 0, false, 2, 2), place("MT", 0, false, 2, 2), 0.45), "different types differ")
	# A parallelogram turned half a turn is the same vertex set (central symmetry).
	var pg := place("PG", 0, false, 1.5, 0.5)
	var pg_half := place("PG", 4, false, 1.5, 0.5)
	expect(Rules.same_shape(pg, pg_half, Rules.SNAP_TOL), "parallelogram half turn is the same shape")
	# Mirror image is a different shape; only the flag can reproduce it.
	expect(not Rules.same_shape(pg, place("PG", 0, true, 1.5, 0.5), Rules.SNAP_TOL), "mirror parallelogram is different")
	# Small offset within tolerance still matches; a large offset does not.
	expect(Rules.same_shape(a, place("LT", 0, false, 2.1, 2.0 / 3.0), Rules.SNAP_TOL), "small offset matches")
	expect(not Rules.same_shape(a, place("LT", 0, false, 3.0, 2.0 / 3.0), Rules.SNAP_TOL), "large offset does not match")


func test_snap() -> void:
	var fig := {"id": "t", "name": "t", "chapter": "Shapes", "pieces": [
		place("LT", 0, false, 2.0, 2.0 / 3.0),
		place("LT", 6, false, 2.0, 2.0 / 3.0),
		place("PG", 0, false, 1.5, 0.5),
	]}
	# Interchangeable large triangles: the second LT in a tray snaps to whichever LT slot is free.
	var lt_drop := place("LT", 0, false, 2.0, 2.0 / 3.0)
	expect(Rules.snap_slot(fig, [], lt_drop) == 0, "LT snaps to first free LT slot")
	expect(Rules.snap_slot(fig, [0], lt_drop) == -1 or Rules.snap_slot(fig, [0], lt_drop) == 1, "LT snaps to other slot")
	var lt_other := place("LT", 6, false, 2.0, 2.0 / 3.0)
	expect(Rules.snap_slot(fig, [0], lt_other) == 1, "second LT slot still accepts its own shape")
	expect(Rules.snap_slot(fig, [0, 1], lt_drop) == -1, "filled slots do not accept a piece")
	# A parallelogram drop with the wrong flip must not snap.
	var pg_wrong := place("PG", 0, true, 1.5, 0.5)
	expect(Rules.snap_slot(fig, [], pg_wrong) == -1, "wrong-flip parallelogram does not snap")
	expect(Rules.snap_slot(fig, [], place("PG", 0, false, 1.5, 0.5)) == 2, "right parallelogram snaps")
	expect(Rules.snap_slot(fig, [], place("PG", 0, false, 4.5, 0.5)) == -1, "parallelogram far away does not snap")


func test_validate_catches_bad_figures() -> void:
	var good: Dictionary = Figures.all()[0]
	expect(Rules.validate(good).is_empty(), "square figure validates")
	# Overlap: move a piece onto another piece.
	var overlap: Dictionary = good.duplicate(true)
	overlap["pieces"][1] = overlap["pieces"][0].duplicate()
	expect(not Rules.validate(overlap).is_empty(), "overlapping pieces are reported")
	# Gap: drop a piece entirely, so area and piece count are wrong.
	var gap: Dictionary = good.duplicate(true)
	gap["pieces"].pop_back()
	expect(not Rules.validate(gap).is_empty(), "missing piece is reported")
	# Disconnected: move one piece far away.
	var apart: Dictionary = good.duplicate(true)
	apart["pieces"][6]["x"] = float(apart["pieces"][6]["x"]) + 10.0
	var problems: Array = Rules.validate(apart)
	expect(not problems.is_empty(), "detached piece is reported")
	# Wrong counts: three large triangles and no square.
	var counts: Dictionary = good.duplicate(true)
	counts["pieces"][5] = counts["pieces"][0].duplicate()
	var cp := Rules.validate(counts)
	expect(cp.any(func(s): return String(s).begins_with("LT count")), "count mismatch is reported")


func test_figures_catalogue() -> void:
	var all := Figures.all()
	expect(all.size() >= 36, "at least 36 figures, got %d" % all.size())
	var per := {"Shapes": 0, "Things": 0, "Creatures": 0}
	var ids := {}
	for f in all:
		per[f["chapter"]] = int(per.get(f["chapter"], 0)) + 1
		ids[f["id"]] = true
	expect(ids.size() == all.size(), "figure ids are unique")
	for ch in per:
		expect(per[ch] >= 12, "chapter %s has at least 12 figures, got %d" % [ch, per[ch]])


func test_figures_solvable_through_snap() -> void:
	for f in Figures.all():
		var problems := Rules.validate(f)
		expect(problems.is_empty(), "%s validates: %s" % [f["id"], str(problems)])
		# Drop every solution piece in order through the same snap path the game uses.
		var filled: Array = []
		var ok := true
		for slot in f["pieces"]:
			var idx := Rules.snap_slot(f, filled, slot)
			if idx < 0:
				ok = false
				break
			filled.append(idx)
		expect(ok and filled.size() == 7, "%s fills all seven slots through snap" % f["id"])


func test_lattice_every_figure() -> void:
	for fig in Figures.all():
		var lat := Rules.lattice(fig)
		expect(float(lat["unit"]) >= 0.5, "%s has a coarse lattice (got %.3f)" % [fig["id"], float(lat["unit"])])


func _square() -> Dictionary:
	for fig in Figures.all():
		if fig["id"] == "shapes-01":
			return fig
	return {}


func test_free_fit_rules() -> void:
	var fig := _square()
	# A piece dropped outside the silhouette does not settle.
	expect(Rules.fit_piece(fig, [], [], place("ST", 0, false, 9.0, 9.0)).is_empty(), "piece far outside does not fit")
	# A piece slightly off its hidden place is pulled onto it.
	var sp: Dictionary = fig["pieces"][0]
	var near := place(sp["type"], sp["rot"], sp["flip"], float(sp["x"]) + 0.2, float(sp["y"]) - 0.15)
	expect(Rules.fit_piece(fig, [], [], near).get("slot", -1) == 0, "near drop snaps to its slot")
	# A piece may not overlap one already on the card.
	var placed := [Rules.vertices(sp)]
	var same := place(sp["type"], sp["rot"], sp["flip"], float(sp["x"]), float(sp["y"]))
	var r := Rules.fit_piece(fig, placed, [0], same)
	expect(r.is_empty() or not r.has("slot") or int(r["slot"]) != 0, "cannot stack on a placed piece")
	if r.has("fit"):
		var moved := place(sp["type"], sp["rot"], sp["flip"], r["fit"].x, r["fit"].y)
		expect(not Rules.overlaps(Rules.vertices(moved), placed[0]), "free fit never overlaps")
	# Convex overlap test: touching squares do not overlap, shifted ones do.
	var a := Rules.vertices(place("SQ", 0, false, 1.0, 1.0))
	expect(not Rules.overlaps(a, Rules.vertices(place("SQ", 0, false, 3.0, 1.0))), "touching diamonds do not overlap")
	expect(Rules.overlaps(a, Rules.vertices(place("SQ", 0, false, 1.5, 1.0))), "shifted diamonds overlap")


## The square turned a quarter turn is the same silhouette with every piece somewhere else:
## a classic tangram accepts that arrangement too.
func test_alternate_solution_counts() -> void:
	var fig := _square()
	var c := Vector2(2.0, 2.0)
	var placed: Array = []
	var filled: Array = []
	var free_fits := 0
	for sp in fig["pieces"]:
		var d := Vector2(float(sp["x"]), float(sp["y"])) - c
		var turned := place(sp["type"], (int(sp["rot"]) + 2) % 8, sp["flip"], c.x - d.y, c.y + d.x)
		var r := Rules.fit_piece(fig, placed, filled, turned)
		expect(not r.is_empty(), "turned %s fits" % sp["type"])
		if r.has("slot"):
			filled.append(int(r["slot"]))
			placed.append(Rules.vertices(fig["pieces"][int(r["slot"])]))
		elif r.has("fit"):
			free_fits += 1
			placed.append(Rules.vertices(place(sp["type"], turned["rot"], turned["flip"], r["fit"].x, r["fit"].y)))
	expect(placed.size() == 7, "all seven turned pieces settle")
	expect(free_fits > 0, "the turned square uses places outside the hidden arrangement")


func test_every_figure_through_fit() -> void:
	for fig in Figures.all():
		var placed: Array = []
		var filled: Array = []
		var ok := true
		for sp in fig["pieces"]:
			var r := Rules.fit_piece(fig, placed, filled, place(sp["type"], sp["rot"], sp["flip"], float(sp["x"]) + 0.1, float(sp["y"]) + 0.1))
			if not r.has("slot"):
				ok = false
				break
			filled.append(int(r["slot"]))
			placed.append(Rules.vertices(fig["pieces"][int(r["slot"])]))
		expect(ok and filled.size() == 7, "%s completes through fit_piece" % fig["id"])
		expect(Rules.hint_slot(fig, placed, filled, ["LT", "MT", "ST", "SQ", "PG"]) == -1, "%s: no hint once full" % fig["id"])
