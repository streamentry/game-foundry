extends SceneTree
## Board description checks: every room names its figure, exit and objects correctly,
## stays under the screen-reader limit, changes after a move, and reports held items
## and an open way.

const Copy = preload("res://scripts/copy.gd")
const Rules = preload("res://scripts/rules.gd")
const RoomData = preload("res://scripts/room_data.gd")

const LIMIT: int = 300
const KEY_ROOM: int = 7
const GATE_ROOM: int = 0

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	for index in range(RoomData.count()):
		_check_room(index)
	_check_moves_change_text()
	_check_held_key()
	_check_open_and_shut_way()
	print("Gateless Gate board description: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check_room(index: int) -> void:
	var room_name: String = str(RoomData.definition(index)["name"])
	var state: Dictionary = Rules.new_room(index)
	var text: String = Copy.board_description(state, room_name, Rules.shut_reason(state))
	var kinds: Array = state["kinds"]
	var label: String = "room %d" % (index + 1)
	expect(text != "", "%s has a board description" % label)
	expect(text.length() <= LIMIT, "%s description is at most %d characters" % [label, LIMIT])
	expect(text.contains("column"), "%s description gives columns" % label)
	expect(text.contains(room_name), "%s description names the room" % label)
	expect(text.contains("Guardian at") == (state["guardian"] != Rules.NONE),
		"%s mentions a guardian only when one is present" % label)
	expect(text.contains("Key at") == (state["key"] != Rules.NONE),
		"%s mentions a key only when one is present" % label)
	expect(text.contains("Chest at") == ("chest" in kinds),
		"%s mentions a chest only when the room has one" % label)
	expect(text.contains("Glass wall up") == ("mirror" in kinds),
		"%s mentions the glass wall only when the room has a mirror" % label)


## Some accepted move must change the description, since the figure's column or row changes.
func _check_moves_change_text() -> void:
	for index in range(RoomData.count()):
		var room_name: String = str(RoomData.definition(index)["name"])
		var state: Dictionary = Rules.new_room(index)
		var before: String = Copy.board_description(state, room_name, Rules.shut_reason(state))
		var moved: bool = false
		for direction in ["up", "down", "left", "right"]:
			var result: Dictionary = Rules.act(state, direction)
			if not bool(result["ok"]):
				continue
			var after_state: Dictionary = result["state"]
			var after: String = Copy.board_description(after_state, room_name, Rules.shut_reason(after_state))
			expect(after != before, "room %d description changes after an accepted move" % (index + 1))
			moved = true
			break
		expect(moved, "room %d has at least one accepted move from the start" % (index + 1))


func _check_held_key() -> void:
	var state: Dictionary = Rules.new_room(KEY_ROOM)
	expect("key" in state["kinds"], "the key room has the key kind")
	state["held"] = "key"
	var room_name: String = str(RoomData.definition(KEY_ROOM)["name"])
	var text: String = Copy.board_description(state, room_name, Rules.shut_reason(state))
	expect(text.contains("You hold the key"), "a held key is reported")
	expect(text.length() <= LIMIT, "the held-key description is at most %d characters" % LIMIT)


func _check_open_and_shut_way() -> void:
	var state: Dictionary = Rules.new_room(GATE_ROOM)
	var room_name: String = str(RoomData.definition(GATE_ROOM)["name"])
	var shut_text: String = Copy.board_description(state, room_name, Rules.shut_reason(state))
	expect(shut_text.contains("way shut: the gate is shut."), "a shut way gives its reason")
	expect(not shut_text.contains("way open"), "a shut way is not described as open")
	var opened: Dictionary = state.duplicate(true)
	opened["gate_open"] = true
	expect(Rules.shut_reason(opened) == "", "the gate room is open once the gate is open")
	var open_text: String = Copy.board_description(opened, room_name, Rules.shut_reason(opened))
	expect(open_text.contains("way open"), "an open way says so")
	expect(not open_text.contains("way shut"), "an open way does not say it is shut")
