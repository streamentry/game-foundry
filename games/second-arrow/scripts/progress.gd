extends RefCounted
## Local save for The Second Arrow: settings, stage progress, losses per stage,
## the first-run flag and one resumable run. Every field is checked on load; a
## wrong-typed or out-of-range field falls back to its default. Version 1 saves
## (pace, runs, wins) are migrated.

const Rules = preload("res://scripts/second_arrow_rules.gd")
const Stages = preload("res://scripts/stages.gd")

const VERSION: int = 2
const FILE_PATH: String = "user://second_arrow_save.json"
const LEGACY_PATH: String = "user://second_arrow_v1.json"
const PACE_SLOW: String = "slow"
const PACE_NORMAL: String = "normal"
const TEXT_PERCENTS: Array = [100, 125, 150]


static func fresh() -> Dictionary:
	return {
		"version": VERSION,
		"pace": PACE_NORMAL,
		"text_percent": 100,
		"reduce_motion": false,
		"high_contrast": false,
		"seen_intro": false,
		"runs": 0,
		"wins": 0,
		"won": {PACE_SLOW: [], PACE_NORMAL: []},
		"losses": {},
		"resume": null,
	}


static func valid_pace(value: Variant) -> bool:
	return typeof(value) == TYPE_STRING and value in [PACE_SLOW, PACE_NORMAL]


static func text_scale(data: Dictionary) -> float:
	return float(int(data.get("text_percent", 100))) / 100.0


static func validated(raw: Variant) -> Dictionary:
	var out: Dictionary = fresh()
	if typeof(raw) != TYPE_DICTIONARY:
		return out
	var data: Dictionary = raw
	if not _is_whole(data.get("version")) or int(data["version"]) not in [1, VERSION]:
		return out
	if valid_pace(data.get("pace")):
		out["pace"] = data["pace"]
	var percent: Variant = data.get("text_percent")
	if _is_whole(percent) and int(percent) in TEXT_PERCENTS:
		out["text_percent"] = int(percent)
	if typeof(data.get("reduce_motion")) == TYPE_BOOL:
		out["reduce_motion"] = data["reduce_motion"]
	## A save from before this key existed has no high_contrast: it loads as off.
	if typeof(data.get("high_contrast")) == TYPE_BOOL:
		out["high_contrast"] = data["high_contrast"]
	if typeof(data.get("seen_intro")) == TYPE_BOOL:
		out["seen_intro"] = data["seen_intro"]
	var runs: Variant = data.get("runs")
	var wins: Variant = data.get("wins")
	if _is_whole(runs) and _is_whole(wins) and int(wins) <= int(runs):
		out["runs"] = int(runs)
		out["wins"] = int(wins)
	out["won"] = _validated_won(data.get("won"))
	out["losses"] = _validated_losses(data.get("losses"))
	out["resume"] = _validated_resume(data.get("resume"))
	return out


static func load_saved() -> Dictionary:
	var path: String = _readable_path()
	if path == "":
		return fresh()
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return fresh()
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK:
		return fresh()
	return validated(parser.data)


static func save(data: Dictionary) -> bool:
	var checked: Dictionary = validated(data)
	var temporary: String = FILE_PATH + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(checked))
	file.flush()
	file.close()
	if FileAccess.file_exists(FILE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(FILE_PATH))
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary),
		ProjectSettings.globalize_path(FILE_PATH)) == OK


static func with_pace(data: Dictionary, pace: String) -> Dictionary:
	var updated: Dictionary = validated(data)
	updated["pace"] = pace if valid_pace(pace) else PACE_NORMAL
	return updated


static func with_settings(data: Dictionary, percent: int, reduce_motion: bool) -> Dictionary:
	var updated: Dictionary = validated(data)
	updated["text_percent"] = percent if percent in TEXT_PERCENTS else 100
	updated["reduce_motion"] = reduce_motion
	return updated


static func with_high_contrast(data: Dictionary, on: bool) -> Dictionary:
	var updated: Dictionary = validated(data)
	updated["high_contrast"] = on
	return updated


static func with_intro_seen(data: Dictionary) -> Dictionary:
	var updated: Dictionary = validated(data)
	updated["seen_intro"] = true
	return updated


## Stores a run that can be resumed. A run that is over, or fails validation,
## clears the saved run instead.
static func with_run(data: Dictionary, pace: String, stage: int, run: Dictionary) -> Dictionary:
	var updated: Dictionary = validated(data)
	updated["resume"] = null
	if Rules.is_playing(run) and Rules.is_saved_run(run):
		updated["resume"] = _validated_resume({"pace": pace, "stage": stage, "run": run})
	return updated


static func without_run(data: Dictionary) -> Dictionary:
	var updated: Dictionary = validated(data)
	updated["resume"] = null
	return updated


## Records a finished run: counts it, unlocks the next stage on a win, or counts a
## loss for the hint rules. Clears the resumable run.
static func with_result(data: Dictionary, pace: String, stage: int, won: bool) -> Dictionary:
	var updated: Dictionary = validated(data)
	var index: int = Stages.clamp_index(stage)
	updated["runs"] = int(updated["runs"]) + 1
	updated["resume"] = null
	if won:
		updated["wins"] = int(updated["wins"]) + 1
		var list: Array = (updated["won"] as Dictionary)[pace].duplicate()
		if not list.has(index):
			list.append(index)
			list.sort()
		(updated["won"] as Dictionary)[pace] = list
	else:
		var key: String = _loss_key(pace, index)
		(updated["losses"] as Dictionary)[key] = losses_for(updated, pace, index) + 1
	return updated


static func losses_for(data: Dictionary, pace: String, stage: int) -> int:
	var losses: Dictionary = data.get("losses", {})
	return int(losses.get(_loss_key(pace, stage), 0))


static func won_count(data: Dictionary, pace: String) -> int:
	return ((data.get("won", {}) as Dictionary).get(pace, []) as Array).size()


static func is_won(data: Dictionary, pace: String, stage: int) -> bool:
	return ((data.get("won", {}) as Dictionary).get(pace, []) as Array).has(stage)


## Stage 1 is always open. Any other stage opens when the one before it is won
## at the same pace.
static func is_unlocked(data: Dictionary, pace: String, stage: int) -> bool:
	if stage <= 1:
		return true
	return is_won(data, pace, stage - 1)


static func _loss_key(pace: String, stage: int) -> String:
	return "%s:%d" % [pace, stage]


static func _readable_path() -> String:
	if FileAccess.file_exists(FILE_PATH):
		return FILE_PATH
	if FileAccess.file_exists(LEGACY_PATH):
		return LEGACY_PATH
	return ""


static func _is_whole(value: Variant) -> bool:
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		return false
	var number: float = float(value)
	return is_finite(number) and floorf(number) == number and number >= 0.0


static func _validated_won(raw: Variant) -> Dictionary:
	var won: Dictionary = {PACE_SLOW: [], PACE_NORMAL: []}
	if typeof(raw) != TYPE_DICTIONARY:
		return won
	var source: Dictionary = raw
	for pace in [PACE_SLOW, PACE_NORMAL]:
		if typeof(source.get(pace)) != TYPE_ARRAY:
			continue
		var clean: Array = []
		for entry in source[pace]:
			if _is_whole(entry) and int(entry) >= 1 and int(entry) <= Stages.STAGE_COUNT \
					and not clean.has(int(entry)):
				clean.append(int(entry))
		clean.sort()
		won[pace] = clean
	return won


static func _validated_losses(raw: Variant) -> Dictionary:
	var clean: Dictionary = {}
	if typeof(raw) != TYPE_DICTIONARY:
		return clean
	var source: Dictionary = raw
	for key in source:
		var parts: PackedStringArray = str(key).split(":")
		if parts.size() != 2 or not valid_pace(parts[0]) or not parts[1].is_valid_int():
			continue
		var index: int = int(parts[1])
		if index < 1 or index > Stages.STAGE_COUNT or not _is_whole(source[key]):
			continue
		clean[_loss_key(parts[0], index)] = int(source[key])
	return clean


static func _validated_resume(raw: Variant) -> Variant:
	if typeof(raw) != TYPE_DICTIONARY:
		return null
	var data: Dictionary = raw
	if not valid_pace(data.get("pace")) or not _is_whole(data.get("stage")):
		return null
	var index: int = int(data["stage"])
	if index < 1 or index > Stages.STAGE_COUNT:
		return null
	if not Rules.is_saved_run(data.get("run")):
		return null
	return {"pace": data["pace"], "stage": index, "run": data["run"]}
