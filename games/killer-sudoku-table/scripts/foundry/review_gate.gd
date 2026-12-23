extends RefCounted
## Vendored from shared/foundry-kit — foundry-kit v1 (2026-12-19). Edit there, then run tools/sync_foundry_kit.py.
## Review eligibility v1. One instance per standalone game on the main thread.
## The host supplies monotonic release numbers and local calendar day ordinals.
## Call once per saved round with a strictly increasing local completion count.
var _pending := false
var _busy := false
var _state: Dictionary = {}


func restore(snapshot: Dictionary) -> bool:
	if _busy or not _state.is_empty():
		return false
	var data := snapshot.duplicate()
	if data.is_empty():
		data = {"count": 0, "days": 0, "day": 0, "attempt_day": 0, "release": 0}
	if data.size() != 5:
		return false
	for key in ["count", "days", "day", "attempt_day", "release"]:
		if typeof(data.get(key)) != TYPE_INT or data[key] < 0:
			return false
	if data.days > 3 or data.days > data.count or data.attempt_day > data.day:
		return false
	if (data.days == 0) != (data.count == 0) or (data.day == 0) != (data.days == 0):
		return false
	if (data.release == 0) != (data.attempt_day == 0) or (data.release > 0 and data.days < 3):
		return false
	_state = data
	return true


## Finished rounds so far.
func count() -> int:
	return int(_state.get("count", 0))


func completed(count: int, day: int, persist: Callable) -> bool:
	if _busy or _state.is_empty() or count <= _state.count:
		return false
	_pending = false
	if day <= 0 or day < _state.day:
		return false
	var next := _state.duplicate()
	next.count = count
	if day > next.day:
		next.days = mini(3, next.days + 1)
	next.day = day
	if not _commit(next, persist):
		return false
	_pending = next.days == 3
	return true


## Consume at the first pause only. Pass false for blocked, unsupported,
## child-directed, sensitive, active, interrupted or otherwise unsafe contexts.
## Invoke the platform API only on true, never infer visibility or retry.
func reserve(day: int, release: int, safe_idle: bool, persist: Callable) -> bool:
	if _busy or not _pending:
		return false
	_pending = false
	if not safe_idle or day != _state.day or release <= _state.release:
		return false
	if _state.attempt_day > 0 and day - _state.attempt_day < 120:
		return false
	var next := _state.duplicate()
	next.attempt_day = day
	next.release = release
	return _commit(next, persist)


func _commit(next: Dictionary, persist: Callable) -> bool:
	if not persist.is_valid():
		return false
	_busy = true
	var saved: Variant = persist.call(next.duplicate())
	_busy = false
	if typeof(saved) != TYPE_BOOL or not saved:
		return false
	_state = next
	return true
