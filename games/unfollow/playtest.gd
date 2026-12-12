extends RefCounted
## Facilitator-only playtest settings and a local event log for the M1 sessions.
## Nothing here touches the network. Settings come from command-line user args
## (`-- variant=B log=1 age=50-64`), environment variables (UNFOLLOW_VARIANT,
## UNFOLLOW_LOG, UNFOLLOW_AGE) or, on the web build, the page URL
## (`?variant=B&log=1&age=50-64`). Players never see these switches.
## When log=1, events are appended to user://unfollow_events.jsonl and echoed to
## the console as `UNFOLLOW_EVENT {...}` so a facilitator can read them.
const BUILD := "unfollow-route-playtest-2"
const LOG_PATH := "user://unfollow_events.jsonl"
const VARIANTS := {"A": 0, "B": 1, "C": 2, "D": 3}
const AGE_BANDS: Array[String] = ["40-49", "50-64", "65+"]
# Every event main.gd records. DESIGN.md "Local playtest events" documents them and tests/test_playtest.gd proves each one fires.
const EVENTS: Array[String] = ["session_started", "first_conversion", "first_release", "site_release", "run_ended", "replay_requested"]

var variant := "A"
var age_band := "unrecorded"
var logging := false
var log_path := LOG_PATH
var session := 0
var events: Array[Dictionary] = []

static func read_settings() -> Dictionary:
	var found := {}
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=", true, 1)
		if parts.size() == 2:
			found[parts[0].to_lower()] = parts[1]
	for key in ["variant", "log", "age"]:
		var env := OS.get_environment("UNFOLLOW_" + key.to_upper())
		if not env.is_empty():
			found[key] = env
	if OS.has_feature("web"):
		var query = JavaScriptBridge.eval("window.location.search", true)
		if typeof(query) == TYPE_STRING:
			for pair in (query as String).trim_prefix("?").split("&", false):
				var kv := pair.split("=", true, 1)
				if kv.size() == 2:
					found[kv[0].to_lower()] = kv[1].uri_decode()
	return found

func configure(settings: Dictionary) -> void:
	var requested := str(settings.get("variant", "A")).to_upper()
	variant = requested if VARIANTS.has(requested) else "A"
	var age := str(settings.get("age", ""))
	age_band = age if AGE_BANDS.has(age) else "unrecorded"
	logging = str(settings.get("log", "0")) in ["1", "true", "yes"]

func release_rule() -> int:
	return VARIANTS[variant]

func begin_session() -> void:
	session += 1

func record(event: String, seed_value: int, elapsed: float, extra: Dictionary = {}) -> void:
	if not logging:
		return
	var row := {
		"event": event,
		"build": BUILD,
		"variant": variant,
		"age_band": age_band,
		"session": session,
		"seed": seed_value,
		"elapsed": snappedf(elapsed, 0.01),
		"unix_time": int(Time.get_unix_time_from_system()),
	}
	row.merge(extra)
	events.append(row)
	var line := JSON.stringify(row)
	print("UNFOLLOW_EVENT ", line)
	var mode := FileAccess.READ_WRITE if FileAccess.file_exists(log_path) else FileAccess.WRITE
	var file := FileAccess.open(log_path, mode)
	if file == null:
		push_warning("UNFOLLOW event log unavailable: %s" % error_string(FileAccess.get_open_error()))
		return
	file.seek_end()
	file.store_line(line)
