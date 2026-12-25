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
	var version: String = ProjectSettings.get_setting("application/config/version")
	check(presets.contains("version/code=%d\n" % Main.RELEASE), "RELEASE rises with the Android build number")
	check(presets.contains('application/version="%d"' % Main.RELEASE), "RELEASE rises with the iOS build number")
	check(presets.contains('version/name="%s"' % version) and presets.contains('application/short_version="%s"' % version),
		"statistics report the store version on both platforms")
	check(presets.contains("ITSAppUsesNonExemptEncryption</key><false/>") and FileAccess.file_exists("res://addons/foundry_apple_net/foundry_apple_net.gdextension"),
		"the encryption answer comes with Apple's own encryption")
	for kind in ["product_interaction", "device_id", "coarse_location"]:
		for answer in ["collected=true", "linked_to_user=false", "used_for_tracking=false", "collection_purposes=1"]:
			check(presets.contains("privacy/collected_data/%s/%s" % [kind, answer]),
				"the privacy manifest declares the usage statistics: %s %s" % [kind, answer])
	check(presets.contains('application/min_ios_version="15.0"'), "the minimum iOS fits the Apple network add-on")
	# The first draft carried another game's profile, which cannot sign this one.
	check(presets.contains('application/provisioning_profile_uuid_release="792cae86-8ee9-475a-a495-174b4ac9c3a4"'),
		"the App Store profile is the one registered for com.streamentry.reversitable")
	check(presets.count("com.streamentry.reversitable") == 2, "both store builds use this game's own id")
	check(ProjectSettings.get_setting("display/window/size/viewport_width") == 375
		and ProjectSettings.get_setting("display/window/size/viewport_height") == 600,
		"the canvas is the smallest phone window, so text is never shrunk below its size")
	check(presets.contains("permissions/internet=true"), "Android may send the usage statistics")
	check(presets.contains("permissions/vibrate=true"), "Android may play the haptics the game asks for")
	check(presets.count('include_filter="telemetry.cfg"') == 2, "both store builds carry the statistics settings")
	print("test_release_config failures = ", failures)
	quit(1 if failures else 0)
