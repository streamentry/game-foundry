extends RefCounted
## Registry of the five cases in play order. Every case file returns plain data
## (see scripts/cases/case_teahouse.gd for the shape of one case).

const Content = preload("res://scripts/case_content.gd")

const CASE_SCRIPTS: Array = [
	preload("res://scripts/cases/case_teahouse.gd"),
	preload("res://scripts/cases/case_sleeper.gd"),
	preload("res://scripts/cases/case_attic.gd"),
	preload("res://scripts/cases/case_bookbinder.gd"),
	preload("res://scripts/cases/case_boathouse.gd"),
]

static var _cache: Array = []


## Every case, in play order. Each carries "clue_index": clue id -> clue.
static func all() -> Array:
	if _cache.is_empty():
		for script in CASE_SCRIPTS:
			var data: Dictionary = script.new().data()
			var index: Dictionary = {}
			for clue in data["clues"]:
				index[String(clue["id"])] = clue
			data["clue_index"] = index
			_cache.append(data)
	return _cache


static func get_case(case_id: String) -> Dictionary:
	for spec in all():
		if String(spec["id"]) == case_id:
			return spec
	return {}


static func ids() -> Array:
	var out: Array = []
	for spec in all():
		out.append(String(spec["id"]))
	return out


static func index_of(case_id: String) -> int:
	return ids().find(case_id)


## The case after case_id, or "" for the last one or an unknown id.
static func next_id(case_id: String) -> String:
	var at: int = index_of(case_id)
	if at < 0 or at + 1 >= ids().size():
		return ""
	return String(ids()[at + 1])


static func default_id() -> String:
	return Content.DEFAULT_CASE
