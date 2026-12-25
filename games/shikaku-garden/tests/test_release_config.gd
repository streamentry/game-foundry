extends SceneTree
## What a store build of this version must carry, checked against the export settings.

const Main = preload("res://scripts/main.gd")
var failures := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		push_error("FAIL: " + label)
		failures += 1


func _initialize() -> void:
	var presets := FileAccess.get_file_as_string("res://export_presets.cfg")
	check(presets.contains("version/code=%d\n" % Main.RELEASE), "RELEASE rises with the store build number")
	check(presets.contains('version/name="%s"' % ProjectSettings.get_setting("application/config/version")), "statistics report the store version")
	check(ProjectSettings.get_setting("editor_plugins/enabled", PackedStringArray()).has("res://addons/foundry_review/plugin.cfg"), "Google's review library is added to Android exports")
	check(FileAccess.file_exists("res://addons/foundry_review/foundry_review.gdextension"), "the iOS review library is present")
	check(presets.contains("ITSAppUsesNonExemptEncryption</key><false/>") and FileAccess.file_exists("res://addons/foundry_apple_net/foundry_apple_net.gdextension"),
		"the encryption answer comes with Apple's own encryption")
	for kind in ["product_interaction", "device_id"]:
		check(presets.contains("privacy/collected_data/%s/collected=true" % kind) and presets.contains("privacy/collected_data/%s/linked_to_user=false" % kind),
			"the privacy manifest declares the usage statistics: " + kind)
	check(presets.count("scripts/foundry/catalog_siblings.gd") == 2 and presets.count("scripts/foundry/cross_promo.gd") == 2, "kit parts the game does not use stay out of both store builds")
	check(presets.contains('application/min_ios_version="15.0"'), "the minimum iOS fits the Apple network add-on")
	print("test_release_config failures = ", failures)
	quit(1 if failures else 0)
