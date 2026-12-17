extends RefCounted
## Pure Dominoes rules: the double-six set, a seeded deal, Draw and Block play, the
## chain with two open ends, scoring and save validation. No scene code lives here.
## Tiles are ids 0..27 in (low, high) order: 0 = 0-0, 1 = 0-1 ... 27 = 6-6.

const HAND := 7
const TARGET := 100
const MODES := ["draw", "block"]
const _PAIRS := [[0, 0], [0, 1], [0, 2], [0, 3], [0, 4], [0, 5], [0, 6], [1, 1], [1, 2], [1, 3], [1, 4], [1, 5], [1, 6], [2, 2], [2, 3], [2, 4], [2, 5], [2, 6], [3, 3], [3, 4], [3, 5], [3, 6], [4, 4], [4, 5], [4, 6], [5, 5], [5, 6], [6, 6]]
const WORDS := ["blank", "one", "two", "three", "four", "five", "six"]


static func low(t: int) -> int:
	return _PAIRS[t][0]


static func high(t: int) -> int:
	return _PAIRS[t][1]


static func pips(t: int) -> int:
	return low(t) + high(t)


static func is_double(t: int) -> bool:
	return low(t) == high(t)


static func tile_id(a: int, b: int) -> int:
	var lo := mini(a, b)
	var hi := maxi(a, b)
	for t in 28:
		if _PAIRS[t][0] == lo and _PAIRS[t][1] == hi:
			return t
	return -1


## "6-4" (the larger number first).
static func name_of(t: int) -> String:
	return "%d-%d" % [high(t), low(t)]


## Spoken name for screen readers: "six-four", "double five".
static func spoken(t: int) -> String:
	if is_double(t):
		return String(TranslationServer.translate("double %s")) % TranslationServer.translate(WORDS[low(t)])
	return "%s-%s" % [TranslationServer.translate(WORDS[high(t)]), TranslationServer.translate(WORDS[low(t)])]


static func hand_pips(hand: Array) -> int:
	var n := 0
	for t in hand:
		n += pips(int(t))
	return n


# ── deal ────────────────────────────────────────────────────────────────────
## A seeded round: 7 tiles each, the rest is the boneyard. Odd rounds you lead,
## even rounds the computer leads. The same number and mode always deal the same.
static func deal(number: int, mode: String = "draw") -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = number * 7919 + 104729
	var deck: Array = range(28)
	for i in range(deck.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Variant = deck[i]
		deck[i] = deck[j]
		deck[j] = tmp
	return {
		"mode": mode if mode in MODES else "draw", "number": number,
		"hands": [deck.slice(0, HAND), deck.slice(HAND, HAND * 2)],
		"boneyard": deck.slice(HAND * 2),
		"chain": [], "turn": 0 if number % 2 == 1 else 1, "phase": "play", "passes": 0, "result": {},
	}


static func copy(st: Dictionary) -> Dictionary:
	return {
		"mode": st["mode"], "number": st["number"],
		"hands": [(st["hands"][0] as Array).duplicate(), (st["hands"][1] as Array).duplicate()],
		"boneyard": (st["boneyard"] as Array).duplicate(),
		"chain": (st["chain"] as Array).duplicate(true),
		"turn": st["turn"], "phase": st["phase"], "passes": st["passes"],
		"result": (st["result"] as Dictionary).duplicate(true),
	}


static func key(st: Dictionary) -> String:
	return JSON.stringify([st["mode"], st["hands"], st["boneyard"], st["chain"], st["turn"], st["phase"], st["passes"]])


# ── the chain ───────────────────────────────────────────────────────────────
## The open numbers: {"l": value or -1, "r": value or -1} (-1 while the chain is empty).
static func ends(st: Dictionary) -> Dictionary:
	var ch: Array = st["chain"]
	if ch.is_empty():
		return {"l": -1, "r": -1}
	return {"l": int(ch[0]["l"]), "r": int(ch[ch.size() - 1]["r"])}


## Can tile t go on the given end ("l" or "r")? An empty chain takes any tile.
static func fits(st: Dictionary, t: int, end: String) -> bool:
	var e := ends(st)
	if e["l"] < 0:
		return true
	var v: int = e[end]
	return low(t) == v or high(t) == v


## Where tile t may go: [] , ["r"], ["l"] or ["l", "r"]. When both ends show the same
## number the two places are the same, so only "r" is offered.
static func places(st: Dictionary, t: int) -> Array:
	var e := ends(st)
	if e["l"] < 0:
		return ["r"]
	var out: Array = []
	if fits(st, t, "l") and e["l"] != e["r"]:
		out.append("l")
	if fits(st, t, "r"):
		out.append("r")
	return out


## Every legal play for a player: [{"tile", "end"}], in tile id order.
static func legal_plays(st: Dictionary, who: int) -> Array:
	var out: Array = []
	var hand: Array = (st["hands"][who] as Array).duplicate()
	hand.sort()
	for t in hand:
		for end in places(st, t):
			out.append({"tile": t, "end": end})
	return out


static func playable_tiles(st: Dictionary, who: int) -> Array:
	var out: Array = []
	for p in legal_plays(st, who):
		if not p["tile"] in out:
			out.append(p["tile"])
	return out


static func can_play(st: Dictionary, who: int) -> bool:
	return st["phase"] == "play" and st["turn"] == who and not playable_tiles(st, who).is_empty()


## Draw mode: with no tile to play you draw from the boneyard until one fits.
static func can_draw(st: Dictionary, who: int) -> bool:
	return st["phase"] == "play" and st["turn"] == who and st["mode"] == "draw" \
		and not (st["boneyard"] as Array).is_empty() and playable_tiles(st, who).is_empty() \
		and not (st["chain"] as Array).is_empty()


## You pass only with nothing to play and nothing to draw.
static func can_pass(st: Dictionary, who: int) -> bool:
	return st["phase"] == "play" and st["turn"] == who and playable_tiles(st, who).is_empty() \
		and not (st["chain"] as Array).is_empty() and not can_draw(st, who)


## Plays tile t on `end`. Returns a new state; an illegal play returns the state unchanged.
static func play(st: Dictionary, who: int, t: int, end: String) -> Dictionary:
	var out := copy(st)
	if st["phase"] != "play" or st["turn"] != who or not t in st["hands"][who] or not end in places(st, t):
		return out
	var link := {"t": t, "l": low(t), "r": high(t)}
	var chain: Array = out["chain"]
	if not chain.is_empty():
		if end == "r":
			var v: int = ends(st)["r"]
			link = {"t": t, "l": v, "r": high(t) if low(t) == v else low(t)}
		else:
			var v2: int = ends(st)["l"]
			link = {"t": t, "l": high(t) if low(t) == v2 else low(t), "r": v2}
	if end == "l" and not chain.is_empty():
		chain.push_front(link)
	else:
		chain.append(link)
	(out["hands"][who] as Array).erase(t)
	out["passes"] = 0
	if (out["hands"][who] as Array).is_empty():
		out["phase"] = "over"
		out["result"] = _domino_result(out, who)
	else:
		out["turn"] = 1 - who
	return out


static func draw(st: Dictionary, who: int) -> Dictionary:
	var out := copy(st)
	if not can_draw(st, who):
		return out
	var t: int = (out["boneyard"] as Array).pop_back()
	(out["hands"][who] as Array).append(t)
	return out


static func pass_turn(st: Dictionary, who: int) -> Dictionary:
	var out := copy(st)
	if not can_pass(st, who):
		return out
	out["passes"] = int(out["passes"]) + 1
	out["turn"] = 1 - who
	if int(out["passes"]) >= 2:
		out["phase"] = "over"
		out["result"] = _block_result(out)
	return out


static func _domino_result(st: Dictionary, winner: int) -> Dictionary:
	var p: Array = [hand_pips(st["hands"][0]), hand_pips(st["hands"][1])]
	return {"kind": "domino", "winner": winner, "points": p[1 - winner], "pips": p}


static func _block_result(st: Dictionary) -> Dictionary:
	var p: Array = [hand_pips(st["hands"][0]), hand_pips(st["hands"][1])]
	if p[0] == p[1]:
		return {"kind": "tie", "winner": -1, "points": 0, "pips": p}
	var w := 0 if p[0] < p[1] else 1
	return {"kind": "block", "winner": w, "points": absi(p[0] - p[1]), "pips": p}


# ── match scoring ───────────────────────────────────────────────────────────
static func add_score(scores: Array, result: Dictionary) -> Array:
	var out := [int(scores[0]), int(scores[1])]
	var w := int(result.get("winner", -1))
	if w >= 0:
		out[w] += int(result.get("points", 0))
	return out


## 0 or 1 once someone reaches the target (the higher total if both did), else -1.
static func match_winner(scores: Array) -> int:
	var a := int(scores[0])
	var b := int(scores[1])
	if a < TARGET and b < TARGET:
		return -1
	return 0 if a >= b else 1


# ── save validation ─────────────────────────────────────────────────────────
static func _ints(v: Variant, lo: int, hi: int) -> Variant:
	if not v is Array:
		return null
	var out: Array = []
	for x in v:
		if not (x is int or x is float) or is_nan(float(x)) or is_inf(float(x)):
			return null
		var i := int(x)
		if i < lo or i > hi:
			return null
		out.append(i)
	return out


static func _norm_result(res: Dictionary) -> Dictionary:
	var out := {}
	for k in res:
		var v: Variant = res[k]
		if v is float:
			out[k] = int(v)
		elif v is Array:
			var a: Array = []
			for x in v:
				a.append(int(x) if x is float else x)
			out[k] = a
		else:
			out[k] = v
	return out


## A checked, int-clean copy of a saved state. Call only after valid() is true.
static func normalised(st: Dictionary) -> Dictionary:
	var chain: Array = []
	for link in st["chain"]:
		chain.append({"t": int(link["t"]), "l": int(link["l"]), "r": int(link["r"])})
	var res: Dictionary = st.get("result", {}) if st.get("result") is Dictionary else {}
	return {
		"mode": str(st["mode"]), "number": int(st["number"]),
		"hands": [_ints(st["hands"][0], 0, 27), _ints(st["hands"][1], 0, 27)],
		"boneyard": _ints(st["boneyard"], 0, 27), "chain": chain,
		"turn": int(st["turn"]), "phase": str(st["phase"]), "passes": int(st["passes"]),
		"result": _norm_result(res),
	}


static func valid(st: Variant) -> bool:
	if not st is Dictionary:
		return false
	for k in ["mode", "number", "hands", "boneyard", "chain", "turn", "phase", "passes"]:
		if not st.has(k):
			return false
	if not str(st["mode"]) in MODES or not str(st["phase"]) in ["play", "over"]:
		return false
	for k in ["number", "turn", "passes"]:
		if not (st[k] is int or st[k] is float) or is_nan(float(st[k])) or is_inf(float(st[k])):
			return false
	if int(st["turn"]) < 0 or int(st["turn"]) > 1 or int(st["passes"]) < 0 or int(st["passes"]) > 2:
		return false
	if not st["hands"] is Array or (st["hands"] as Array).size() != 2 or not st["chain"] is Array:
		return false
	var h0: Variant = _ints(st["hands"][0], 0, 27)
	var h1: Variant = _ints(st["hands"][1], 0, 27)
	var yard: Variant = _ints(st["boneyard"], 0, 27)
	if h0 == null or h1 == null or yard == null:
		return false
	var seen := {}
	for group in [h0, h1, yard]:
		for t in group:
			if seen.has(t):
				return false
			seen[t] = true
	var prev := -1
	for link in st["chain"]:
		if not link is Dictionary or not (link.get("t") is int or link.get("t") is float):
			return false
		var lv: Variant = link.get("l")
		var rv: Variant = link.get("r")
		if not (lv is int or lv is float) or not (rv is int or rv is float):
			return false
		var t := int(link["t"])
		var l := int(lv)
		var r := int(rv)
		if t < 0 or t > 27 or seen.has(t) or l < 0 or l > 6 or r < 0 or r > 6:
			return false
		if not ((low(t) == l and high(t) == r) or (low(t) == r and high(t) == l)):
			return false
		if prev >= 0 and prev != l:
			return false
		prev = r
		seen[t] = true
	return seen.size() == 28
