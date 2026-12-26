extends RefCounted
## What the solved screen says about a climb.
const Rules = preload("res://scripts/rules.gd")


static func route_text(level: Dictionary, path: Array) -> String:
	return " → ".join(PackedStringArray([level["start"]] + path))


static func climb_text(level: Dictionary, path: Array) -> String:
	if not Rules.complete(level, path):
		return ""
	if path.size() <= int(level["par"]):
		return str(TranslationServer.translate("%d steps. No climb is shorter.")) % path.size()
	return str(TranslationServer.translate("%d steps. It can be done in %d.")) % [path.size(), int(level["par"])]
