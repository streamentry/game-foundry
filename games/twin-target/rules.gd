extends RefCounted

const OPS = ["+", "-", "×", "÷"]

static func combine(a: int, b: int, op: String) -> int:
	if a <= 0 or b <= 0:
		return 0
	match op:
		"+": return a + b
		"-": return maxi(0, a - b)
		"×": return a * b
		"÷": return int(a / b) if a % b == 0 else 0
	return 0

static func after_move(values: Array, i: int, j: int, op: String) -> Array:
	if i == j or i < 0 or j < 0 or i >= values.size() or j >= values.size():
		return []
	var result := combine(int(values[i]), int(values[j]), op)
	if result <= 0:
		return []
	var next: Array = []
	for k in range(values.size()):
		if k != i and k != j:
			next.append(values[k])
	next.append(result)
	return next

static func solve(values: Array, goal: int) -> Array:
	if values.size() == 1:
		return [{"done": true}] if int(values[0]) == goal else []
	for i in range(values.size()):
		for j in range(values.size()):
			if i == j:
				continue
			for op in OPS:
				var next := after_move(values, i, j, op)
				if next.is_empty():
					continue
				var tail := solve(next, goal)
				if not tail.is_empty():
					tail.push_front({"i": i, "j": j, "op": op})
					return tail
	return []

static func hands() -> Array:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://content/hands.json"))
	if parsed is Dictionary and parsed.get("schema") == 1 and parsed.get("hands") is Array:
		return parsed["hands"]
	return []

static func hint_for(values: Array, goal: int, level: int) -> Dictionary:
	if values.size() <= 1:
		return {"kind": "none"}
	var route := solve(values, goal)
	if route.is_empty():
		return {"kind": "none"}
	var m: Dictionary = route[0]
	var i := int(m["i"])
	var j := int(m["j"])
	var op := str(m["op"])
	var a := int(values[i])
	var b := int(values[j])
	var result := combine(a, b, op)
	if level <= 1:
		return {"kind": "stone", "value": result}
	return {"kind": "step", "i": i, "j": j, "op": op, "a": a, "b": b, "value": result}

static func count_routes(values: Array, goal: int) -> int:
	if values.size() == 1:
		return 1 if int(values[0]) == goal else 0
	var total := 0
	for i in range(values.size()):
		for j in range(values.size()):
			if i == j:
				continue
			for op in OPS:
				var next := after_move(values, i, j, op)
				if next.is_empty():
					continue
				total += count_routes(next, goal)
	return total

static func daily_index(day: int, count: int) -> int:
	return posmod(day, count) if count > 0 else -1

static func challenge(hand: Dictionary) -> String:
	var ns: Array = hand["numbers"]
	var ts: Array = hand["targets"]
	return "Twin Target | %s, %s, %s, %s\nCan you make BOTH %s and %s?\nUse all four numbers once per target; reset the hand for the second. + − × ÷, positive whole-number steps only. Reply with two equations." % [ns[0], ns[1], ns[2], ns[3], ts[0], ts[1]]
