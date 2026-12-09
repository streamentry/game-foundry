extends RefCounted
## Case 1: The Teahouse Window. The first room, kept from the prototype with the
## same clues and timings. Original text and shapes. Radius 70 is the easy ring.

const Palette = preload("res://scripts/palette.gd")
const Shapes = preload("res://scripts/case_shapes.gd")

const WALL: Color = Palette.WALL_TEAHOUSE
const FLOOR: Color = Color("#C9A47A")
const BOARD: Color = Color("#B08C62")
const GLASS: Color = Color("#CFE0E3")
const FRAME: Color = Color("#6B5A4A")
const CLOCK_FACE: Color = Color("#FAF6EE")
const INK: Color = Color("#2B2A33")
const KETTLE: Color = Color("#4A4152")
const STEAM: Color = Color("#8A8294")
const CUSHION: Color = Color("#4E5D7A")
const BRASS: Color = Color("#B08D3E")
const ACCENT: Color = Color("#3D5A80")
const MARK: Color = Color("#3A6145")


func data() -> Dictionary:
	var shapes: Array = [
		Shapes.rect(0.0, 0.0, 382.0, 300.0, WALL),
		Shapes.rect(0.0, 300.0, 382.0, 100.0, FLOOR),
	]
	for y in range(300, 400, 26):
		shapes.append(Shapes.line(0.0, float(y), 382.0, float(y), BOARD, 2.0))
	shapes.append_array([
		Shapes.rect(250.0, 190.0, 100.0, 100.0, FRAME),
		Shapes.rect(256.0, 196.0, 88.0, 88.0, GLASS),
		Shapes.line(300.0, 196.0, 300.0, 284.0, FRAME),
		Shapes.line(256.0, 240.0, 344.0, 240.0, FRAME),
		Shapes.rect(324.0, 234.0, 12.0, 12.0, BRASS),
		Shapes.disc(300.0, 110.0, 40.0, FRAME),
		Shapes.disc(300.0, 110.0, 34.0, CLOCK_FACE),
		Shapes.line(300.0, 110.0, 300.0, 88.0, INK),
		Shapes.line(300.0, 110.0, 314.0, 110.0, INK),
		Shapes.arc(110.0, 312.0, 14.0, PI, TAU, KETTLE, 4.0),
		Shapes.disc(110.0, 330.0, 26.0, KETTLE),
		Shapes.line(132.0, 322.0, 148.0, 308.0, KETTLE, 6.0),
		Shapes.steam(110.0, 300.0, STEAM, "draft", 36.0),
		Shapes.rect(240.0, 332.0, 130.0, 12.0, FRAME),
		Shapes.rect(246.0, 344.0, 10.0, 40.0, FRAME),
		Shapes.rect(356.0, 344.0, 10.0, 40.0, FRAME),
		Shapes.rect(270.0, 320.0, 60.0, 12.0, CLOCK_FACE),
		Shapes.disc(270.0, 326.0, 6.0, CLOCK_FACE),
		Shapes.disc(330.0, 326.0, 6.0, CLOCK_FACE),
		Shapes.rect(150.0, 352.0, 80.0, 22.0, CUSHION),
	])
	return {
		"id": "teahouse",
		"order": 1,
		"title": "The Teahouse Window",
		"intro": "A quiet dawn teahouse. Something happened here last night. Five clues are in the room.",
		"wall": WALL,
		"floor": FLOOR,
		"targets": {
			"clock": {"at": Vector2(300.0, 110.0), "r": 70.0},
			"steam": {"at": Vector2(110.0, 270.0), "r": 70.0},
			"latch": {"at": Vector2(330.0, 240.0), "r": 70.0},
			"scroll": {"at": Vector2(300.0, 326.0), "r": 70.0},
		},
		"shapes": shapes,
		"clues": [
			{
				"id": "floor_ring", "technique": "settle", "seconds": 8.0, "target": "", "after": "",
				"title": "Ring on the boards", "cue": "The dust is settling on the boards.",
				"note": "Once the dust settled, a clean ring showed on the boards where a cushion had stood. It was dragged toward the window after the house was shut.",
				"mark": [Shapes.ring(190.0, 390.0, 20.0, MARK)],
			},
			{
				"id": "ticking", "technique": "dim", "seconds": 4.0, "target": "clock", "after": "",
				"title": "The clock was moved", "cue": "The ticking is getting clearer.",
				"note": "Close to the clock the ticking is louder than it should be. Its hands were set forty minutes early, and nobody on staff admits to it.",
				"mark": [Shapes.arc(300.0, 110.0, 48.0, -0.7, 0.7, MARK), Shapes.arc(300.0, 110.0, 62.0, -0.7, 0.7, MARK)],
			},
			{
				"id": "draft", "technique": "watch", "seconds": 5.0, "target": "steam", "after": "",
				"title": "Draft from the window", "cue": "The steam is bending.",
				"note": "The steam leans toward the back wall. Air is moving through the room, so the window was open at some point during the night.",
				"mark": [
					Shapes.line(230.0, 240.0, 196.0, 252.0, MARK),
					Shapes.line(196.0, 252.0, 206.0, 244.0, MARK),
					Shapes.line(196.0, 252.0, 204.0, 260.0, MARK),
				],
			},
			{
				"id": "latch_thread", "technique": "lean", "seconds": 3.0, "target": "latch", "after": "",
				"title": "Blue thread on the latch", "cue": "Something is caught on the latch.",
				"note": "A fine blue thread is caught in the notch of the latch. The house linen is cream, so this came from somewhere else.",
				"mark": [Shapes.poly([Vector2(334.0, 248.0), Vector2(342.0, 254.0), Vector2(338.0, 262.0), Vector2(350.0, 270.0), Vector2(356.0, 282.0)], ACCENT)],
			},
			{
				"id": "ledger", "technique": "lean", "seconds": 3.0, "target": "scroll", "after": "",
				"title": "Line in the ledger", "cue": "The page under your finger is giving something up.",
				"note": "The tea master's ledger reads: 'Cushion by the window asked for twice. Guest left before the bell.'",
				"mark": [Shapes.rect(262.0, 298.0, 76.0, 22.0, MARK, false, 3.0)],
			},
		],
		"options": [
			{"id": "latched_inside", "text": "The guest latched it from inside and then left through the door."},
			{"id": "blue_thread", "text": "A blue thread was looped through the gap and pulled the latch shut from outside."},
			{"id": "steam_warped", "text": "The steam warped the frame and the latch dropped by itself."},
		],
		"question": "The window was found latched from the inside. What most likely happened?",
		"correct": "blue_thread",
		"closing": "The blue thread on the latch explains the window. The latch was pulled shut from outside, and the guest left before the bell.",
	}
