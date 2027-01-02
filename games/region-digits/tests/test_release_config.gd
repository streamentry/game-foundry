extends SceneTree
## What a store build of this version must carry, checked against the export settings: the release
## numbers, the encryption and privacy answers, the statistics settings and the review request.
## Prints checks=N failures=M; exits 1 on any failure.

const Main = preload("res://scripts/main.gd")
var failures := 0
var checks := 0


func check(ok: bool, label: String) -> void:
	checks += 1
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
	# TODO(release): the App Store profile is registered at release time. Until then it is empty;
	# once it is set it must be a real profile id. An empty one cannot be signed for the store.
	var profile := RegEx.create_from_string('application/provisioning_profile_uuid_release="([0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12})?"')
	check(profile.search(presets) != null, "the App Store profile is empty (TODO at release) or a real profile id")
	if presets.contains('application/provisioning_profile_uuid_release=""'):
		print("TODO at release: register the App Store profile and put its id in export_presets.cfg")
	check(presets.contains('application/bundle_identifier="com.streamentry.regiondigits"'), "the iOS build is com.streamentry.regiondigits")
	check(presets.contains('package/unique_name="com.streamentry.regiondigits"'), "the Android build is com.streamentry.regiondigits")
	check(presets.contains('package/name="Region Digits"') and ProjectSettings.get_setting("application/config/name") == "Region Digits",
		"the game is called Region Digits")
	check(presets.contains("permissions/internet=true"), "Android may send the usage statistics")
	check(presets.contains("permissions/vibrate=true"), "Android may play the haptics the game asks for")
	check(presets.count('include_filter="telemetry.cfg"') == 2, "both store builds carry the statistics settings")
	check(FileAccess.file_exists("res://addons/foundry_review/foundry_review.gdextension")
		and "res://addons/foundry_review/plugin.cfg" in ProjectSettings.get_setting("editor_plugins/enabled", PackedStringArray()),
		"the store's own review request is in the build")
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
