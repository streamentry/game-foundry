extends SceneTree
## Display settings: defaults for old saves, validation of bad values, round trip,
## and a corrupt file. Prints "Settings: N checks, M failures".
const Settings = preload("res://scripts/settings.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if FileAccess.file_exists(Settings.FILE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.FILE_PATH))
	var base: Dictionary = Settings.defaults()
	expect(not bool(base["reduced_motion"]) and float(base["text_scale"]) == 1.0, "defaults are motion on and 100% text")
	var old: Dictionary = Settings.validated({"reduced_motion": true})
	expect(bool(old["reduced_motion"]) and float(old["text_scale"]) == 1.0, "an old save without text size defaults to 100%")
	expect(float(Settings.validated({"text_scale": 1.25})["text_scale"]) == 1.25, "125% is kept")
	expect(float(Settings.validated({"text_scale": 1.5})["text_scale"]) == 1.5, "150% is kept")
	expect(float(Settings.validated({"text_scale": 2.0})["text_scale"]) == 1.0, "an unsupported size falls back to 100%")
	expect(float(Settings.validated({"text_scale": "big"})["text_scale"]) == 1.0, "a text size that is not a number falls back to 100%")
	expect(float(Settings.validated({"text_scale": 1})["text_scale"]) == 1.0, "an integer 1 means 100%")
	expect(not bool(Settings.validated({"reduced_motion": "yes"})["reduced_motion"]), "reduce motion must be a true boolean")
	expect(Settings.validated("garbage") == Settings.defaults(), "a non-dictionary falls back to defaults")
	expect(Settings.save_settings({"reduced_motion": true, "text_scale": 1.5}), "settings save")
	var loaded: Dictionary = Settings.load_settings()
	expect(bool(loaded["reduced_motion"]) and float(loaded["text_scale"]) == 1.5, "settings survive a round trip")
	var file := FileAccess.open(Settings.FILE_PATH, FileAccess.WRITE)
	file.store_string("{{ not json")
	file.close()
	expect(Settings.load_settings() == Settings.defaults(), "a corrupt settings file loads as defaults")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.FILE_PATH))
	print("Settings: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
