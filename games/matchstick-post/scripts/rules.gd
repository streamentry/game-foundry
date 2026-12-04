extends RefCounted

const MASKS = [63,6,91,79,102,109,125,7,127,111]
const NAMES = ["Top","Upper right","Lower right","Bottom","Lower left","Upper left","Middle"]
const ROLES = ["Left number","Middle number","Right number"]

static func load_puzzles() -> Array:
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://content/puzzles.json"))
	if data is Dictionary and data.get("schema") == 1 and data.get("puzzles") is Array:
		return data["puzzles"]
	return []

static func digit_index(slot: int) -> int:
	return floori(float(slot)/7.0)

static func occupied(digits: Array, slot: int) -> bool:
	if slot < 0 or slot >= 21 or digits.size() != 3:
		return false
	var value := int(digits[digit_index(slot)])
	if value < 0 or value > 9:
		return false
	return (int(MASKS[value]) & (1 << (slot % 7))) != 0

static func equation(d: Array, op: String) -> String:
	return "%d %s %d = %d" % [d[0],op,d[1],d[2]]

static func correct(d: Array, op: String) -> bool:
	if d.size() != 3:
		return false
	if op == "+":
		return int(d[0])+int(d[1])==int(d[2])
	if op == "-":
		return int(d[0])-int(d[1])==int(d[2])
	return false

static func move(d: Array, source: int, dest: int) -> Array:
	if source < 0 or source >= 21 or dest < 0 or dest >= 21 or not occupied(d,source) or occupied(d,dest):
		return []
	var bits: Array = []
	for v in d:
		if int(v)<0 or int(v)>9:
			return []
		bits.append(MASKS[int(v)])
	var a := digit_index(source)
	var b := digit_index(dest)
	bits[a] = int(bits[a]) ^ (1 << (source%7))
	bits[b] = int(bits[b]) | (1 << (dest%7))
	var result: Array = []
	for mask in bits:
		var v := MASKS.find(mask)
		if v < 0:
			return []
		result.append(v)
	return result

static func key(d: Array) -> String:
	return "%d%d%d" % [d[0],d[1],d[2]]

static func solutions(d: Array, op: String) -> Dictionary:
	var result: Dictionary = {}
	for s in range(21):
		for t in range(21):
			var moved := move(d,s,t)
			if correct(moved,op):
				result[key(moved)] = [s,t]
	return result

static func daily_index(seconds: int, count: int) -> int:
	return posmod(floori(float(seconds)/86400.0),count) if count>0 else -1

static func challenge(p: Dictionary) -> String:
	return "Matchstick Post | Find all %d fixes!\n%s\nMove exactly one stick to an empty digit slot (rotation allowed). Use seven-segment calculator digits 0–9. Keep the operator and equals sign fixed. Reply with your corrected equations." % [p["answers"].size(),equation(p["digits"],p["op"])]
