extends Node
## The turn: whose throw it is, which piece the person has chosen, and when the computer acts.
## It changes the saved game only through the ledger, saves after every throw and move, and
## tells the screens what happened. It draws nothing.

signal changed
## After a throw: the side, the value and the events it caused (a pass when nothing could move).
signal thrown(side: int, value: int, events: Array)
## After a move: the side, where from and to, and the events.
signal moved(side: int, from: int, to: int, events: Array)
signal finished

const Ledger = preload("res://scripts/ledger.gd")
const Rules = preload("res://scripts/rules.gd")
const Dice = preload("res://scripts/dice.gd")
const Hint = preload("res://scripts/hint.gd")
const Odds = preload("res://scripts/odds.gd")
const AI = preload("res://scripts/ai.gd")
const Words = preload("res://scripts/words.gd")

## Seconds before the computer throws, and before it moves.
const THROW_WAIT := 0.75
const MOVE_WAIT := 0.95
## After a throw that could not move anything, long enough to read why.
const PASS_WAIT := 1.25

var data: Dictionary = {}
## The from position the person has chosen, or -1.
var chosen := -1
## What just happened: {"events": [...]} of a move, {"pass": [side, value]} of a throw that
## could not move, or {}. Kept as facts, so that a change of language rewrites the sentence.
var news := {}
## The last hint given, for "Why?": {from, reason_key, reason_args} or {}. It goes when the
## person chooses another piece.
var last_hint := {}
## True when the last change on the table was the person's own touch, false for the computer's
## acts: a press is held back longer after one's own.
var by_person := false
## Multiplies every wait; tests set 0.
var pace := 1.0
## Captures and tests of crafted positions turn saving off.
var saving := true
## While true the computer does not act (a sheet is open).
var held := false

var _wait := -1.0


func has_game() -> bool:
	return data.get("game") is Dictionary and not (data["game"] as Dictionary).is_empty()


func state() -> Dictionary:
	return data["game"]["state"]


func level() -> int:
	return int(data["game"]["level"])


func uses_coins(side: int) -> bool:
	return bool(data["game"]["hand"][side])


func turn() -> int:
	return int(state()["turn"])


func winner() -> int:
	return int(state()["winner"])


func pending_throw() -> int:
	return int(state()["throw"])


## The news as a sentence in the current language; "" when there is nothing to say.
func news_line() -> String:
	if news.has("pass"):
		return Words.no_move(int(news["pass"][0]), level(), int(news["pass"][1]))
	if news.has("events"):
		return Words.news(news["events"], level())
	return ""


func computer_to_act() -> bool:
	return has_game() and winner() < 0 and level() >= 0 and turn() == 1


## "over", "throw" (a button), "value" (four coins at the table), "choose" or "wait".
func phase() -> String:
	if not has_game() or winner() >= 0:
		return "over"
	if pending_throw() < 0:
		if uses_coins(turn()):
			return "value"
		return "wait" if computer_to_act() else "throw"
	return "wait" if computer_to_act() else "choose"


## The from positions the side to move may move with the pending throw.
func movable() -> Array:
	var out: Array = []
	if has_game() and winner() < 0 and pending_throw() >= 0:
		for m: Dictionary in Rules.legal_moves(state()):
			out.append(int(m["from"]))
	return out


func target_of(from: int) -> int:
	if from < 0 or not has_game() or pending_throw() < 0:
		return -1
	return from + pending_throw()


## Sixteenths that the piece just moved from the chosen square is hit on the next throw.
func chosen_risk() -> int:
	return Odds.after(state(), chosen) if chosen >= 0 else -1


# --- starting and resuming ------------------------------------------------------------------

## Starts a new game from the Home sheet's choices. The seed and code are saved before the
## first throw can be shown.
func start(setup: Dictionary) -> void:
	var opts := {"pieces": int(setup.get("pieces", 7)), "safe_middle": bool(setup.get("safe_middle", true))}
	var computer := int(setup.get("level", 1))
	var coins: Array = [bool(setup["hand"][0]), bool(setup["hand"][1])]
	# The side that starts alternates from one finished game to the next; the person goes first.
	var first := int(data.get("completed", 0)) % 2
	Ledger.start_game(data, computer, coins, opts, first)
	chosen = -1
	news = {}
	last_hint = {}
	save()
	_plan()
	changed.emit()


func resume() -> void:
	chosen = -1
	news = {}
	last_hint = {}
	_plan()
	changed.emit()


func save() -> void:
	if saving:
		Ledger.save_data(data)


# --- the person's actions -------------------------------------------------------------------

## The Throw button (app dice), for whoever is to throw.
func throw_app() -> bool:
	if phase() != "throw":
		return false
	return _throw(-1)


## A number tapped after throwing four coins at the table, for either side.
func throw_coins(value: int) -> bool:
	if phase() != "value":
		return false
	return _throw(value)


func choose(from: int) -> bool:
	if phase() != "choose" or not movable().has(from):
		return false
	chosen = from
	news = {}
	by_person = true
	if not last_hint.is_empty() and int(last_hint["from"]) != from:
		last_hint = {}
	changed.emit()
	return true


func unchoose() -> void:
	if chosen >= 0:
		chosen = -1
		changed.emit()


func confirm() -> bool:
	if phase() != "choose" or chosen < 0:
		return false
	return _move(chosen)


## Chooses the piece the sharp player would move and keeps its reason for "Why?".
func hint() -> Dictionary:
	if phase() != "choose":
		return {}
	var h: Dictionary = Hint.for_state(state())
	if int(h.get("from", -1)) < 0:
		return {}
	last_hint = h
	chosen = int(h["from"])
	news = {}
	by_person = true
	changed.emit()
	return h


# --- inside ----------------------------------------------------------------------------------

func _throw(value: int) -> bool:
	var side := turn()
	var result: Dictionary = Ledger.throw_dice(data, value)
	if str(result.get("error", "")) != "":
		return false
	chosen = -1
	by_person = not (level() >= 0 and side == 1)
	var got := int(result["value"])
	var events: Array = result["events"]
	news = {}
	for e: Dictionary in events:
		if str(e.get("type")) == "pass":
			news = {"pass": [side, got]}
	save()
	_plan(not news.is_empty())
	thrown.emit(side, got, events)
	changed.emit()
	return true


func _move(from: int) -> bool:
	var side := turn()
	var to := from + pending_throw()
	var result: Dictionary = Ledger.play(data, from)
	if str(result.get("error", "")) != "":
		return false
	chosen = -1
	last_hint = {}
	by_person = not (level() >= 0 and side == 1)
	var events: Array = result["events"]
	news = {"events": events}
	save()
	_plan()
	moved.emit(side, from, to, events)
	changed.emit()
	if winner() >= 0:
		finished.emit()
	return true


## The computer's moves since the person last threw, as [from, to] pairs, read from the saved
## history, so that they are still shown after a relaunch. Empty with two people.
func trail() -> Array:
	var out: Array = []
	if not has_game() or level() < 0:
		return out
	var history: Array = state()["history"]
	for i in range(history.size() - 1, -1, -1):
		var entry: Dictionary = history[i]
		if int(entry["side"]) != 1:
			break
		if int(entry["from"]) >= 0:
			out.push_front([int(entry["from"]), int(entry["to"])])
	return out


## Sets the computer's next action, if it has one.
func _plan(after_pass: bool = false) -> void:
	_wait = -1.0
	if computer_to_act() and not (pending_throw() < 0 and uses_coins(1)):
		if pending_throw() >= 0:
			_wait = MOVE_WAIT
		else:
			_wait = PASS_WAIT if after_pass else THROW_WAIT
		_wait *= pace


## One action of the computer: a throw or a move. False when it has none.
func computer_act() -> bool:
	_wait = -1.0
	if not computer_to_act():
		return false
	if pending_throw() < 0:
		if uses_coins(1):
			return false
		return _throw(-1)
	var from: int = AI.choose(Rules.view(state()), level())
	if from < 0:
		return false
	return _move(from)


func waiting() -> bool:
	return _wait >= 0.0


func _process(delta: float) -> void:
	if _wait < 0.0 or held:
		return
	_wait -= delta
	if _wait <= 0.0:
		computer_act()
