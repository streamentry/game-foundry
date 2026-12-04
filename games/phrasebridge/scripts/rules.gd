extends RefCounted
## The accepted editorial graph is finite, not a complete English dictionary.
const PATH = "res://content/puzzles.json"

static func load_puzzles() -> Array:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return parsed if parsed is Array else []

static func valid_slots(p: Dictionary, slots: Array) -> bool:
	if slots.size() != 3:
		return false
	var seen := {}
	for word in slots:
		if not word is String:
			return false
		if word != "":
			if not p.bank.has(word) or seen.has(word):
				return false
			seen[word] = true
	return true

static func full(slots: Array) -> bool:
	return slots.size() == 3 and not slots.has("")

static func link_names(p: Dictionary, slots: Array) -> Array:
	if not valid_slots(p, slots):
		return []
	var chain: Array = [p.start, slots[0], slots[1], slots[2], p.end]
	var links: Array = []
	for i in range(4):
		links.append(p.edges.get(chain[i] + "|" + chain[i + 1], ""))
	return links

static func link_status(p: Dictionary, slots: Array) -> Array:
	var names := link_names(p, slots)
	if names.size() != 4:
		return [false, false, false, false]
	var result: Array = []
	for link in names:
		result.append(link != "")
	return result

static func score(p: Dictionary, slots: Array) -> int:
	var count := 0
	for link in link_names(p, slots):
		if link != "":
			count += 1
	return count

static func solved(p: Dictionary, slots: Array) -> bool:
	return full(slots) and valid_slots(p, slots) and score(p, slots) == 4

static func solutions(p: Dictionary) -> Array:
	var found: Array = []
	for a in p.bank:
		for b in p.bank:
			for c in p.bank:
				var trial := [a, b, c]
				if solved(p, trial):
					found.append(trial)
	return found

static func _practice_built(puzzles: Array, records: Dictionary, i: int) -> bool:
	var rec = records.get("practice:%d" % i, {})
	if not (rec is Dictionary):
		return false
	var slots = rec.get("slots")
	if not (slots is Array):
		return false
	return valid_slots(puzzles[i], slots) and solved(puzzles[i], slots)

static func built(puzzles: Array, records: Dictionary) -> Array:
	var out: Array = []
	for i in range(puzzles.size()):
		out.append(_practice_built(puzzles, records, i))
	return out

static func built_count(puzzles: Array, records: Dictionary) -> int:
	var count := 0
	for done in built(puzzles, records):
		if done:
			count += 1
	return count

static func next_unbuilt(puzzles: Array, records: Dictionary, current: int) -> int:
	var n := puzzles.size()
	if n <= 0:
		return 0
	var start := posmod(current, n)
	for step in range(1, n):
		var i := (start + step) % n
		if not _practice_built(puzzles, records, i):
			return i
	return (start + 1) % n

static func daily_index(day: int, count: int) -> int:
	return posmod(day, count) if count > 0 else 0

static func challenge_text(p: Dictionary) -> String:
	return "PHRASEBRIDGE • %s\n%s → ? → ? → ? → %s\nChoose 3: %s\nEach neighboring pair makes a familiar word or phrase. Use each tile once. Can you bridge it?" % [p.id, p.start, p.end, ", ".join(PackedStringArray(p.bank))]

static func result_text(p: Dictionary, attempts: int, hints: int) -> String:
	return "PHRASEBRIDGE • %s\n● ━ ● ━ ● ━ ● ━ ●\n4/4 links · %d checks · %d hints\nCan you bridge it?\n%s" % [p.id, attempts, hints, challenge_text(p)]
