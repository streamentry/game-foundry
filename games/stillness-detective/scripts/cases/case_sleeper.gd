extends RefCounted
## Case 2: The Sleeper Compartment. A night-train compartment. Holds run longer
## than case 1 and the target rings are smaller (radius 44). The second clue
## chains: the wool on the hook must be found before the bell pull.

const Palette = preload("res://scripts/palette.gd")
const Shapes = preload("res://scripts/case_shapes.gd")

const WALL: Color = Palette.WALL_SLEEPER
const FLOOR: Color = Color("#8C6B4F")
const FRAME: Color = Color("#5B4636")
const GLASS_NIGHT: Color = Color("#2F3E55")
const GLASS_CORRIDOR: Color = Color("#B8C7CC")
const BLIND: Color = Color("#C9B38F")
const BRASS: Color = Color("#B08D3E")
const CLOCK_FACE: Color = Color("#FAF6EE")
const INK: Color = Color("#2B2A33")
const BLANKET: Color = Color("#7D8FA8")
const COAT: Color = Color("#4E5D7A")
const SMOKE: Color = Color("#8A8294")
const MARK: Color = Color("#3A6145")
const ACCENT: Color = Color("#3D5A80")


func data() -> Dictionary:
	return {
		"id": "sleeper",
		"order": 2,
		"title": "The Sleeper Compartment",
		"intro": "A night train, one sleeping compartment and a watch that says ten past two. Five clues are hidden in the carriage.",
		"wall": WALL,
		"floor": FLOOR,
		"targets": {
			"lamp": {"at": Vector2(80.0, 120.0), "r": 44.0},
			"watch": {"at": Vector2(120.0, 318.0), "r": 44.0},
			"hook": {"at": Vector2(60.0, 240.0), "r": 44.0},
			"bell": {"at": Vector2(352.0, 200.0), "r": 44.0},
		},
		"shapes": [
			Shapes.rect(0.0, 0.0, 382.0, 300.0, WALL),
			Shapes.rect(0.0, 300.0, 382.0, 100.0, FLOOR),
			Shapes.rect(0.0, 70.0, 34.0, 230.0, FRAME),
			Shapes.rect(8.0, 90.0, 18.0, 70.0, GLASS_CORRIDOR),
			Shapes.rect(232.0, 70.0, 120.0, 120.0, FRAME),
			Shapes.rect(238.0, 76.0, 108.0, 108.0, GLASS_NIGHT),
			Shapes.rect(238.0, 76.0, 108.0, 40.0, BLIND),
			Shapes.line(80.0, 150.0, 80.0, 124.0, FRAME),
			Shapes.rect(64.0, 118.0, 32.0, 28.0, BRASS),
			Shapes.rect(40.0, 196.0, 130.0, 8.0, FRAME),
			Shapes.rect(20.0, 300.0, 190.0, 36.0, BLANKET),
			Shapes.rect(20.0, 336.0, 190.0, 10.0, FRAME),
			Shapes.disc(120.0, 318.0, 12.0, CLOCK_FACE),
			Shapes.line(120.0, 318.0, 120.0, 310.0, INK),
			Shapes.line(120.0, 318.0, 126.0, 318.0, INK),
			Shapes.steam(80.0, 96.0, SMOKE, "smoke", -40.0),
			Shapes.line(55.0, 196.0, 55.0, 206.0, FRAME),
			Shapes.rect(44.0, 206.0, 34.0, 60.0, COAT),
			Shapes.line(352.0, 140.0, 352.0, 230.0, FRAME),
			Shapes.disc(352.0, 236.0, 8.0, BRASS),
		],
		"clues": [
			{
				"id": "frost", "technique": "settle", "seconds": 9.0, "target": "", "after": "",
				"title": "A clear patch on the frost", "cue": "The frost on the glass is clearing.",
				"note": "Once the carriage was quiet, a clear patch the size of a palm showed in the frost on the window. Someone had stood close to the glass after the lamp went out.",
				"mark": [Shapes.ring(300.0, 130.0, 18.0, MARK)],
			},
			{
				"id": "smoke", "technique": "watch", "seconds": 6.0, "target": "lamp", "after": "",
				"title": "Smoke leaning to the door", "cue": "The lamp smoke is leaning.",
				"note": "Smoke from the lamp wick leans toward the corridor door. The door was open after the lamp was lit.",
				"mark": [Shapes.line(70.0, 80.0, 30.0, 80.0, MARK), Shapes.line(30.0, 80.0, 42.0, 72.0, MARK), Shapes.line(30.0, 80.0, 42.0, 88.0, MARK)],
			},
			{
				"id": "ticking", "technique": "dim", "seconds": 4.5, "target": "watch", "after": "",
				"title": "A ticking under the blanket", "cue": "A ticking sound is growing clearer.",
				"note": "With your eyes closed, the ticking comes from the bunk, not the shelf. The watch is under the blanket, its hands set to ten past two, though the lamp went out at half past one.",
				"mark": [Shapes.arc(120.0, 318.0, 30.0, -0.8, 0.8, MARK), Shapes.arc(120.0, 318.0, 44.0, -0.8, 0.8, MARK)],
			},
			{
				"id": "wool", "technique": "lean", "seconds": 3.5, "target": "hook", "after": "",
				"title": "Wool on the coat hook", "cue": "Something is caught on the hook.",
				"note": "A grey thread of wool is caught on the coat hook. The porter's uniform is navy, so this coat belongs to a passenger.",
				"mark": [Shapes.poly([Vector2(44.0, 240.0), Vector2(52.0, 250.0), Vector2(46.0, 258.0), Vector2(58.0, 266.0)], MARK)],
			},
			{
				"id": "bell_pull", "technique": "lean", "seconds": 4.0, "target": "bell", "after": "wool",
				"title": "The bell pull", "cue": "The bell pull is answering.",
				"note": "The bell pull is worn smooth at the grip, as if it was rung in a hurry after the lamp went out.",
				"mark": [Shapes.arc(352.0, 236.0, 18.0, PI, TAU, ACCENT)],
			},
		],
		"options": [
			{"id": "watch_jolted", "text": "Jolts from the train stopped the watch, and nobody touched it."},
			{"id": "passenger_hid", "text": "A passenger set the watch forward, hid it under the blanket and left by the corridor door."},
			{"id": "porter_moved", "text": "The porter moved the watch while tidying and left the corridor door open."},
		],
		"question": "The watch says ten past two, but the lamp went out at half past one. What most likely happened?",
		"correct": "passenger_hid",
		"closing": "The wool on the hook, the open corridor door and the watch under the blanket all point one way: a passenger who wanted the hour to look early.",
	}
