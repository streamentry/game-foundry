extends RefCounted
## Case 5: The Lakeside Boathouse. The hardest room: the longest holds (9.5 s
## settle), radius 44 targets and two chained clues. Longest Standard hold is
## 9.5 s, still inside the 10 s ceiling.

const Palette = preload("res://scripts/palette.gd")
const Shapes = preload("res://scripts/case_shapes.gd")

const WALL: Color = Palette.WALL_BOATHOUSE
const WATER: Color = Color("#8FB3BD")
const WATER_DARK: Color = Color("#6E97A3")
const HULL: Color = Color("#6B4E3D")
const FRAME: Color = Color("#5B4636")
const ROPE: Color = Color("#B8A37A")
const LANTERN: Color = Color("#FFE2A0")
const FLAME: Color = Color("#F2B873")
const KNIFE: Color = Color("#9AA3A8")
const OIL: Color = Color("#C9A95A")
## The oil-drop clue mark: a darker ochre so it reads at 3:1 or more on the wall.
const OIL_MARK: Color = Color("#6E5418")
const MARK: Color = Color("#3A6145")
const ACCENT: Color = Color("#3D5A80")


func data() -> Dictionary:
	var shapes: Array = [
		Shapes.rect(0.0, 0.0, 382.0, 190.0, WALL),
		Shapes.rect(0.0, 190.0, 382.0, 210.0, WATER),
		Shapes.rect(0.0, 0.0, 382.0, 20.0, FRAME),
	]
	for y in range(230, 400, 30):
		shapes.append(Shapes.line(0.0, float(y), 382.0, float(y), WATER_DARK, 2.0))
	shapes.append_array([
		Shapes.line(300.0, 40.0, 300.0, 110.0, FRAME),
		Shapes.rect(286.0, 110.0, 28.0, 36.0, LANTERN),
		Shapes.steam(300.0, 108.0, FLAME, "lantern_lean", 30.0),
		Shapes.rect(54.0, 120.0, 14.0, 130.0, FRAME),
		Shapes.rect(300.0, 180.0, 60.0, 8.0, FRAME),
		Shapes.rect(324.0, 170.0, 10.0, 10.0, KNIFE),
		Shapes.rect(120.0, 300.0, 140.0, 26.0, HULL),
		Shapes.line(61.0, 130.0, 120.0, 305.0, ROPE),
		Shapes.disc(90.0, 220.0, 3.0, OIL),
	])
	return {
		"id": "boathouse",
		"order": 5,
		"title": "The Lakeside Boathouse",
		"intro": "A boathouse on a quiet morning lake. A boat was found drifting at dawn, its mooring post whole. Five clues are in the boathouse.",
		"wall": WALL,
		"floor": WATER,
		"targets": {
			"lantern": {"at": Vector2(300.0, 128.0), "r": 44.0},
			"post": {"at": Vector2(61.0, 150.0), "r": 44.0},
			"rack": {"at": Vector2(330.0, 190.0), "r": 44.0},
			"cut": {"at": Vector2(90.0, 220.0), "r": 44.0},
		},
		"shapes": shapes,
		"clues": [
			{
				"id": "no_ripples", "technique": "settle", "seconds": 9.5, "target": "", "after": "",
				"title": "No ripples on the water", "cue": "The water outside is settling.",
				"note": "Once the boathouse was quiet, the lake beyond the doors showed no ripple lines. The boat did not drift on a breeze.",
				"mark": [Shapes.line(200.0, 250.0, 260.0, 250.0, MARK), Shapes.line(200.0, 262.0, 260.0, 262.0, MARK)],
			},
			{
				"id": "lantern_lean", "technique": "watch", "seconds": 6.0, "target": "lantern", "after": "",
				"title": "The lantern leans to the slip", "cue": "The lantern flame is leaning.",
				"note": "The lantern flame leans toward the open slip. Someone went out to the water after the lantern was lit.",
				"mark": [Shapes.line(330.0, 120.0, 362.0, 112.0, MARK), Shapes.line(362.0, 112.0, 354.0, 104.0, MARK), Shapes.line(362.0, 112.0, 354.0, 120.0, MARK)],
			},
			{
				"id": "snap", "technique": "dim", "seconds": 5.5, "target": "post", "after": "",
				"title": "A single short snap", "cue": "A sound is growing clearer by the post.",
				"note": "With your eyes closed by the mooring post, there is one short snap, like a blade through a line. The painter was cut, not worn.",
				"mark": [Shapes.arc(61.0, 150.0, 26.0, -0.8, 0.8, MARK), Shapes.arc(61.0, 150.0, 38.0, -0.8, 0.8, MARK)],
			},
			{
				"id": "empty_hook", "technique": "lean", "seconds": 3.5, "target": "rack", "after": "",
				"title": "An empty hook with fresh oil", "cue": "Something is on the rack.",
				"note": "A small knife is missing from the rack. Its hook has fresh oil on it, so the knife was used recently.",
				"mark": [Shapes.disc(329.0, 174.0, 5.0, OIL_MARK)],
			},
			{
				"id": "clean_cut", "technique": "lean", "seconds": 4.5, "target": "cut", "after": "empty_hook",
				"title": "A clean cut on the painter", "cue": "The rope end is giving something up.",
				"note": "The painter's end is smooth, oiled and straight, matching the knife. The rope was not worn through; it was cut.",
				"mark": [Shapes.poly([Vector2(82.0, 214.0), Vector2(90.0, 220.0), Vector2(98.0, 214.0)], ACCENT)],
			},
		],
		"options": [
			{"id": "wind_pulled", "text": "A morning breeze pulled the painter off the post."},
			{"id": "knife_cut", "text": "Someone cut the painter with a knife and pushed the boat off before dawn."},
			{"id": "rope_wore", "text": "The painter wore through on the rough edge of the post."},
		],
		"question": "The boat was found drifting at dawn, its mooring post whole and the lake smooth. How did it come loose?",
		"correct": "knife_cut",
		"closing": "No ripples on the water, one snap by the post and a missing knife all point to a cut painter. The boat was pushed off on purpose.",
	}
