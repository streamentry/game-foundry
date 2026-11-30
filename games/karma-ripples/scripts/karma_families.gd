extends RefCounted
## Trouble families for generated Ripples mornings (MM-007). A family is named after the
## one intention kind that resolves it, and is driven by its own trouble thread:
##   hold_door   a sitting villager in a lane; the rusher bumps them; holding the door works
##   patience    the same lane, but the sitter leaves in time; patience on the rusher works
##   hold_insult a first speaker who is already upset; holding back their insult works
##   offer_help  a carrier bumped in the lane drops the letters; help during the drop works
## Every family then shares a snap tail: the root snaps a walker, and the walker carries the
## grudge away to plant it on a second pair, so the morning stays upset without a fix.
## Pure: draft dictionaries only. Randomness comes from karma_random.gd.

const Rng = preload("res://scripts/karma_random.gd")
const Grid = preload("res://scripts/karma_grid.gd")

const FAMILIES: Array = ["hold_door", "patience", "hold_insult", "offer_help"]
const LANE_ROWS: Array = [2, 4, 5, 6]
const VICTIM_COLUMNS: Array = [2, 4]
const WAIT_CHOICES: int = 6
const TAIL_TENSION: int = 3
const ROOT_TENSION: int = 6
const CLEAR_RADIUS: int = 3
## Slack (ticks the sitter lingers after the rusher would arrive), by difficulty band.
const SLACK_BY_BAND: Array = [[5, 8], [4, 7], [3, 5], [2, 4], [1, 3], [1, 2]]


## Builds one family into the draft. Returns the thread names used, in order.
static func build(family: String, d: Dictionary, r: Dictionary, band: int, combined: bool, stalls: int) -> Array:
	var threads: Array = []
	if family == "hold_insult":
		threads.append(_insult_root(d, r))
	else:
		threads.append(_lane_pair(d, r, family, band, combined))
		if family == "offer_help":
			threads.append(_helper(d, r))
	var walls: String = stall_walls(d, r, stalls)
	if walls != "":
		threads.append(walls)
	threads.append_array(_tail(d, r))
	if family == "hold_door":
		# A blocker stands where the bumped victim must walk to, placed after the walker so the
		# walker (lower slot) wins the root's nearest-neighbour tie. Once bumped, the victim is
		# stuck behind it and gains tension every few ticks, which a held snap cannot undo.
		if int(d["next"]) < (d["persons"] as Array).size():
			var blocker: int = take(d)
			_place(d, blocker, Vector2i(int(d["lane_x"]), int(d["lane_y"]) - 2))
			_fields(d, blocker, {"tension": 0, "route": []})
			threads.append("blocker")
	return threads


static func _insult_root(d: Dictionary, r: Dictionary) -> String:
	var options: Array = []
	for x in range(Grid.SIZE):
		for y in range(Grid.SIZE):
			var c := Vector2i(x, y)
			if open_cell(d, c):
				options.append(c)
	var cell: Vector2i = options[Rng.pick(r, options.size())]
	var slot: int = take(d)
	_place(d, slot, cell)
	_fields(d, slot, {"tension": ROOT_TENSION, "route": []})
	d["root_cell"] = cell
	d["walker_wait"] = 1
	return "first speaker"


## Rusher walks a lane into a sitting villager. The victim is bumped once it is still
## in the lane when the rusher arrives; it then steps to its side cell (below the lane).
static func _lane_pair(d: Dictionary, r: Dictionary, family: String, band: int, combined: bool) -> String:
	var y: int = int(LANE_ROWS[Rng.pick(r, LANE_ROWS.size())])
	var x: int = int(VICTIM_COLUMNS[Rng.pick(r, VICTIM_COLUMNS.size())])
	var wait: int = Rng.pick(r, WAIT_CHOICES)
	var arrival: int = wait + x - 1
	var slack: int = 2 + Rng.pick(r, 3)
	var side_y: int = y - 1
	var away_y: int = y - 2
	d["lane_y"] = y
	d["lane_x"] = x
	d["side_y"] = side_y
	for cx in range(Grid.SIZE):
		claim(d, Vector2i(cx, y))
	claim(d, Vector2i(x, side_y))
	claim(d, Vector2i(x, away_y))
	# Every lane victim carries letters. Only the hold-the-door sitter is free to step aside; the
	# sitters of the other lane families are anchored, so the door cannot move them and the bump
	# still lands. Offer help is the only family whose victim starts calm (the drop brings it up).
	var victim_tension: int = 0 if family == "offer_help" else 3
	var leave: int = arrival + slack
	if family == "hold_door":
		leave = 120
	elif family == "offer_help":
		leave = 30
	var victim: int = take(d)
	_place(d, victim, Vector2i(x, y))
	_fields(d, victim, {"tension": victim_tension, "carries": true, "anchored": family != "hold_door",
		"route": [[x, y, leave], [x, away_y, 0]]})
	var rusher: int = take(d)
	_place(d, rusher, Vector2i(0, y))
	_fields(d, rusher, {"rush": true, "tension": Rng.pick(r, 2), "route": [[0, y, wait], [6, y, 0]]})
	if family == "patience":
		_second_victim(d, r, y, x, arrival, slack)
	d["root_cell"] = Vector2i(x, side_y)
	d["walker_wait"] = arrival + 2
	return "lane bump"


## Patience only: a second sitter further along the lane, with its own partner. Patience on
## the rusher lets both sitters leave in time; hold the door fixes only the first, so the
## second bump still leaves two villagers upset.
static func _second_victim(d: Dictionary, r: Dictionary, y: int, x: int, arrival: int, slack: int) -> void:
	var x2: int = x + 2
	if x2 > Grid.SIZE - 1 or int(d["next"]) + 2 > (d["persons"] as Array).size():
		return
	var second_arrival: int = arrival + 2
	var leave2: int = mini(second_arrival + slack, 14)
	var away_y: int = y - 2
	var side2 := Vector2i(x2, y - 1)
	var away2 := Vector2i(x2, away_y)
	if not open_cell(d, side2) or not open_cell(d, away2):
		return
	claim(d, side2)
	claim(d, away2)
	var sitter: int = take(d)
	_place(d, sitter, Vector2i(x2, y))
	_fields(d, sitter, {"tension": 2, "route": [[x2, y, leave2], [x2, away_y, 0]]})
	var partner_options: Array = []
	for dx in [1, -1]:
		var c := Vector2i(x2 + dx, away_y)
		if open_cell(d, c):
			partner_options.append(c)
	if partner_options.is_empty():
		return
	var partner: int = take(d)
	_place(d, partner, partner_options[Rng.pick(r, partner_options.size())])
	_fields(d, partner, {"tension": 3, "route": []})
	# Nothing else may stand next to the second sitter's side cell, so its partner is its
	# unique nearest neighbour.
	d["guard"] = [side2]


## A calm villager two cells from the victim's side cell: within reach of the offer of help,
## but farther than the walker, so the upset carrier snaps the walker instead.
static func _helper(d: Dictionary, r: Dictionary) -> String:
	var s: Vector2i = d["root_cell"]
	var options: Array = []
	for x in range(Grid.SIZE):
		for y in range(Grid.SIZE):
			var c := Vector2i(x, y)
			if distance(c, s) == 2 and open_cell(d, c):
				options.append(c)
	if options.is_empty():
		return ""
	var slot: int = take(d)
	_place(d, slot, options[Rng.pick(r, options.size())])
	_fields(d, slot, {"tension": 0, "route": []})
	return "helper"


## Walker and second pair. The root snaps the walker, who wanders off, leaving the root
## to snap a static neighbour two cells away and the walker to snap a static neighbour at
## its stop. Two mutual pairs stay upset until something calms them.
static func _tail(d: Dictionary, r: Dictionary) -> Array:
	var s: Vector2i = d["root_cell"]
	var near: Array = []
	var ring2: Array = []
	var far: Array = []
	for x in range(Grid.SIZE):
		for y in range(Grid.SIZE):
			var c := Vector2i(x, y)
			if not open_cell(d, c):
				continue
			var dist: int = distance(c, s)
			if dist == 1:
				near.append(c)
			elif dist == 2:
				ring2.append(c)
			if dist >= CLEAR_RADIUS:
				far.append(c)
	if near.is_empty() or ring2.is_empty() or far.is_empty():
		return []
	if int(d["next"]) + 3 > (d["persons"] as Array).size():
		return []
	for _attempt in range(12):
		var walker_cell: Vector2i = near[Rng.pick(r, near.size())]
		var n2: Vector2i = ring2[Rng.pick(r, ring2.size())]
		var stop: Vector2i = far[Rng.pick(r, far.size())]
		if stop == walker_cell or stop == n2 or walker_cell == n2:
			continue
		var n3_options: Array = []
		for dx in [-1, 0, 1]:
			for dy in [-1, 0, 1]:
				var c: Vector2i = stop + Vector2i(dx, dy)
				if (dx != 0 or dy != 0) and open_cell(d, c) and c != n2 and c != walker_cell \
						and distance(c, s) >= CLEAR_RADIUS - 1:
					n3_options.append(c)
		if n3_options.is_empty():
			continue
		var n3: Vector2i = n3_options[Rng.pick(r, n3_options.size())]
		if not _path_clear(d, walker_cell, stop, [n2, n3]):
			continue
		var wander: int = int(d.get("walker_wait", 0)) + Rng.pick(r, 3)
		var walker: int = take(d)
		_place(d, walker, walker_cell)
		_fields(d, walker, {"tension": TAIL_TENSION, "route": [[walker_cell.x, walker_cell.y, wander],
			[stop.x, stop.y, 0]]})
		var second: int = take(d)
		_place(d, second, n2)
		_fields(d, second, {"tension": TAIL_TENSION, "route": []})
		var partner: int = take(d)
		_place(d, partner, n3)
		_fields(d, partner, {"tension": TAIL_TENSION, "route": []})
		if int(d.get("hops", 1)) >= 2 and _third_pair(d, r, partner, n3, stop):
			return ["walker", "second pair", "third pair"]
		return ["walker", "second pair"]
	return []


## Later bands: the second partner is hit by the walker, then wanders on and plants the
## grudge on a third pair, so the chain runs longer and reaches a further villager.
static func _third_pair(d: Dictionary, r: Dictionary, partner: int, n3: Vector2i, stop: Vector2i) -> bool:
	if int(d["next"]) + 1 > (d["persons"] as Array).size():
		return false
	for _attempt in range(12):
		var far2: Array = []
		for x in range(Grid.SIZE):
			for y in range(Grid.SIZE):
				var c := Vector2i(x, y)
				if open_cell(d, c) and distance(c, stop) >= CLEAR_RADIUS:
					far2.append(c)
		if far2.is_empty():
			return false
		var stop2: Vector2i = far2[Rng.pick(r, far2.size())]
		var options: Array = []
		for dx in [-1, 0, 1]:
			for dy in [-1, 0, 1]:
				var c: Vector2i = stop2 + Vector2i(dx, dy)
				if (dx != 0 or dy != 0) and open_cell(d, c) and c != n3 and distance(c, stop) >= 2:
					options.append(c)
		if options.is_empty():
			continue
		var n4: Vector2i = options[Rng.pick(r, options.size())]
		if not _path_clear(d, n3, stop2, [n4]):
			continue
		_fields(d, partner, {"route": [[n3.x, n3.y, 2 + Rng.pick(r, 3)], [stop2.x, stop2.y, 0]]})
		var fourth: int = take(d)
		_place(d, fourth, n4)
		_fields(d, fourth, {"tension": TAIL_TENSION, "route": []})
		return true
	return false


## Every cell the walker crosses (after its start, through its stop) must be free now and
## must not be a cell reserved for later placements.
static func _path_clear(d: Dictionary, from: Vector2i, to: Vector2i, reserved: Array) -> bool:
	var here: Vector2i = from
	var guard: int = 0
	while here != to and guard < 32:
		here = Grid.toward(here, to)
		guard += 1
		if not open_cell(d, here) or reserved.has(here):
			return false
	return here == to


## Stall walls (benches) off the lane. They reshape where people can stand.
static func stall_walls(d: Dictionary, r: Dictionary, count: int) -> String:
	if count <= 0:
		return ""
	var cells: Array = []
	for x in range(Grid.SIZE):
		for y in range(Grid.SIZE):
			var c := Vector2i(x, y)
			if open_cell(d, c) and distance(c, Vector2i(int(d["lane_x"]), int(d["lane_y"]))) > 1:
				cells.append(c)
	cells = Rng.shuffled(r, cells)
	var placed: int = 0
	for cell in cells:
		if placed >= count:
			break
		claim(d, cell)
		(d["walls"] as Array).append([cell.x, cell.y])
		placed += 1
	return "stall walls" if placed > 0 else ""


## Everyone left over is calm or mildly irritated and stays where they are, well away from
## the root so that only the family's own cells can light a snap.
static func background(d: Dictionary, r: Dictionary) -> void:  # leaves a slot unset if the square is full
	var s: Vector2i = d.get("root_cell", Vector2i(-9, -9))
	while int(d["next"]) < (d["persons"] as Array).size():
		var cells: Array = []
		for x in range(Grid.SIZE):
			for y in range(Grid.SIZE):
				var c := Vector2i(x, y)
				if open_cell(d, c) and distance(c, s) > CLEAR_RADIUS:
					cells.append(c)
		if cells.is_empty():
			for x in range(Grid.SIZE):
				for y in range(Grid.SIZE):
					var any := Vector2i(x, y)
					if open_cell(d, any):
						cells.append(any)
		if cells.is_empty():
			return
		var slot: int = take(d)
		_place(d, slot, cells[Rng.pick(r, cells.size())])
		_fields(d, slot, {"tension": Rng.pick(r, 2), "route": []})


static func open_cell(d: Dictionary, cell: Vector2i) -> bool:
	if cell.x < 0 or cell.y < 0 or cell.x >= Grid.SIZE or cell.y >= Grid.SIZE:
		return false
	if cell.y == int(d.get("lane_y", -1)):
		return false
	for g in d.get("guard", []):
		if distance(cell, g) < 2:
			return false
	if (d["walls"] as Array).has([cell.x, cell.y]):
		return false
	return not (d["used"] as Dictionary).has(key(cell))


static func claim(d: Dictionary, cell: Vector2i) -> void:
	(d["used"] as Dictionary)[key(cell)] = true


static func key(cell: Vector2i) -> String:
	return "%d,%d" % [cell.x, cell.y]


static func distance(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


static func take(d: Dictionary) -> int:
	var slot: int = int(d["next"])
	d["next"] = slot + 1
	return slot


static func _place(d: Dictionary, slot: int, cell: Vector2i) -> void:
	claim(d, cell)
	(d["persons"] as Array)[slot]["pos"] = [cell.x, cell.y]


static func _fields(d: Dictionary, slot: int, fields: Dictionary) -> void:
	var person: Dictionary = (d["persons"] as Array)[slot]
	for key_name in fields:
		person[key_name] = fields[key_name]
