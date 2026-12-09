extends RefCounted
## Case 3: The Attic Bell. A temple attic where the dawn bell stayed silent.
## Holds run to 6 seconds and the rings are radius 44. The last clue chains on
## the cotton fibre found on the rope.

const Palette = preload("res://scripts/palette.gd")
const Shapes = preload("res://scripts/case_shapes.gd")

const WALL: Color = Palette.WALL_ATTIC
const FLOOR: Color = Color("#7F6A55")
const BEAM: Color = Color("#5A4636")
const BRONZE: Color = Color("#A9803F")
const BRONZE_DARK: Color = Color("#7A5A2A")
const CANDLE: Color = Color("#F3E7C9")
const FLAME: Color = Color("#F2B873")
const ROPE: Color = Color("#8C7A5F")
const CLOTH: Color = Color("#DCD2BF")
const DUST: Color = Color("#C8B89A")
const GLASS_DIM: Color = Color("#9FB1B5")
const MARK: Color = Color("#3A6145")
const ACCENT: Color = Color("#3D5A80")


func data() -> Dictionary:
	return {
		"id": "attic",
		"order": 3,
		"title": "The Attic Bell",
		"intro": "A temple attic. The dawn bell did not ring, though its rope is whole and the window is shut. Five clues are above the stairs.",
		"wall": WALL,
		"floor": FLOOR,
		"targets": {
			"bell": {"at": Vector2(190.0, 150.0), "r": 44.0},
			"wedge": {"at": Vector2(200.0, 186.0), "r": 44.0},
			"rope": {"at": Vector2(214.0, 240.0), "r": 44.0},
			"candle": {"at": Vector2(338.0, 205.0), "r": 44.0},
		},
		"shapes": [
			Shapes.rect(0.0, 0.0, 382.0, 300.0, WALL),
			Shapes.rect(0.0, 300.0, 382.0, 100.0, FLOOR),
			Shapes.rect(0.0, 40.0, 382.0, 14.0, BEAM),
			Shapes.rect(60.0, 54.0, 12.0, 246.0, BEAM),
			Shapes.rect(20.0, 70.0, 70.0, 90.0, BEAM),
			Shapes.rect(26.0, 76.0, 58.0, 78.0, GLASS_DIM),
			Shapes.rect(150.0, 112.0, 80.0, 10.0, BEAM),
			Shapes.rect(150.0, 122.0, 6.0, 178.0, BEAM),
			Shapes.rect(224.0, 122.0, 6.0, 178.0, BEAM),
			Shapes.disc(190.0, 150.0, 30.0, BRONZE),
			Shapes.rect(176.0, 176.0, 28.0, 8.0, BRONZE_DARK),
			Shapes.disc(190.0, 186.0, 6.0, BRONZE_DARK),
			Shapes.line(214.0, 160.0, 214.0, 300.0, ROPE),
			Shapes.rect(190.0, 176.0, 20.0, 10.0, CLOTH),
			Shapes.rect(20.0, 260.0, 60.0, 40.0, BEAM),
			Shapes.line(34.0, 300.0, 34.0, 260.0, BEAM),
			Shapes.line(66.0, 300.0, 66.0, 260.0, BEAM),
			Shapes.rect(320.0, 230.0, 36.0, 30.0, BEAM),
			Shapes.rect(332.0, 200.0, 12.0, 30.0, CANDLE),
			Shapes.steam(338.0, 198.0, FLAME, "flame", -40.0),
			Shapes.line(0.0, 330.0, 382.0, 330.0, DUST, 2.0),
		],
		"clues": [
			{
				"id": "dust_square", "technique": "settle", "seconds": 9.0, "target": "", "after": "",
				"title": "A clean square in the dust", "cue": "Dust is settling by the bell frame.",
				"note": "Once the attic was quiet, dust settled in a clean square beside the bell frame. It is the outline of a folded cloth that was taken away.",
				"mark": [Shapes.rect(184.0, 262.0, 40.0, 40.0, MARK, false, 3.0)],
			},
			{
				"id": "hum", "technique": "dim", "seconds": 5.0, "target": "bell", "after": "",
				"title": "A bell that does not swing", "cue": "The bell is humming, though it does not move.",
				"note": "With your eyes closed beside the bell there is no swing and no note. Only a faint hum in the bronze, as if something holds the clapper.",
				"mark": [Shapes.arc(190.0, 150.0, 48.0, -0.8, 0.8, MARK), Shapes.arc(190.0, 150.0, 60.0, -0.8, 0.8, MARK)],
			},
			{
				"id": "flame", "technique": "watch", "seconds": 6.0, "target": "candle", "after": "",
				"title": "Candle leaning to the hatch", "cue": "The candle flame is leaning.",
				"note": "The candle flame leans toward the ladder hatch. Someone went down the ladder in a hurry, and the draft keeps moving that way.",
				"mark": [Shapes.line(60.0, 280.0, 90.0, 280.0, MARK), Shapes.line(90.0, 280.0, 80.0, 272.0, MARK), Shapes.line(90.0, 280.0, 80.0, 288.0, MARK)],
			},
			{
				"id": "fibre", "technique": "lean", "seconds": 3.5, "target": "rope", "after": "",
				"title": "Cotton fibre on the rope", "cue": "Something is caught on the rope.",
				"note": "A pale fibre of cotton cloth is caught on the bell rope. Temple rope is hemp, so the fibre came from somewhere else.",
				"mark": [Shapes.poly([Vector2(212.0, 236.0), Vector2(220.0, 242.0), Vector2(214.0, 250.0), Vector2(226.0, 256.0)], ACCENT)],
			},
			{
				"id": "wedge", "technique": "lean", "seconds": 4.0, "target": "wedge", "after": "fibre",
				"title": "A folded cloth at the clapper", "cue": "The clapper is holding something.",
				"note": "The clapper is pinned with a folded cloth, the same cotton as the fibre. The bell could not strike while it was pinned.",
				"mark": [Shapes.rect(190.0, 176.0, 20.0, 10.0, ACCENT, false, 3.0)],
			},
		],
		"options": [
			{"id": "rope_rotted", "text": "The bell rope rotted and snapped in the night."},
			{"id": "cloth_wedged", "text": "Someone pinned the clapper with a folded cloth so the bell could not strike, then went down the ladder."},
			{"id": "wind_held", "text": "The wind was too strong, so the monks held the bell silent."},
		],
		"question": "The rope is whole, the window is shut and the air is quiet, yet the bell did not ring at dawn. What most likely happened?",
		"correct": "cloth_wedged",
		"closing": "The folded cloth, the cotton fibre on the rope and the candle leaning to the hatch all point to one person on the ladder before dawn.",
	}
