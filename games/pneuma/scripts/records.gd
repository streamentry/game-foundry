extends RefCounted
## Lowest-Air-peak records and course milestones (QA P3, P4). Pure: reads a progress Dictionary.

const Courses = preload("res://scripts/courses.gd")
const MILESTONES: Array = [10, 25, 50, 60]
const NAMES: Dictionary = {10: "First Ten Skies", 25: "Quarter Course", 50: "Half the Coast", 60: "Whole Coast"}


static func percent(turbulence: float) -> int:
	return roundi(clampf(turbulence, 0.0, 1.0) * 100.0)


static func is_cleared(progress: Dictionary, level: int) -> bool:
	if level < 0 or level >= Courses.COUNT:
		return false
	if level < int(progress.get("unlocked", 1)) - 1:
		return true
	var records: Array = progress.get("calm_best", [])
	return level < records.size() and int(records[level]) >= 0


static func cleared_count(progress: Dictionary) -> int:
	var count: int = 0
	for level in range(Courses.COUNT):
		if is_cleared(progress, level):
			count += 1
	return count


static func earned(count: int) -> Array:
	var out: Array = []
	for m in MILESTONES:
		if int(m) <= count:
			out.append(m)
	return out


## The highest milestone reached by moving the cleared count from before to after.
static func crossed(before: int, after: int) -> int:
	for i in range(MILESTONES.size() - 1, -1, -1):
		var m: int = MILESTONES[i]
		if before < m and m <= after:
			return m
	return 0


static func best(progress: Dictionary, level: int) -> int:
	var records: Array = progress.get("calm_best", [])
	if level < 0 or level >= records.size():
		return -1
	return int(records[level])


static func clear_line(peak: int, previous_best: int) -> String:
	if previous_best < 0:
		return "Air peak %d%%. First clear." % peak
	if peak < previous_best:
		return "Air peak %d%%. A new low." % peak
	return "Air peak %d%%. Your lowest: %d%%." % [peak, previous_best]


static func milestone_line(m: int) -> String:
	if not NAMES.has(m):
		return ""
	return "Milestone: %s, %d courses cleared." % [NAMES[m], m]


static func summary(progress: Dictionary) -> String:
	var count: int = cleared_count(progress)
	var reached: Array = earned(count)
	if reached.is_empty():
		return "Cleared %d of %d. First milestone at %d." % [count, Courses.COUNT, MILESTONES[0]]
	var names: PackedStringArray = PackedStringArray()
	for m in reached:
		names.append(String(NAMES[m]))
	return "Cleared %d of %d. Milestones: %s." % [count, Courses.COUNT, ", ".join(names)]


static func course_state(progress: Dictionary, level: int) -> String:
	if level < 0 or level >= Courses.COUNT:
		return "Locked"
	if is_cleared(progress, level):
		var b: int = best(progress, level)
		if b >= 0:
			return "Cleared, lowest Air %d%%" % b
		return "Cleared"
	if level < int(progress.get("unlocked", 1)):
		return "Open"
	return "Locked"
