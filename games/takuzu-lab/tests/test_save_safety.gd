extends SceneTree
## Progress is safe (QA checklist P1): a save that cannot be written in full never replaces the
## previous one. Covers a short write on a full phone (scripts/safe_file.gd refuses a temporary
## file whose contents differ from what was meant to be written) and a write that cannot even
## open its file (the game's own save returns false and the old save is untouched); then a normal
## save still works. The game's save script is found by name; its save path is its user:// .json
## constant.
const SafeFile = preload("res://scripts/safe_file.gd")
const CANDIDATES := ["res://scripts/progress.gd", "res://scripts/local_store.gd", "res://scripts/progress_store.gd"]

var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	call_deferred("_run")


## Takuzu Lab saves with write(mode, day, puzzle, board, path); this copy of the shared test
## adapts to that signature.
func _save_script() -> Script:
	if ResourceLoader.exists("res://scripts/progress_store.gd"):
		return load("res://scripts/progress_store.gd")
	for path in CANDIDATES:
		if ResourceLoader.exists(path):
			var s: Script = load(path)
			for m in s.get_script_method_list():
				if m["name"] in ["save", "write"] and m["args"].size() == 1:
					return s
	return null


func _save_path(s: Script) -> String:
	var consts := s.get_script_constant_map()
	for k in consts:
		var v: Variant = consts[k]
		if v is String and (v as String).begins_with("user://") and (v as String).ends_with(".json"):
			return v
	return ""


func _call_save(s: Script, data: Dictionary) -> bool:
	if s.resource_path.ends_with("progress_store.gd"):
		return bool(s.call("write", "level", str(data["probe"]), {"size": 4, "seed": 1, "level": 0}, [[0, 0, 0, 0]]))
	for m in s.get_script_method_list():
		if m["name"] in ["save", "write"] and m["args"].size() == 1:
			return bool(s.call(m["name"], data))
	return false


func _write_raw(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _run() -> void:
	# 1. The verifier itself.
	var temp := "user://save_safety_probe.json.tmp"
	_write_raw(temp, "{\"level\": 3}")
	expect(SafeFile.verified(temp, "{\"level\": 3}"), "a complete temporary file is accepted")
	_write_raw(temp, "{\"level\": ")
	expect(not SafeFile.verified(temp, "{\"level\": 3}"), "a short temporary file is refused")
	expect(not FileAccess.file_exists(temp), "a refused temporary file is removed")

	# 2. The game's own save, when the temporary file cannot be opened (a directory sits there).
	var script := _save_script()
	expect(script != null, "the game has a save script with save(state) or write(state)")
	if script != null:
		var path := _save_path(script)
		expect(path != "", "the save script names a user:// .json path")
		if path != "":
			var had := FileAccess.file_exists(path)
			var before := FileAccess.get_file_as_string(path) if had else ""
			_write_raw(path, "{\"probe\": \"previous save\"}")
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path + ".tmp"))
			expect(not _call_save(script, {"probe": "new save"}), "a save that cannot be written reports failure")
			expect(FileAccess.get_file_as_string(path) == "{\"probe\": \"previous save\"}", "the previous save is untouched")
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + ".tmp"))
			expect(_call_save(script, {"probe": "new save"}), "with room again, saving works")
			var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			expect(saved is Dictionary and str(saved.get("day", "")) == "new save", "the new save holds what was saved")
			if had:
				_write_raw(path, before)
			else:
				DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("save safety: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
