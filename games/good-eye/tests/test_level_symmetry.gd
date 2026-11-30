extends SceneTree
## No two levels are the same shape (QA checklist L3). Each outline is centred on its vertex
## mean and reduced to one key under the eight square symmetries (four quarter turns, each
## with or without a mirror), rounded to 0.01. The eight symmetries are the ones that keep
## the button grid of 18 line angles unchanged. Good Eye has no symbols to relabel.
## Duplicates are reported as pairs; levels are generated data and are not edited here.

const Factory = preload("res://scripts/shape_factory.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _key(shape: PackedVector2Array) -> String:
	var mean := Vector2.ZERO
	for point in shape:
		mean += point
	mean /= float(shape.size())
	var best := ""
	for mirror in [false, true]:
		for quarter in range(4):
			var mapped: Array[String] = []
			for point in shape:
				var p: Vector2 = point - mean
				if mirror:
					p.x = -p.x
				for turn in range(quarter):
					p = Vector2(-p.y, p.x)
				mapped.append("%d,%d" % [roundi(p.x * 100.0), roundi(p.y * 100.0)])
			mapped.sort()
			var candidate := ";".join(mapped)
			if best.is_empty() or candidate < best:
				best = candidate
	return best


## The same outline turned a quarter and mirrored must give the same key, or the key is not a symmetry key.
func _transformed(shape: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for point in shape:
		var turned := Vector2(-point.y, point.x)
		out.append(Vector2(-turned.x, turned.y))
	return out


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var first_seen := {}
	var duplicates: Array[String] = []
	for i in range(Factory.COUNT):
		var shape: PackedVector2Array = Factory.make_level(i)
		var key := _key(shape)
		var rotated := _transformed(shape)
		expect(_key(rotated) == key, "level %d key is the same after a quarter turn" % (i + 1))
		if first_seen.has(key):
			duplicates.append("level %d and level %d" % [first_seen[key] + 1, i + 1])
		else:
			first_seen[key] = i

	expect(first_seen.size() == Factory.COUNT, "%d levels give %d distinct shapes" % [Factory.COUNT, first_seen.size()])
	for pair in duplicates:
		push_error("DUPLICATE: " + pair)
	print("levels checked: %d, distinct shape keys: %d, duplicate pairs: %s" % [
		Factory.COUNT, first_seen.size(), "none" if duplicates.is_empty() else ", ".join(duplicates)])
	print("Good Eye level symmetry: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
