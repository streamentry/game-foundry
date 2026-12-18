extends RefCounted
## Mine Sweep Table rules. Pure and immutable: every move returns a new state dictionary.
##
## State: {"level", "w", "h", "n" (mines), "seed", "phase" ("ready"|"play"|"won"|"lost"),
##         "cells": Array of 0 hidden / 1 open / 2 flagged, "mines": Array of cell indices (empty
##         until the first dig), "boom": the first mine that was hit or -1, "first": first dig or -1,
##         "guess_free": bool, "lost_undo": bool (the one undo after a lost board was used)}.
## The first dig is always safe: that square and its neighbours hold no mine, so it opens an area.
## Boards are generated at the first dig from (seed, first dig) alone, so they are repeatable, and
## are retried until the deduction rules in solver.gd clear them without a guess.

const Solver = preload("res://scripts/solver.gd")
const I18n = preload("res://scripts/i18n.gd")

const HIDDEN := 0
const OPEN := 1
const FLAG := 2
const MAX_ATTEMPTS := 500
## Milestone total: boards are generated without a limit, so "Every Board" never fires.
const JOURNEY_TOTAL := 1000000
const LEVELS: Array = [
	{"id": "beginner", "name": "Beginner", "w": 6, "h": 8, "mines": 6},
	{"id": "intermediate", "name": "Intermediate", "w": 7, "h": 9, "mines": 10},
	{"id": "advanced", "name": "Advanced", "w": 8, "h": 10, "mines": 16},
]
const PHASES := ["ready", "play", "won", "lost"]


static func new_game(level: int, seed_no: int) -> Dictionary:
	var lv: Dictionary = LEVELS[clampi(level, 0, LEVELS.size() - 1)]
	var cells: Array = []
	cells.resize(int(lv["w"]) * int(lv["h"]))
	cells.fill(HIDDEN)
	return {"level": clampi(level, 0, LEVELS.size() - 1), "w": lv["w"], "h": lv["h"], "n": lv["mines"],
		"seed": seed_no, "phase": "ready", "cells": cells, "mines": [], "boom": -1, "first": -1,
		"guess_free": true, "lost_undo": false}


static func daily_seed(year: int, month: int, day: int, level: int) -> int:
	return ((year * 400 + month * 31 + day) * 10 + level) * 7 + 3


static func copy(st: Dictionary) -> Dictionary:
	var out := st.duplicate()
	out["cells"] = (st["cells"] as Array).duplicate()
	out["mines"] = (st["mines"] as Array).duplicate()
	return out


static func key(st: Dictionary) -> String:
	return "%s|%s|%s|%s" % [st["phase"], st["cells"], st["mines"], st["lost_undo"]]


static func size(st: Dictionary) -> int:
	return int(st["w"]) * int(st["h"])


static func nbrs(st: Dictionary, i: int) -> Array:
	return Solver.nbrs(int(st["w"]), int(st["h"]), i)


static func over(st: Dictionary) -> bool:
	return st["phase"] == "won" or st["phase"] == "lost"


## Mines around every square (-1 on a mine). All zeros before the first dig.
static func counts(st: Dictionary) -> Array:
	return Solver.adj_counts(int(st["w"]), int(st["h"]), st["mines"])


static func flags(st: Dictionary) -> int:
	var n := 0
	for c in st["cells"]:
		if int(c) == FLAG:
			n += 1
	return n


static func mines_left(st: Dictionary) -> int:
	return int(st["n"]) - flags(st)


static func opened(st: Dictionary) -> int:
	var n := 0
	for i in size(st):
		if int(st["cells"][i]) == OPEN and not (st["mines"] as Array).has(i):
			n += 1
	return n


static func safe_total(st: Dictionary) -> int:
	return size(st) - int(st["n"])


# ── generation ──────────────────────────────────────────────────────────────
static func generate(level: int, seed_no: int, first: int) -> Dictionary:
	var lv: Dictionary = LEVELS[level]
	var w: int = lv["w"]
	var h: int = lv["h"]
	var n: int = lv["mines"]
	var zone := {first: true}
	for j in Solver.nbrs(w, h, first):
		zone[j] = true
	var pool: Array = []
	for i in w * h:
		if not zone.has(i):
			pool.append(i)
	var fallback: Array = []
	for attempt in MAX_ATTEMPTS:
		var rng := RandomNumberGenerator.new()
		rng.seed = (seed_no * 7919 + first * 104729 + attempt * 1299709 + 17) & 0x7FFFFFFF
		var p := pool.duplicate()
		for k in range(p.size() - 1, 0, -1):
			var r := rng.randi_range(0, k)
			var t: int = p[k]
			p[k] = p[r]
			p[r] = t
		var mines: Array = p.slice(0, n)
		mines.sort()
		if attempt == 0:
			fallback = mines
		if Solver.solvable(w, h, mines, first):
			return {"mines": mines, "guess_free": true}
	return {"mines": fallback, "guess_free": false}


# ── moves ───────────────────────────────────────────────────────────────────
static func reveal(st: Dictionary, i: int) -> Dictionary:
	var s := copy(st)
	if over(s) or i < 0 or i >= size(s) or int(s["cells"][i]) != HIDDEN:
		return s
	if s["phase"] == "ready":
		var g := generate(int(s["level"]), int(s["seed"]), i)
		s["mines"] = g["mines"]
		s["guess_free"] = g["guess_free"]
		s["first"] = i
		s["phase"] = "play"
	_open(s, [i])
	return s


static func toggle_flag(st: Dictionary, i: int) -> Dictionary:
	var s := copy(st)
	if s["phase"] != "play" or i < 0 or i >= size(s):
		return s
	var c: int = s["cells"][i]
	if c == HIDDEN:
		s["cells"][i] = FLAG
	elif c == FLAG:
		s["cells"][i] = HIDDEN
	return s


## Flags around a revealed number.
static func flags_around(st: Dictionary, i: int) -> int:
	var n := 0
	for j in nbrs(st, i):
		if int(st["cells"][j]) == FLAG:
			n += 1
	return n


## Hidden, unflagged squares around a revealed number.
static func open_targets(st: Dictionary, i: int) -> Array:
	var out: Array = []
	for j in nbrs(st, i):
		if int(st["cells"][j]) == HIDDEN:
			out.append(j)
	return out


## Tapping a satisfied number opens the squares around it that are not flagged.
static func can_chord(st: Dictionary, i: int) -> bool:
	if st["phase"] != "play" or int(st["cells"][i]) != OPEN:
		return false
	var c: int = counts(st)[i]
	return c > 0 and flags_around(st, i) == c and not open_targets(st, i).is_empty()


static func chord(st: Dictionary, i: int) -> Dictionary:
	var s := copy(st)
	if not can_chord(s, i):
		return s
	_open(s, open_targets(s, i))
	return s


static func _open(s: Dictionary, starts: Array) -> void:
	var w: int = s["w"]
	var h: int = s["h"]
	var cnt := Solver.adj_counts(w, h, s["mines"])
	var queue: Array = starts.duplicate()
	var hit := false
	while not queue.is_empty():
		var i: int = queue.pop_back()
		if int(s["cells"][i]) != HIDDEN:
			continue
		s["cells"][i] = OPEN
		if int(cnt[i]) < 0:
			hit = true
			if int(s["boom"]) < 0:
				s["boom"] = i
			continue
		if int(cnt[i]) == 0:
			for j in Solver.nbrs(w, h, i):
				if int(s["cells"][j]) == HIDDEN:
					queue.append(j)
	if hit:
		s["phase"] = "lost"
	elif opened(s) == safe_total(s):
		s["phase"] = "won"
		for m in s["mines"]:
			s["cells"][m] = FLAG


## Back to the first dig on the same layout (the retry after a lost board).
static func restart(st: Dictionary) -> Dictionary:
	if int(st["first"]) < 0:
		return new_game(int(st["level"]), int(st["seed"]))
	var s := new_game(int(st["level"]), int(st["seed"]))
	s["mines"] = (st["mines"] as Array).duplicate()
	s["guess_free"] = st["guess_free"]
	s["first"] = st["first"]
	s["phase"] = "play"
	_open(s, [int(st["first"])])
	return s


# ── hints ───────────────────────────────────────────────────────────────────
static func known_from(st: Dictionary) -> Array:
	var cnt := counts(st)
	var known: Array = []
	known.resize(size(st))
	for i in size(st):
		known[i] = int(cnt[i]) if int(st["cells"][i]) == OPEN and int(cnt[i]) >= 0 else -1
	return known


## One provably safe square and why, or {} when the numbers decide nothing.
## {"cell", "anchor", "anchor2", "kind", "why"}. Player flags only change the wording.
static func hint(st: Dictionary) -> Dictionary:
	if st["phase"] != "play":
		return {}
	var known := known_from(st)
	var d := Solver.deduce(int(st["w"]), int(st["h"]), int(st["n"]), known)
	var best: Dictionary = {}
	var best_rank := 99
	var cells: Array = (d["safe"] as Dictionary).keys()
	cells.sort()
	for c in cells:
		if int(st["cells"][c]) != HIDDEN:
			continue
		var f: Dictionary = d["safe"][c]
		var rank := _rank(st, f)
		if rank < best_rank:
			best_rank = rank
			best = {"cell": int(c), "anchor": f["anchor"], "anchor2": f["anchor2"], "kind": f["kind"],
				"why": _why(st, known, f)}
	return best


static func _flagged_all(st: Dictionary, f: Dictionary) -> bool:
	var found: Array = f["mines"]
	for m in found:
		if int(st["cells"][m]) != FLAG:
			return false
	return not found.is_empty()


static func _rank(st: Dictionary, f: Dictionary) -> int:
	match f["kind"]:
		"sat":
			return 0 if _flagged_all(st, f) else 1
		"subset":
			return 2
	return 3


static func _why(st: Dictionary, known: Array, f: Dictionary) -> String:
	match f["kind"]:
		"sat":
			var n: int = known[f["anchor"]]
			if _flagged_all(st, f):
				if n == 1:
					return I18n.t("This 1 already touches its flag. Its other squares are safe.")
				return I18n.t("This %d already touches %d flags. Its other squares are safe.") % [n, n]
			return I18n.t("This %d has all its mines worked out. The rest around it are safe.") % n
		"subset":
			return I18n.t("The %d and the %d beside it show this square is safe.") % [known[f["anchor"]], known[f["anchor2"]]]
	return I18n.t("Every mine is already found, so this square is safe.")


## Why the mine `dug` was not safe, judged from the numbers just before the losing move (`before`,
## in play). Same deduction as hint(). A proved mine names the numbers that proved it; otherwise the
## reason says the numbers had not decided it and names the square they did decide as safe (lit), if any.
## {"kind": "proved"|"undecided", "anchor", "anchor2", "safe", "why"}; {} when `before` is not in play.
static func loss_reason(before: Dictionary, dug: int) -> Dictionary:
	if before["phase"] != "play":
		return {}
	var known := known_from(before)
	var d := Solver.deduce(int(before["w"]), int(before["h"]), int(before["n"]), known)
	var mine_facts: Dictionary = d["mine"]
	var safe_facts: Dictionary = d["safe"]
	if mine_facts.has(dug):
		var f: Dictionary = mine_facts[dug]
		var why := ""
		match f["kind"]:
			"sat":
				var anchor: int = f["anchor"]
				var hidden := 0
				for j in nbrs(before, anchor):
					if int(known[j]) < 0 and not safe_facts.has(j):
						hidden += 1
				if hidden == 1:
					why = I18n.t("This %d had only one hidden square left. It was a mine.") % int(known[anchor])
				else:
					why = I18n.t("This %d had only %d hidden squares left. All were mines.") % [int(known[anchor]), hidden]
			"subset":
				why = I18n.t("The %d and the %d beside it proved this square was a mine.") % [int(known[f["anchor"]]), int(known[f["anchor2"]])]
			_:
				why = I18n.t("Every safe square was found, so this one was a mine.")
		return {"kind": "proved", "anchor": int(f["anchor"]), "anchor2": int(f["anchor2"]), "safe": -1, "why": why}
	var cells: Array = safe_facts.keys()
	cells.sort()
	var safe := -1
	for c in cells:
		if int(before["cells"][c]) == HIDDEN:
			safe = int(c)
			break
	var text := I18n.t("The numbers had not decided this square. The lit one was safe.") if safe >= 0 \
		else I18n.t("The numbers could not decide any square here. It was a fair guess.")
	return {"kind": "undecided", "anchor": -1, "anchor2": -1, "safe": safe, "why": text}


# ── validation (saved games are never trusted) ──────────────────────────────
static func _is_int(v: Variant) -> bool:
	return (v is int or v is float) and not is_nan(float(v)) and not is_inf(float(v)) and float(v) == floorf(float(v))


static func valid(v: Variant) -> bool:
	if not (v is Dictionary):
		return false
	var d: Dictionary = v
	for k in ["level", "w", "h", "n", "seed", "phase", "cells", "mines", "boom", "first"]:
		if not d.has(k):
			return false
	if not (_is_int(d["level"]) and _is_int(d["w"]) and _is_int(d["h"]) and _is_int(d["n"]) and _is_int(d["seed"]) \
			and _is_int(d["boom"]) and _is_int(d["first"])):
		return false
	var lv := int(d["level"])
	if lv < 0 or lv >= LEVELS.size():
		return false
	var spec: Dictionary = LEVELS[lv]
	if int(d["w"]) != int(spec["w"]) or int(d["h"]) != int(spec["h"]) or int(d["n"]) != int(spec["mines"]):
		return false
	var total: int = int(spec["w"]) * int(spec["h"])
	if not (d["phase"] is String) or not PHASES.has(d["phase"]):
		return false
	if not (d["cells"] is Array) or (d["cells"] as Array).size() != total:
		return false
	if not (d["mines"] is Array):
		return false
	for c in d["cells"]:
		if not _is_int(c) or int(c) < 0 or int(c) > 2:
			return false
	var seen := {}
	for m in d["mines"]:
		if not _is_int(m) or int(m) < 0 or int(m) >= total or seen.has(int(m)):
			return false
		seen[int(m)] = true
	var phase: String = d["phase"]
	var mine_n: int = (d["mines"] as Array).size()
	if phase == "ready":
		if mine_n != 0:
			return false
		for c in d["cells"]:
			if int(c) != HIDDEN:
				return false
	elif mine_n != int(spec["mines"]) or int(d["first"]) < 0 or int(d["first"]) >= total:
		return false
	var boom := int(d["boom"])
	for i in total:
		if int(d["cells"][i]) == OPEN and seen.has(i) and not (phase == "lost"):
			return false
	if phase == "lost":
		if boom < 0 or boom >= total or not seen.has(boom) or int(d["cells"][boom]) != OPEN:
			return false
	elif boom != -1:
		return false
	return true


static func normalised(v: Dictionary) -> Dictionary:
	var cells: Array = []
	for c in v["cells"]:
		cells.append(int(c))
	var mines: Array = []
	for m in v["mines"]:
		mines.append(int(m))
	return {"level": int(v["level"]), "w": int(v["w"]), "h": int(v["h"]), "n": int(v["n"]), "seed": int(v["seed"]),
		"phase": String(v["phase"]), "cells": cells, "mines": mines, "boom": int(v["boom"]), "first": int(v["first"]),
		"guess_free": v.get("guess_free", true) == true, "lost_undo": v.get("lost_undo", false) == true}
