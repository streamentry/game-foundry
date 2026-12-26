extends SceneTree
## Every colour pair in DESIGN.md's token table: text at least 4.5:1 on its surface, and marks
## at least 3:1 against what they sit on, in both looks. Prints checks=N failures=M.

const Palette = preload("res://scripts/palette.gd")
const Look = preload("res://scripts/kit/skin.gd")

const TEXT := [["ink", "ground"], ["ink", "panel"], ["soft", "ground"], ["soft", "panel"], ["on_leaf", "leaf"]]
const MARKS := [["line", "lacquer"], ["black", "lacquer"], ["shell", "lacquer"], ["breath", "lacquer"],
	["black_mark", "black"], ["shell_mark", "shell"], ["on_breath", "breath"], ["black", "shell"], ["shell", "black"]]

var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	for name in ["day", "dusk"]:
		var pal: Dictionary = Palette.DAY if name == "day" else Palette.DUSK
		for pair in TEXT:
			var ratio := Look.contrast(pal[pair[0]], pal[pair[1]])
			expect(ratio >= 4.5, "%s: text %s on %s is %.2f:1, need 4.5" % [name, pair[0], pair[1], ratio])
		for pair in MARKS:
			var ratio2 := Look.contrast(pal[pair[0]], pal[pair[1]])
			expect(ratio2 >= 3.0, "%s: mark %s on %s is %.2f:1, need 3" % [name, pair[0], pair[1], ratio2])
	print("looks checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
