extends RefCounted
## Settings and the all-walks total, kept only on this device (user:// storage).
## Nothing here is sent anywhere.
const DEFAULT_PATH := "user://unfollow_local.cfg"
var path: String
var gentle := false
var reduced_motion := false
var sound := true
var total_freed := 0

func _init(store_path: String = DEFAULT_PATH) -> void:
	path = store_path

## A missing file keeps the defaults silently. A corrupt file also keeps the
## defaults, with a warning; a value of the wrong type keeps its default.
func load_from_disk() -> void:
	var cfg := ConfigFile.new()
	var err := cfg.load(path)
	if err == ERR_FILE_NOT_FOUND:
		return
	if err != OK:
		push_warning("Unfollow: saved settings could not be read (error %d); using defaults" % err)
		return
	gentle = _read_bool(cfg, "settings", "gentle", gentle)
	reduced_motion = _read_bool(cfg, "settings", "reduced_motion", reduced_motion)
	sound = _read_bool(cfg, "settings", "sound", sound)
	var total: Variant = cfg.get_value("journey", "total_freed", total_freed)
	if typeof(total) == TYPE_INT:
		total_freed = maxi(0, total)

func save_to_disk() -> bool:
	var cfg := ConfigFile.new()
	cfg.set_value("settings", "gentle", gentle)
	cfg.set_value("settings", "reduced_motion", reduced_motion)
	cfg.set_value("settings", "sound", sound)
	cfg.set_value("journey", "total_freed", total_freed)
	var err := cfg.save(path)
	if err != OK:
		push_warning("Unfollow: settings could not be saved (error %d)" % err)
		return false
	return true

func add_freed(count: int) -> void:
	total_freed += maxi(0, count)

static func _read_bool(cfg: ConfigFile, section: String, key: String, fallback: bool) -> bool:
	var value: Variant = cfg.get_value(section, key, fallback)
	if typeof(value) == TYPE_BOOL:
		return value
	return fallback
