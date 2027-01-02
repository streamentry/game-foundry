extends RefCounted
## The panel on the bench: the player's digits and small notes, undo, and the hint with its reason.
## Pure rules, no scene. Inlaid digits never change. Every change can be undone, notes included.

const Logic = preload("res://scripts/logic.gd")
const HISTORY := 5000

var panel: Dictionary
var values: Array = []
var notes: Array = []  # one mask of small digits for each square
var hints := 0
var _past: Array = []


func _init(the_panel: Dictionary, saved: Dictionary = {}) -> void:
	panel = the_panel
	values = panel["givens"].duplicate()
	notes.resize(values.size())
	notes.fill(0)
	hints = maxi(int(saved.get("hints", 0)), 0)
	var v: String = saved.get("values", "")
	var n: Array = saved.get("notes", [])
	if v.length() == values.size():
		for i in values.size():
			var d := v.unicode_at(i) - 48
			if not inlaid(i) and d >= 0 and d <= int(panel["sizes"][i]):
				values[i] = d
	if n.size() == values.size():
		for i in values.size():
			if values[i] == 0:
				notes[i] = int(n[i]) & room(i)


func saved() -> Dictionary:
	return {"values": "".join(PackedStringArray(values.map(func(d: int) -> String: return str(d)))),
		"notes": notes.duplicate(), "hints": hints, "done": is_done()}


func inlaid(i: int) -> bool:
	return int(panel["givens"][i]) > 0


## All digits the piece of square i can hold, as a mask.
func room(i: int) -> int:
	return (1 << int(panel["sizes"][i])) - 1


func begun() -> bool:
	return values != panel["givens"] or notes.any(func(m: int) -> bool: return m != 0)


# --- changes ---

## Sets a digit, or lifts it when it is there already. Returns "" or why nothing changed.
func put(i: int, digit: int) -> String:
	var no := _refusal(i, digit)
	if no != "":
		return no
	_remember()
	if int(values[i]) == digit:
		values[i] = 0
		return ""
	values[i] = digit
	notes[i] = 0
	# The note of this digit is crossed out wherever it can no longer be right.
	for j in panel["peers"][i]:
		notes[j] = int(notes[j]) & ~Logic.bit(digit)
	return ""


## Writes or removes a small digit. A square that holds a digit takes no notes.
func note(i: int, digit: int) -> String:
	var no := _refusal(i, digit)
	if no != "":
		return no
	if int(values[i]) > 0:
		return "filled"
	_remember()
	notes[i] = int(notes[i]) ^ Logic.bit(digit)
	return ""


func _refusal(i: int, digit: int) -> String:
	if i < 0 or i >= values.size():
		return "no_square"
	if inlaid(i):
		return "inlaid"
	if digit < 1 or digit > int(panel["sizes"][i]):
		return "too_big"
	return ""


func erase(i: int) -> String:
	if i < 0 or i >= values.size():
		return "no_square"
	if inlaid(i):
		return "inlaid"
	if int(values[i]) == 0 and int(notes[i]) == 0:
		return "empty"
	_remember()
	values[i] = 0
	notes[i] = 0
	return ""


func can_undo() -> bool:
	return not _past.is_empty()


func undo() -> bool:
	if _past.is_empty():
		return false
	var was: Array = _past.pop_back()
	values = was[0]
	notes = was[1]
	return true


func start_over() -> bool:
	if not begun():
		return false
	_remember()
	values = panel["givens"].duplicate()
	notes.fill(0)
	return true


func _remember() -> void:
	_past.append([values.duplicate(), notes.duplicate()])
	if _past.size() > HISTORY:
		_past.pop_front()


# --- what the panel shows ---

## Squares whose digit is twice in its piece or touches its equal.
func wrong() -> Array:
	var out: Array = []
	for i in values.size():
		if int(values[i]) == 0:
			continue
		for j in panel["peers"][i]:
			if values[j] == values[i]:
				out.append(i)
				break
	return out


## For each piece, whether it is full and breaks no rule: then it is polished.
func polished() -> Array:
	var bad := wrong()
	return panel["pieces"].map(func(piece: Array) -> bool:
		return piece.all(func(i: int) -> bool: return int(values[i]) > 0 and not bad.has(i)))


func is_done() -> bool:
	return not values.has(0) and wrong().is_empty()


# --- the hint ---

## {cell, digit, kind, before}; kind "mistake" (digit 0) points at a digit that cannot stay.
func hint() -> Dictionary:
	if is_done():
		return {}
	var bad := wrong()
	for pass_no in 2:  # a digit that breaks a rule in plain sight comes first
		for i in values.size():
			if int(values[i]) > 0 and values[i] != panel["solution"][i] and (pass_no == 1 or bad.has(i)):
				return {"cell": i, "digit": 0, "kind": "mistake", "before": []}
	var step := Logic.next_step(panel, values)
	if not step.is_empty():
		step["filled"] = Logic.filled_proof(panel, values, step)
	return step


## The proof in steps, each with a letter and its squares. Two steps in a row about the same squares
## are told as one; further apart they stay two, because the later one may need what lies between.
static func proof(step: Dictionary) -> Array:
	var out: Array = []
	for c in step.get("before", []):
		var last: Dictionary = out[-1] if not out.is_empty() else {}
		if c["kind"] == "touch" and last.get("kind") == "touch" and last["squares"] == c["cause"] and c["cause"].size() > 1:
			last["mask"] = int(last["mask"]) | int(c["mask"])
		else:
			out.append({"letter": String.chr(65 + out.size()), "kind": c["kind"], "squares": c["cause"], "mask": c["mask"]})
	return out
