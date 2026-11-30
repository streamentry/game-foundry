extends SceneTree
## Night plan and content uniqueness for The Difficult Guest. Read-only: checks the roster,
## the three-night schedule, the returning-guest openers and the difficulty ramp.
## Repeated dialogue, reply or ledger text is printed with every place it appears and counted as a failure.

const Data = preload("res://scripts/guests.gd")
const Rules = preload("res://scripts/guest_rules.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _sorted(items: Array) -> Array:
	var copy: Array = items.duplicate()
	copy.sort()
	return copy


func _join(parts: Array) -> String:
	var out: String = ""
	for i in range(parts.size()):
		out += ("" if i == 0 else ", ") + String(parts[i])
	return out


## Each entry is [text, location]. Every stripped text that appears more than once is one failure.
func _expect_unique(label: String, entries: Array) -> void:
	var where: Dictionary = {}
	for entry in entries:
		var text: String = String(entry[0]).strip_edges()
		if text.is_empty():
			expect(false, "%s is empty at %s" % [label, String(entry[1])])
			continue
		if not where.has(text):
			where[text] = []
		var places: Array = where[text]
		places.append(String(entry[1]))
	var repeated: int = 0
	for text in where.keys():
		var places: Array = where[text]
		if places.size() > 1:
			repeated += 1
			print("DUPLICATE %s: \"%s\" at %s" % [label, String(text), _join(places)])
			expect(false, "%s repeated %d times: %s" % [label, places.size(), String(text)])
	if repeated == 0:
		expect(true, "%s are unique (%d entries)" % [label, entries.size()])


func _dialogue_entries() -> Array:
	var out: Array = []
	for guest_id in _sorted(Data.GUESTS.keys()):
		var nodes: Dictionary = Data.GUESTS[guest_id]["nodes"]
		for node_id in _sorted(nodes.keys()):
			var node: Dictionary = nodes[node_id]
			out.append([node.get("says", ""), "%s/%s" % [guest_id, node_id]])
	return out


func _reply_entries() -> Array:
	var out: Array = []
	for guest_id in _sorted(Data.GUESTS.keys()):
		var nodes: Dictionary = Data.GUESTS[guest_id]["nodes"]
		for node_id in _sorted(nodes.keys()):
			var node: Dictionary = nodes[node_id]
			for option in node.get("options", []):
				var opt: Dictionary = option
				out.append([opt.get("text", ""), "%s/%s/%s" % [guest_id, node_id, opt.get("id", "")]])
	return out


func _ledger_entries() -> Array:
	var out: Array = []
	for guest_id in _sorted(Data.GUESTS.keys()):
		var nodes: Dictionary = Data.GUESTS[guest_id]["nodes"]
		for node_id in _sorted(nodes.keys()):
			var node: Dictionary = nodes[node_id]
			if node.has("ending"):
				out.append([node.get("ledger", ""), "%s/%s (%s)" % [guest_id, node_id, String(node["ending"])]])
	return out


func _appears_in(guest_id: String, nights: Array) -> bool:
	for n in nights:
		if Data.NIGHTS[int(n)].has(guest_id):
			return true
	return false


func _check_content() -> void:
	# 1. Every dialogue line, endings included, word for word after strip_edges().
	_expect_unique("dialogue line", _dialogue_entries())
	# 2. Every reply text across the roster.
	_expect_unique("reply text", _reply_entries())
	# 3. Ledger lines across all endings.
	_expect_unique("ledger line", _ledger_entries())
	# 4. Display names and night titles.
	var names: Array = []
	for guest_id in _sorted(Data.GUESTS.keys()):
		names.append([Data.GUESTS[guest_id]["name"], guest_id])
	_expect_unique("guest display name", names)
	var titles: Array = []
	for i in range(Data.NIGHT_TITLES.size()):
		titles.append([Data.NIGHT_TITLES[i], "night %d" % (i + 1)])
	_expect_unique("night title", titles)
	expect(Data.NIGHT_TITLES.size() == Data.NIGHTS.size(),
		"one night title per night (%d titles, %d nights)" % [Data.NIGHT_TITLES.size(), Data.NIGHTS.size()])


func _check_schedule() -> void:
	# 5. Returning guests: night 2 has a night-1 guest; night 3 has at least two earlier guests.
	var night2_returning: int = 0
	for guest_id in Data.NIGHTS[1]:
		if _appears_in(String(guest_id), [0]):
			night2_returning += 1
	expect(night2_returning >= 1, "night 2 has a guest from night 1 (found %d)" % night2_returning)
	var night3_returning: int = 0
	for guest_id in Data.NIGHTS[2]:
		if _appears_in(String(guest_id), [0, 1]):
			night3_returning += 1
	expect(night3_returning >= 2, "night 3 has at least two earlier guests (found %d)" % night3_returning)

	# 8. Visit counts match the rules layer, and each night introduces a new guest.
	var seen: Array = []
	for i in range(Data.NIGHTS.size()):
		var visits: Array = Data.NIGHTS[i]
		var state: Dictionary = Rules.new_night(i + 1)
		expect(not state.is_empty(), "night %d builds a state" % (i + 1))
		expect(state.get("order", []).size() == visits.size(),
			"night %d visit count %d matches NIGHTS size %d" % [i + 1, state.get("order", []).size(), visits.size()])
		var fresh: Array = []
		for guest_id in visits:
			if not seen.has(guest_id):
				fresh.append(String(guest_id))
		expect(fresh.size() >= 1, "night %d introduces at least one new guest (found %d)" % [i + 1, fresh.size()])
		for guest_id in visits:
			if not seen.has(guest_id):
				seen.append(guest_id)


func _check_openers() -> void:
	# 6. Guests with more than one visit need openers, and each opener target must exist.
	for guest_id in Data.unique_ids():
		if Data.visits_for(guest_id) <= 1:
			continue
		var guest: Dictionary = Data.GUESTS[guest_id]
		var openers: Dictionary = guest.get("openers", {})
		var nodes: Dictionary = guest["nodes"]
		expect(not openers.is_empty(), "%s has %d visits and non-empty openers" % [guest_id, Data.visits_for(guest_id)])
		for outcome in _sorted(openers.keys()):
			var target: String = String(openers[outcome])
			expect(nodes.has(target), "%s opener '%s' targets existing node '%s'" % [guest_id, String(outcome), target])


func _check_ramp() -> void:
	# 7. Mean beats needed per night does not fall; every guest is 4 to 7 beats.
	var means: Array = []
	for i in range(Data.NIGHTS.size()):
		var visits: Array = Data.NIGHTS[i]
		var total: int = 0
		for guest_id in visits:
			total += Rules.beats_needed(String(guest_id))
		means.append(float(total) / float(visits.size()))
	expect(means[0] <= means[1], "mean beats night 1 %.2f <= night 2 %.2f" % [means[0], means[1]])
	expect(means[1] <= means[2], "mean beats night 2 %.2f <= night 3 %.2f" % [means[1], means[2]])
	for guest_id in Data.unique_ids():
		var beats: int = Rules.beats_needed(guest_id)
		expect(beats >= 4 and beats <= 7, "%s beats needed %d in 4..7" % [guest_id, beats])


func _initialize() -> void:
	_check_content()
	_check_schedule()
	_check_openers()
	_check_ramp()
	print("Difficult Guest plan: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
