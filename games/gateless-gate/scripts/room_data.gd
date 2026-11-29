extends RefCounted
## Original room layouts for The Gateless Gate. Pure data, no scene access.
## Cells are Vector2i(x, y): x runs right, y runs down, on a 5 by 5 board.

const SIZE: int = 5
const NONE: Vector2i = Vector2i(-1, -1)
const COUNT: int = 6


static func count() -> int:
	return COUNT


static func definition(index: int) -> Dictionary:
	match index:
		1:
			return _guardian_room()
		2:
			return _stillness_room()
		3:
			return _mirror_room()
		4:
			return _chest_room()
		5:
			return _entrance_room()
	return _gate_room()


static func _wall_row() -> Array:
	return [Vector2i(0, 2), Vector2i(1, 2), Vector2i(3, 2), Vector2i(4, 2)]


static func _room(title: String, riddle: String, tip: String, mechanic: String,
		start: Vector2i, exit: Vector2i, walls: Array, staff: Vector2i,
		guardian: Vector2i, chest: Vector2i, nudges: Array,
		mirror_walls: Array = []) -> Dictionary:
	return {
		"name": title,
		"riddle": riddle,
		"tip": tip,
		"mechanic": mechanic,
		"start": start,
		"exit": exit,
		"walls": walls,
		"mirror_walls": mirror_walls,
		"staff": staff,
		"guardian": guardian,
		"chest": chest,
		"nudges": nudges,
	}


static func _gate_room() -> Dictionary:
	return _room(
		"The Gate",
		"The gate opens for the one who turns away from it.",
		"Walls stop you. The gate is the gap in the wall.",
		"gate", Vector2i(2, 3), Vector2i(2, 2), _wall_row(), NONE, NONE, NONE,
		[
			"Pushing harder at the gate does not change what it sees. Try a different kind of step.",
			"Step away from the gate first. Standing close to it again keeps it open.",
		])


static func _guardian_room() -> Dictionary:
	return _room(
		"The Guardian",
		"The guardian guards what you carry, not where you stand.",
		"Some things are heavier than they look. Notice what your hands are holding.",
		"guardian", Vector2i(0, 4), Vector2i(2, 0), _wall_row(), Vector2i(2, 4),
		Vector2i(2, 2), NONE,
		[
			"Look at what your hands are doing before you look at the path.",
			"Lay the burden down, then sit a while. The guardian answers stillness, not force.",
		])


static func _stillness_room() -> Dictionary:
	return _room(
		"The Stillness",
		"The way appears to one who has stopped searching for it.",
		"The ring fills while you are still. Any press starts it over.",
		"stillness", Vector2i(0, 4), Vector2i(4, 0), [], NONE, NONE, NONE,
		[
			"Searching keeps the way hidden. Notice what you are doing when nothing seems to happen.",
			"Give the ring time to finish. You do not need to move to find the way.",
		])


static func _mirror_room() -> Dictionary:
	## While the glass is up, a wall runs across the whole room in the reflection
	## and every direction is turned round. Only sitting clears the glass, and the
	## wall with it, so no press sequence can reach the exit while it holds.
	return _room(
		"The Mirror",
		"Each push comes back turned around. The wall in the glass has no gap, and only stillness clears it.",
		"After a press, watch where the figure really goes. The glass clears when you sit.",
		"mirror", Vector2i(0, 4), Vector2i(4, 0), [], NONE, NONE, NONE,
		[
			"Pushing keeps the glass up. Notice what stands between you and the far side of the room.",
			"Let go of the buttons and rest. When you have been still a moment, sit.",
		],
		_mirror_line())


static func _mirror_line() -> Array:
	return [Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 2)]


static func _chest_room() -> Dictionary:
	return _room(
		"The Chest",
		"Leave the lid shut, and the way lets you out.",
		"You can open or close the chest from beside it.",
		"chest", Vector2i(2, 3), Vector2i(4, 0), [], NONE, NONE, Vector2i(2, 2),
		[
			"The key is tempting. Ask what opening the chest does to the way out.",
			"Close the lid if you opened it, then walk on without reaching back.",
		])


static func _entrance_room() -> Dictionary:
	return _room(
		"The Way In",
		"The way out is the way in. Look again at where you began.",
		"Every square looks alike. Keep your bearings.",
		"entrance", Vector2i(2, 2), Vector2i(2, 4), [], NONE, NONE, NONE,
		[
			"Searching the corners will not reveal a new door.",
			"Step back to the place you came in through.",
		])
