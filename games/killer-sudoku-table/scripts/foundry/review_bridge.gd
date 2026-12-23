extends RefCounted
## Vendored from shared/foundry-kit — foundry-kit v1 (2026-12-19). Edit there, then run tools/sync_foundry_kit.py.
## Native StoreKit / Play In-App Review bridge wrapping review_gate.gd.
## Keeps an atomic durable state file separate from gameplay saves.
## Silent no-op on unsupported channels; never opens custom rating popups.

const GateScript = preload("review_gate.gd")

var _gate: RefCounted = null
var _storage_path := "user://foundry_review_gate.json"
var _disabled := false
var _invoker: Callable = Callable()


func _init(storage_path: String = "user://foundry_review_gate.json", invoker: Callable = Callable()) -> void:
	_storage_path = storage_path
	_invoker = invoker
	_gate = GateScript.new()


func load_state() -> bool:
	if not FileAccess.file_exists(_storage_path):
		var ok: bool = _gate.restore({})
		_disabled = not ok
		return ok
	var raw := FileAccess.get_file_as_string(_storage_path)
	var parser := JSON.new()
	if parser.parse(raw) != OK or typeof(parser.data) != TYPE_DICTIONARY:
		_disabled = true
		return false
	var parsed: Dictionary = parser.data
	# JSON numbers parse as floats in GDScript; coerce exact integers safely.
	var normalized: Dictionary = {}
	for k in parsed.keys():
		var v: Variant = parsed[k]
		if typeof(v) == TYPE_FLOAT and is_equal_approx(v, floor(v)):
			normalized[k] = int(v)
		else:
			normalized[k] = v
	var restored: bool = _gate.restore(normalized)
	_disabled = not restored
	return restored


func is_disabled() -> bool:
	return _disabled


## Rounds recorded so far. A game whose own save was lost continues from here, or every new
## round would look like an old one.
func completions() -> int:
	return 0 if _disabled else _gate.completions()


func record_completion(total_completions: int, day_ordinal: int = -1) -> bool:
	if _disabled:
		return false
	var day := day_ordinal if day_ordinal > 0 else local_day_ordinal()
	return _gate.completed(total_completions, day, _save_atomic)


func maybe_request_review(release_id: int, safe_idle: bool, day_ordinal: int = -1, child_directed: bool = false) -> bool:
	if _disabled:
		return false
	var day := day_ordinal if day_ordinal > 0 else local_day_ordinal()
	var supported := _is_channel_supported()
	var can_ask := safe_idle and not child_directed and supported
	var reserved: bool = _gate.reserve(day, release_id, can_ask, _save_atomic)
	if not reserved:
		return false
	return _invoke_native()


func _is_channel_supported() -> bool:
	if _invoker.is_valid():
		return true
	return Engine.has_singleton("StoreKitReview") or Engine.has_singleton("PlayInAppReview")


func _invoke_native() -> bool:
	if _invoker.is_valid():
		var res: Variant = _invoker.call()
		return typeof(res) == TYPE_BOOL and res
	if Engine.has_singleton("StoreKitReview"):
		var plugin: Object = Engine.get_singleton("StoreKitReview")
		if plugin.has_method("request_review"):
			plugin.call("request_review")
			return true
	if Engine.has_singleton("PlayInAppReview"):
		var plugin: Object = Engine.get_singleton("PlayInAppReview")
		if plugin.has_method("request_review"):
			plugin.call("request_review")
			return true
	return false


func _save_atomic(data: Dictionary) -> bool:
	var tmp_path := _storage_path + ".tmp"
	var fh := FileAccess.open(tmp_path, FileAccess.WRITE)
	if fh == null:
		return false
	var text := JSON.stringify(data)
	fh.store_string(text)
	fh.flush()
	fh.close()
	# On a full phone a write can come up short; keep the old record then.
	if FileAccess.get_file_as_string(tmp_path) != text:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))
		return false
	var abs_tmp := ProjectSettings.globalize_path(tmp_path)
	var abs_dst := ProjectSettings.globalize_path(_storage_path)
	var err := DirAccess.rename_absolute(abs_tmp, abs_dst)
	return err == OK


static func local_day_ordinal(date_dict: Dictionary = {}) -> int:
	var d := date_dict if not date_dict.is_empty() else Time.get_date_dict_from_system(false)
	var y: int = int(d.get("year", 2026))
	var m: int = int(d.get("month", 1))
	var day: int = int(d.get("day", 1))
	# Howard Hinnant civil-from-days algorithm (strictly monotonic calendar day ordinal)
	if m <= 2:
		y -= 1
	var era: int = int(floor(float(y) / 400.0))
	var yoe: int = y - era * 400
	var mp: int = m + (9 if m <= 2 else -3)
	var doy: int = int((153 * mp + 2) / 5) + day - 1
	var doe: int = yoe * 365 + int(yoe / 4) - int(yoe / 100) + doy
	return era * 146097 + doe + 1
