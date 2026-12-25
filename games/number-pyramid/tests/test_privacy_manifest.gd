extends SceneTree
## The iOS export declares exactly what the usage statistics collect: product interaction, the random
## install id and the country the server derives from the request (coarse location). Analytics only,
## not linked to the player, no tracking.

const TYPES := ["coarse_location", "device_id", "product_interaction"]
const ANALYTICS := 1
const PREFIX := "privacy/collected_data/"

var failures := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		push_error("FAIL: " + label)
		failures += 1


func _initialize() -> void:
	var presets := ConfigFile.new()
	check(presets.load("res://export_presets.cfg") == OK, "export_presets.cfg loads")
	var options := ""
	for section in presets.get_sections():
		if presets.get_value(section, "platform", "") == "iOS":
			options = section + ".options"
	check(options != "", "there is an iOS preset")
	var declared: Array = []
	if options != "":
		for key in presets.get_section_keys(options):
			if key.begins_with(PREFIX) and key.ends_with("/collected") and presets.get_value(options, key):
				declared.append(key.trim_prefix(PREFIX).trim_suffix("/collected"))
		declared.sort()
		for type in declared:
			check(presets.get_value(options, PREFIX + type + "/linked_to_user", true) == false, type + " is not linked to the player")
			check(presets.get_value(options, PREFIX + type + "/used_for_tracking", true) == false, type + " is not used for tracking")
			check(presets.get_value(options, PREFIX + type + "/collection_purposes", 0) == ANALYTICS, type + " is for analytics only")
	check(declared == TYPES, "declared data types are %s, expected %s" % [declared, TYPES])
	print("test_privacy_manifest failures = ", failures)
	quit(1 if failures else 0)
