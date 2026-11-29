extends RefCounted
## Original room layouts for The Gateless Gate. Pure data, no scene access.
## Cells are Vector2i(x, y): x runs right, y runs down, on a 5 by 5 board.
##
## Koan kinds (each room combines one or more):
##   gate       the way opens only after the figure has walked away from it
##   return     the way opens only after the figure has left the start and come back
##   stillness  the way appears only after a stretch of idle time
##   chest      the lid must be lifted, then shut again, then the figure walks off
##   guardian   a guardian holds the gap while the staff is carried; SIT bows it
##   mirror     presses come back reversed behind a glass wall until SIT
##   rotate     the floor turns with each step until SIT
##   echoes     crowded squares refuse entry while the room is loud; idle quiets it
##   key        the key opens the way only when it lies on the pad, put down there

const SIZE: int = 5
const NONE: Vector2i = Vector2i(-1, -1)
const COUNT: int = 24


static func count() -> int:
	return COUNT


static func definition(index: int) -> Dictionary:
	var room: int = clampi(index, 0, COUNT - 1)
	return _rooms()[room]


static func kind_label(kinds: Array) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for kind in kinds:
		parts.append(str(kind))
	return " + ".join(parts)


## Walls across one row (y) or column (x), leaving out the listed positions.
static func row_walls(y: int, gaps: Array = []) -> Array:
	var out: Array = []
	for x in range(SIZE):
		if not gaps.has(x):
			out.append(Vector2i(x, y))
	return out


static func column_walls(x: int, gaps: Array = []) -> Array:
	var out: Array = []
	for y in range(SIZE):
		if not gaps.has(y):
			out.append(Vector2i(x, y))
	return out


static func _def(fields: Dictionary) -> Dictionary:
	var out: Dictionary = {
		"name": "",
		"riddle": "",
		"tip": "",
		"kinds": [],
		"start": Vector2i.ZERO,
		"exit": Vector2i.ZERO,
		"walls": [],
		"mirror_walls": [],
		"echoes": [],
		"staff": NONE,
		"guardian": NONE,
		"chest": NONE,
		"key": NONE,
		"pad": NONE,
		"nudges": [],
		"words": [],
		"koan": [],
	}
	for field in fields.keys():
		out[field] = fields[field]
	return out


const TIP_DEFAULT: String = "Use the arrows or tap a square."
const TIP_OBJECTS: String = "Stepping on an item picks it up. PUT DOWN drops it here."
const TIP_CHEST: String = "The chest opens and shuts from a square beside it."
const TIP_CROWD: String = "A crowded square refuses you while the room is loud."

const WAIT_WORDS: Array = ["wait", "waiting", "stay still", "be still", "keep still"]
const LID_WORDS: Array = ["close the chest", "close chest", "shut the chest", "shut the lid", "close the lid"]
const SIT_WORDS: Array = ["sit", "sitting", "sits"]
const DOWN_WORDS: Array = ["put down", "set down", "drop", "dropped", "dropping"]
const AWAY_WORDS: Array = ["walk away", "step away", "step back", "come back", "go back"]


static func _rooms() -> Array:
	return [
		_def({
			"name": "The Gate",
			"riddle": "The gate opens for the one who turns away from it.",
			"tip": TIP_DEFAULT,
			"kinds": ["gate"],
			"start": Vector2i(2, 3), "exit": Vector2i(2, 2),
			"walls": row_walls(2, [2]),
			"nudges": [
				"Pushing harder at the gate does not change what it sees. Try a different kind of step.",
				"Step away from the gate, then let the gate see the distance you have made.",
			],
			"words": ["walk away", "step away"],
			"koan": ["walk away"],
		}),
		_def({
			"name": "The Way In",
			"riddle": "The way out is the way in. Look again at where you began.",
			"tip": TIP_DEFAULT,
			"kinds": ["return"],
			"start": Vector2i(2, 2), "exit": Vector2i(2, 0),
			"nudges": [
				"Searching the corners will not reveal a new door.",
				"Go somewhere else for a moment, then go back to the place you began.",
			],
			"words": ["step back", "come back", "go back", "return"],
			"koan": ["walk away"],
		}),
		_def({
			"name": "The Stillness",
			"riddle": "The way appears to one who has stopped searching for it.",
			"tip": "The ring fills while you are still. A move restarts it.",
			"kinds": ["stillness"],
			"start": Vector2i(0, 4), "exit": Vector2i(4, 0),
			"nudges": [
				"Searching keeps the way hidden. Notice what you are doing when nothing seems to happen.",
				"Give the ring time to finish. You do not need to move to find the way.",
			],
			"words": WAIT_WORDS,
			"koan": ["tick"],
		}),
		_def({
			"name": "The Chest",
			"riddle": "What you lift must be lowered before the way opens.",
			"tip": TIP_CHEST,
			"kinds": ["chest"],
			"start": Vector2i(2, 3), "exit": Vector2i(4, 0), "chest": Vector2i(2, 2),
			"nudges": [
				"The key is tempting. Ask what opening the chest does to the way out.",
				"Lower the lid, then walk away from the chest before you try the way.",
			],
			"words": LID_WORDS,
			"koan": ["open", "close"],
		}),
		_def({
			"name": "The Guardian",
			"riddle": "The guardian guards what you carry, not where you stand.",
			"tip": TIP_OBJECTS,
			"kinds": ["guardian"],
			"start": Vector2i(0, 4), "exit": Vector2i(2, 0),
			"walls": row_walls(2, [2]),
			"staff": Vector2i(2, 4), "guardian": Vector2i(2, 2),
			"nudges": [
				"Look at what your hands are doing before you look at the path.",
				"Lay the burden down, then sit a while. The guardian answers stillness, not force.",
			],
			"words": DOWN_WORDS + SIT_WORDS,
			"koan": ["sit"],
		}),
		_def({
			"name": "The Mirror",
			"riddle": "Each push comes back turned around. The wall in the glass has no gap, and only stillness clears it.",
			"tip": "Watch where the figure goes after each press.",
			"kinds": ["mirror"],
			"start": Vector2i(0, 4), "exit": Vector2i(4, 0),
			"mirror_walls": row_walls(2),
			"nudges": [
				"Pushing keeps the glass up. Notice what stands between you and the far side of the room.",
				"Let go of the buttons and rest. When you have been still a moment, sit.",
			],
			"words": SIT_WORDS,
			"koan": ["tick", "sit"],
		}),
		_def({
			"name": "The Turning Hall",
			"riddle": "Every step turns the floor a little. Some things are steadied by simply resting.",
			"tip": TIP_DEFAULT,
			"kinds": ["rotate"],
			"start": Vector2i(0, 4), "exit": Vector2i(4, 0),
			"nudges": [
				"Each step turns the floor. Notice how the room answers your steps.",
				"Stop the turning first, then cross the room.",
			],
			"words": SIT_WORDS,
			"koan": ["sit"],
		}),
		_def({
			"name": "The Key",
			"riddle": "The key turns only for what has been let fall.",
			"tip": TIP_OBJECTS,
			"kinds": ["key"],
			"start": Vector2i(0, 4), "exit": Vector2i(4, 0),
			"key": Vector2i(2, 4), "pad": Vector2i(2, 0),
			"nudges": [
				"A key in the hand may fit nothing. Ask where a key does its work.",
				"Carry the key to the pad, then set it on the floor there.",
			],
			"words": DOWN_WORDS,
			"koan": ["put_down"],
		}),
		_def({
			"name": "The Echoes",
			"riddle": "The crowd keeps talking while you walk through it.",
			"tip": TIP_CROWD,
			"kinds": ["echoes"],
			"start": Vector2i(0, 2), "exit": Vector2i(4, 2),
			"walls": row_walls(1) + row_walls(3),
			"echoes": [Vector2i(2, 2), Vector2i(3, 2)],
			"nudges": [
				"Walking fills the room with noise. Notice what happens when you stop.",
				"Let the room go quiet before each crowded square.",
			],
			"words": WAIT_WORDS,
			"koan": ["tick"],
		}),
		_def({
			"name": "The Narrow Guard",
			"riddle": "The guard at the gap has no quarrel with the road, only with the load.",
			"tip": TIP_OBJECTS,
			"kinds": ["guardian"],
			"start": Vector2i(0, 4), "exit": Vector2i(4, 0),
			"walls": column_walls(1, [0]),
			"staff": Vector2i(0, 2), "guardian": Vector2i(1, 0),
			"nudges": [
				"Ask what you are carrying on the way past the gap.",
				"Set the load down on the road, then rest beside the guard.",
			],
			"words": DOWN_WORDS + SIT_WORDS,
			"koan": ["sit"],
		}),
		_def({
			"name": "The Glass Corner",
			"riddle": "Turn to the corner and the glass turns you back. A rest, and the road is plain again.",
			"tip": TIP_DEFAULT,
			"kinds": ["mirror"],
			"start": Vector2i(4, 4), "exit": Vector2i(0, 0),
			"mirror_walls": row_walls(2),
			"nudges": [
				"A reflected wall stands between you and the corner. Which way does the glass send your steps?",
				"Rest for a moment, then sit.",
			],
			"words": SIT_WORDS,
			"koan": ["tick", "sit"],
		}),
		_def({
			"name": "The Long Quiet",
			"riddle": "A road seen only after a long rest, and only by one who has not been pushing.",
			"tip": "The ring fills while you are still. A move restarts it.",
			"kinds": ["stillness"],
			"start": Vector2i(4, 4), "exit": Vector2i(0, 0),
			"walls": [Vector2i(2, 1), Vector2i(2, 2), Vector2i(2, 3)],
			"nudges": [
				"The road is not behind the wall you can see. Ask what has to happen first.",
				"Give the ring its full time. Then the road is plain.",
			],
			"words": WAIT_WORDS,
			"koan": ["tick"],
		}),
		_def({
			"name": "The Long Crowd",
			"riddle": "Each voice is quieter than the last, and none will let you pass while it talks.",
			"tip": TIP_CROWD,
			"kinds": ["echoes"],
			"start": Vector2i(0, 0), "exit": Vector2i(0, 4),
			"walls": column_walls(1),
			"echoes": [Vector2i(0, 2), Vector2i(0, 3)],
			"nudges": [
				"Each crowded square waits for the room to be quiet. Stepping on one makes it loud again.",
				"Stand still between the voices.",
			],
			"words": WAIT_WORDS,
			"koan": ["tick"],
		}),
		_def({
			"name": "The Chest Corner",
			"riddle": "Lifting a lid tells you what is inside. It does not tell you how to leave.",
			"tip": TIP_CHEST,
			"kinds": ["chest"],
			"start": Vector2i(2, 4), "exit": Vector2i(2, 0), "chest": Vector2i(2, 3),
			"nudges": [
				"What did you learn from lifting the lid? Ask whether the way needs the lid lifted.",
				"Lower the lid, step to the side, and go on from there.",
			],
			"words": LID_WORDS,
			"koan": ["open", "close"],
		}),
		_def({
			"name": "The Second Glass",
			"riddle": "The glass stands upright in the middle of the room. Nothing on it is what it seems.",
			"tip": TIP_DEFAULT,
			"kinds": ["mirror"],
			"start": Vector2i(0, 4), "exit": Vector2i(4, 0),
			"mirror_walls": column_walls(2),
			"nudges": [
				"Trying the near side gets nowhere. Try the room as it looks when the glass is down.",
				"Rest a moment, then sit.",
			],
			"words": SIT_WORDS,
			"koan": ["tick", "sit"],
		}),
		_def({
			"name": "The Second Gate",
			"riddle": "The door reads distance, not courage, and not the way you came.",
			"tip": TIP_DEFAULT,
			"kinds": ["gate"],
			"start": Vector2i(2, 2), "exit": Vector2i(2, 0),
			"walls": [Vector2i(0, 1), Vector2i(1, 1), Vector2i(3, 1), Vector2i(4, 1)],
			"nudges": [
				"The door cannot be pushed open from the near side. Ask what it has noticed.",
				"Step back toward the start, then the door can see the distance.",
			],
			"words": AWAY_WORDS,
			"koan": ["walk away"],
		}),
		_def({
			"name": "The Gate Behind You",
			"riddle": "The door waits for you to leave, and for you to come home again.",
			"tip": TIP_DEFAULT,
			"kinds": ["gate", "return"],
			"start": Vector2i(2, 3), "exit": Vector2i(2, 2),
			"walls": row_walls(2, [2]),
			"nudges": [
				"Going straight at the door has been tried. Count the places you have been.",
				"Leave the square you began on, then return to it before the door.",
			],
			"words": AWAY_WORDS,
			"koan": ["walk away"],
		}),
		_def({
			"name": "The Lid and the Stillness",
			"riddle": "The lid tells the truth only to one who has lowered it, and the road shows itself after a long quiet.",
			"tip": TIP_CHEST,
			"kinds": ["chest", "stillness"],
			"start": Vector2i(2, 3), "exit": Vector2i(4, 0), "chest": Vector2i(2, 2),
			"nudges": [
				"The lid and the road each have a condition. Neither is met by pressing.",
				"Lower the lid, step off to the side, and give the ring its full time.",
			],
			"words": LID_WORDS + WAIT_WORDS,
			"koan": ["open", "close", "tick"],
		}),
		_def({
			"name": "The Quiet Crowd",
			"riddle": "Both the crowd and the road need a long rest before they will let you through.",
			"tip": TIP_CROWD,
			"kinds": ["stillness", "echoes"],
			"start": Vector2i(0, 2), "exit": Vector2i(4, 2),
			"walls": row_walls(1) + row_walls(3),
			"echoes": [Vector2i(2, 2), Vector2i(3, 2)],
			"nudges": [
				"Something in the room is louder than the road. Ask which one answers to waiting.",
				"Let each crowded square go quiet before you enter it. The road follows.",
			],
			"words": WAIT_WORDS,
			"koan": ["tick"],
		}),
		_def({
			"name": "The Turning Key",
			"riddle": "The floor turns with each step, and the key answers only to what is let fall.",
			"tip": TIP_OBJECTS,
			"kinds": ["rotate", "key"],
			"start": Vector2i(0, 4), "exit": Vector2i(4, 0),
			"key": Vector2i(2, 4), "pad": Vector2i(2, 0),
			"nudges": [
				"While the floor turns, your presses do not go where you aim them.",
				"Stop the turning, carry the key to the pad, then leave it there.",
			],
			"words": SIT_WORDS + DOWN_WORDS,
			"koan": ["sit", "put_down"],
		}),
		_def({
			"name": "The Glass and the Return",
			"riddle": "The glass shows the way upside down until you rest. The way opens only to one who has wandered and then arrived where they began.",
			"tip": TIP_DEFAULT,
			"kinds": ["mirror", "return"],
			"start": Vector2i(2, 3), "exit": Vector2i(2, 0),
			"mirror_walls": row_walls(2),
			"nudges": [
				"The glass turns every press around. Rest first, then ask about the start.",
				"Rest, then leave the start and come back to it before the top of the room.",
			],
			"words": SIT_WORDS + AWAY_WORDS + ["return"],
			"koan": ["tick", "sit", "walk away"],
		}),
		_def({
			"name": "The Key and the Crowd",
			"riddle": "The voices grow quiet only for one who is still, and the key turns only for what has been let fall.",
			"tip": TIP_OBJECTS,
			"kinds": ["echoes", "key"],
			"start": Vector2i(0, 2), "exit": Vector2i(4, 0),
			"walls": row_walls(1, [4]) + row_walls(3),
			"echoes": [Vector2i(2, 2), Vector2i(3, 2)],
			"key": Vector2i(1, 2), "pad": Vector2i(4, 1),
			"nudges": [
				"Some squares refuse you while the room is loud. Carrying the key does not make the room louder.",
				"Pass each crowded square after the room goes quiet, then leave the key on the pad.",
			],
			"words": WAIT_WORDS + DOWN_WORDS,
			"koan": ["tick", "put_down"],
		}),
		_def({
			"name": "The Turning Chest",
			"riddle": "The floor turns beneath a lid that must stay down.",
			"tip": TIP_CHEST,
			"kinds": ["rotate", "chest"],
			"start": Vector2i(0, 4), "exit": Vector2i(4, 0), "chest": Vector2i(1, 4),
			"nudges": [
				"Before the lid, the floor. Ask what the room does while you move.",
				"Stop the turning, shut the lid, then keep a little distance from it.",
			],
			"words": SIT_WORDS + LID_WORDS,
			"koan": ["sit", "open", "close"],
		}),
		_def({
			"name": "The Whole Gate",
			"riddle": "Every small rule at once, and none of them spoken aloud.",
			"tip": TIP_OBJECTS,
			"kinds": ["rotate", "stillness", "key"],
			"start": Vector2i(0, 4), "exit": Vector2i(4, 0),
			"key": Vector2i(2, 4), "pad": Vector2i(2, 2),
			"nudges": [
				"Three conditions guard one way out. Solve them in the order the room gives them.",
				"Stop the turning, carry the key to the pad and leave it, then give the ring its full time.",
			],
			"words": SIT_WORDS + DOWN_WORDS + WAIT_WORDS,
			"koan": ["sit", "put_down", "tick"],
		}),
	]
