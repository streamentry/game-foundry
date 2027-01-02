extends "res://tests/harness.gd"
## What a store build of this version must carry, read from the project and export settings:
## the name and ids, version 1.0.0 build 1, portrait on a 375-wide canvas, the wiring of the
## usage statistics (and that no telemetry.cfg is in the project), the review add-on, the fonts
## with their licences, no network code outside the vendored kit and no third-party SDK.

const Main = preload("res://scripts/main.gd")
const ID := "com.streamentry.royalur"


func run() -> void:
	label = "test_release_config"
	# A Windows checkout may hold these files with CRLF line ends.
	var project := FileAccess.get_file_as_string("res://project.godot").replace("\r\n", "\n")
	var version: String = ProjectSettings.get_setting("application/config/version")
	expect(ProjectSettings.get_setting("application/config/name") == "Royal Ur", "the name under the home-screen icon is Royal Ur")
	expect(version == "1.0.0", "version 1.0.0 (%s)" % version)
	expect(ProjectSettings.get_setting("application/config/icon") == "res://icon.png", "the project's icon")
	expect(Main.RELEASE == 1, "build 1 in the review gate")
	expect(ProjectSettings.get_setting("display/window/size/viewport_width") == 375 and ProjectSettings.get_setting("display/window/size/viewport_height") == 600, "a 375 x 600 canvas")
	expect(ProjectSettings.get_setting("display/window/stretch/mode") == "canvas_items" and ProjectSettings.get_setting("display/window/stretch/aspect") == "expand", "that stretches by expanding")
	expect(ProjectSettings.get_setting("display/window/handheld/orientation") == 1, "portrait")
	expect(str(ProjectSettings.get_setting("rendering/renderer/rendering_method")) == "gl_compatibility", "the Compatibility renderer")
	expect(ProjectSettings.get_setting("application/config/quit_on_go_back") == false, "Android's back button is handled by the game")
	expect(project.contains('FoundryTelemetry="*res://scripts/telemetry/telemetry.gd"\nFoundryAppleNet="*res://addons/foundry_apple_net/apple_net.gd"\n'), "the statistics autoload, then Apple's own sender")
	expect(root.get_node_or_null("/root/FoundryTelemetry") != null, "the statistics autoload runs")
	expect(not FileAccess.file_exists("res://telemetry.cfg"), "no telemetry.cfg in the project")
	expect(not root.get_node("/root/FoundryTelemetry").available(), "so this build sends nothing")
	expect(FileAccess.file_exists("res://addons/foundry_apple_net/foundry_apple_net.gdextension"), "Apple's encryption add-on is here")
	expect(FileAccess.file_exists("res://addons/foundry_review/foundry_review.gdextension")
		and "res://addons/foundry_review/plugin.cfg" in ProjectSettings.get_setting("editor_plugins/enabled", PackedStringArray()), "the review add-on is in the build")
	var main_src := FileAccess.get_file_as_string("res://scripts/main.gd")
	expect(main_src.count("maybe_request_review(") == 1 and main_src.contains("review.record_completion("), "the review request has one place: after a finished, saved game")
	expect(not main_src.to_lower().contains("localnotification"), "no reminder is scheduled")
	# Only the allowlisted events are ever tracked.
	var allowed: Array = ["level_start", "level_complete", "hint_used", "tutorial_complete"]
	var tracked := 0
	var rx := RegEx.create_from_string('_track\\("([a-z_]+)"')
	for file: String in DirAccess.get_files_at("res://scripts"):
		if not file.ends_with(".gd"):
			continue
		var code := FileAccess.get_file_as_string("res://scripts/" + file)
		for m in rx.search_all(code):
			tracked += 1
			expect(allowed.has(m.get_string(1)), "%s tracks only allowlisted events (%s)" % [file, m.get_string(1)])
		for api in ["HTTPRequest", "HTTPClient", "StreamPeerTCP", "WebSocketPeer", "PacketPeerUDP"]:
			expect(not code.contains(api), "%s uses no network API (%s): only the vendored statistics kit may" % [file, api])
	expect(tracked >= 4, "the four events are tracked (%d)" % tracked)
	var settings := FileAccess.get_file_as_string("res://scripts/settings_sheet.gd")
	expect(settings.contains("Telemetry.switch_in(body)") and settings.contains("Telemetry.privacy_link_in(body)") and settings.contains('"TermsButton"'), "the settings place the statistics switch and the two legal buttons")
	expect(settings.contains('TERMS_URL := "https://runlumi.app/games/terms/"'), "the terms are the runlumi.app page")
	for file2 in ["res://fonts/Piazzolla-Variable.ttf", "res://fonts/SourceSans3-Variable.ttf", "res://fonts/OFL-Piazzolla.txt",
			"res://fonts/OFL-SourceSans3.txt", "res://assets/sfx/CREDITS.txt", "res://i18n/strings.csv"]:
		expect(FileAccess.file_exists(file2), "%s exists" % file2)
	expect(ResourceLoader.exists("res://i18n/strings.en.translation"), "the English table is imported")
	for lib in ["firebase", "admob", "appsflyer", "adjust", "facebook", "unityads"]:
		expect(not project.to_lower().contains(lib), "no %s in the project settings" % lib)
	_presets()


## The store builds. A release cannot be made without export_presets.cfg, so its absence fails.
func _presets() -> void:
	if not FileAccess.file_exists("res://export_presets.cfg"):
		expect(false, "export_presets.cfg is missing: the store build settings are not written yet")
		return
	var presets := FileAccess.get_file_as_string("res://export_presets.cfg").replace("\r\n", "\n")
	expect(presets.contains('application/bundle_identifier="%s"' % ID), "the iOS bundle id is %s" % ID)
	expect(presets.contains('package/unique_name="%s"' % ID), "the Android package is %s" % ID)
	expect(presets.contains('package/name="Royal Ur"'), "the Android home-screen label is Royal Ur")
	expect(presets.contains('application/short_version="1.0.0"') and presets.contains('version/name="1.0.0"'), "both stores are told 1.0.0")
	expect(presets.contains('application/version="1"') and presets.contains("version/code=1\n"), "build 1 on both stores")
	expect(presets.count('include_filter="telemetry.cfg"') == 2, "both store builds carry the settings file written at release")
	expect(presets.contains("permissions/internet=true") and presets.contains("permissions/vibrate=true"), "Android may send statistics and vibrate")
	expect(presets.contains("ITSAppUsesNonExemptEncryption</key><false/>"), "the encryption answer comes with Apple's own encryption")
	for kind in ["product_interaction", "device_id", "coarse_location"]:
		for answer in ["collected=true", "linked_to_user=false", "used_for_tracking=false", "collection_purposes=1"]:
			expect(presets.contains("privacy/collected_data/%s/%s" % [kind, answer]), "privacy manifest: %s %s" % [kind, answer])
	expect(presets.contains('application/min_ios_version="15.0"'), "iOS 15 or newer")
	expect(presets.count('exclude_filter="tests/*, tools/*, art/*, icon_fg.png, icon_bg.png, icon_mono.png, docs/*"') == 2, "tests, tools, art sources and docs stay out of the store builds")
	for icon in ["res://icon.png", "res://icon_fg.png", "res://icon_bg.png", "res://icon_mono.png"]:
		expect(FileAccess.file_exists(icon), "%s exists" % icon)
	for lib in ["firebase", "admob", "appsflyer", "adjust", "facebook", "unityads"]:
		expect(not presets.to_lower().contains(lib), "no %s in the presets" % lib)
