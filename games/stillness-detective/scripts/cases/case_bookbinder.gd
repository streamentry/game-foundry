extends RefCounted
## Case 4: The Bookbinder's Bench. A ledger with one leaf missing. Four of the
## five clues carry a 6-second or longer hold or a dim; the stub clue chains on
## the clean cut. Target rings are radius 44.

const Palette = preload("res://scripts/palette.gd")
const Shapes = preload("res://scripts/case_shapes.gd")

const WALL: Color = Palette.WALL_BOOKBINDER
const FLOOR: Color = Color("#9C7A5B")
const BENCH: Color = Color("#6F5239")
const FRAME: Color = Color("#5B4636")
const PRESS: Color = Color("#5B4636")
const GLUE: Color = Color("#C49A5C")
const GLUE_POT: Color = Color("#8E6B3E")
const STEAM: Color = Color("#8A8294")
const PAPER_LIGHT: Color = Color("#F6F1E4")
const KNIFE: Color = Color("#9AA3A8")
const BRASS: Color = Color("#B08D3E")
const LEDGER: Color = Color("#8A6A3E")
const BOOK_RED: Color = Color("#7A3E3E")
const MARK: Color = Color("#3A6145")
const ACCENT: Color = Color("#3D5A80")


func data() -> Dictionary:
	return {
		"id": "bookbinder",
		"order": 4,
		"title": "The Bookbinder's Bench",
		"intro": "A bookbinder's shop before the morning delivery. The buyer's ledger is one leaf short. Five clues are on the bench and the shelves.",
		"wall": WALL,
		"floor": FLOOR,
		"targets": {
			"pot": {"at": Vector2(120.0, 215.0), "r": 44.0},
			"door": {"at": Vector2(335.0, 140.0), "r": 44.0},
			"knives": {"at": Vector2(320.0, 190.0), "r": 44.0},
			"stub": {"at": Vector2(80.0, 120.0), "r": 44.0},
		},
		"shapes": [
			Shapes.rect(0.0, 0.0, 382.0, 300.0, WALL),
			Shapes.rect(0.0, 300.0, 382.0, 100.0, FLOOR),
			Shapes.rect(20.0, 110.0, 120.0, 8.0, BENCH),
			Shapes.rect(30.0, 70.0, 18.0, 40.0, BOOK_RED),
			Shapes.rect(50.0, 76.0, 14.0, 34.0, PRESS),
			Shapes.rect(40.0, 88.0, 60.0, 22.0, LEDGER),
			Shapes.rect(300.0, 40.0, 70.0, 200.0, FRAME),
			Shapes.rect(308.0, 48.0, 54.0, 180.0, WALL),
			Shapes.disc(340.0, 150.0, 6.0, BRASS),
			Shapes.rect(200.0, 170.0, 110.0, 70.0, PRESS),
			Shapes.line(255.0, 150.0, 255.0, 170.0, FRAME, 6.0),
			Shapes.rect(220.0, 160.0, 70.0, 10.0, PAPER_LIGHT),
			Shapes.rect(120.0, 240.0, 240.0, 20.0, BENCH),
			Shapes.rect(130.0, 260.0, 10.0, 50.0, BENCH),
			Shapes.rect(340.0, 260.0, 10.0, 50.0, BENCH),
			Shapes.disc(120.0, 226.0, 26.0, GLUE_POT),
			Shapes.disc(120.0, 214.0, 20.0, GLUE),
			Shapes.steam(120.0, 196.0, STEAM, "glue", 14.0),
			Shapes.rect(300.0, 200.0, 50.0, 8.0, BENCH),
			Shapes.line(308.0, 200.0, 308.0, 176.0, KNIFE, 4.0),
			Shapes.line(322.0, 200.0, 322.0, 172.0, KNIFE, 4.0),
			Shapes.line(336.0, 200.0, 336.0, 180.0, KNIFE, 4.0),
		],
		"clues": [
			{
				"id": "leaf_ghost", "technique": "settle", "seconds": 9.0, "target": "", "after": "",
				"title": "The ghost of a leaf", "cue": "Dust is settling on the bench.",
				"note": "Once the shop was quiet, dust settled in a clean rectangle on the bench, the size of a ledger leaf that had lain there overnight.",
				"mark": [Shapes.rect(184.0, 254.0, 60.0, 30.0, MARK, false, 3.0)],
			},
			{
				"id": "glue", "technique": "watch", "seconds": 6.0, "target": "pot", "after": "",
				"title": "Fresh glue", "cue": "Steam is bending toward the press.",
				"note": "Steam from the glue pot bends toward the press, where a sheet was laid face down. The glue was warm that night, not left from the day before.",
				"mark": [Shapes.arc(120.0, 214.0, 30.0, -2.4, -0.7, MARK)],
			},
			{
				"id": "door_bell", "technique": "dim", "seconds": 5.0, "target": "door", "after": "",
				"title": "Someone came in after closing", "cue": "A faint bell is ringing somewhere.",
				"note": "With your eyes closed near the shop door, a faint bell rings once. The shop was locked at dusk, so someone came in with a key.",
				"mark": [Shapes.arc(335.0, 140.0, 22.0, -0.8, 0.8, MARK), Shapes.arc(335.0, 140.0, 34.0, -0.8, 0.8, MARK)],
			},
			{
				"id": "cut", "technique": "lean", "seconds": 3.5, "target": "knives", "after": "",
				"title": "A clean cut", "cue": "Something is curled on the rack.",
				"note": "A curl of paper lies on the knife rack. The edge is straight and sharp. It is a cut, not a tear from the clamp.",
				"mark": [Shapes.poly([Vector2(296.0, 176.0), Vector2(304.0, 166.0), Vector2(314.0, 170.0), Vector2(322.0, 160.0)], ACCENT)],
			},
			{
				"id": "stub_name", "technique": "lean", "seconds": 4.0, "target": "stub", "after": "cut",
				"title": "A name on the stub", "cue": "The ledger stub is giving something up.",
				"note": "The ledger stub has half a buyer's name, smudged with glue. The missing leaf must have carried the rest of it.",
				"mark": [Shapes.rect(60.0, 84.0, 40.0, 10.0, ACCENT, false, 3.0)],
			},
		],
		"options": [
			{"id": "clamp_tore", "text": "The clamp tore the page loose when the press was closed."},
			{"id": "cut_note", "text": "Someone cut the page out to remove a glue-stuck note that named a buyer."},
			{"id": "never_printed", "text": "The page was never printed, and the gap is part of the design."},
		],
		"question": "One leaf is missing from the buyer's ledger, and the glue pot was warm that night. Why is the page gone?",
		"correct": "cut_note",
		"closing": "The clean cut, the warm glue and the half name on the stub point to a leaf removed on purpose.",
	}
