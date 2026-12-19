## Collection seals: pure checks of the step rules, then the real scene: the seal line on the win card and the Menu row.
extends SceneTree

const Display = preload("res://scripts/kit/display.gd")
const M = preload("res://scripts/milestones.gd")
const P = preload("res://scripts/palette.gd")

const SAVE := "user://playtest_v1.json"
const MAIN := "res://scenes/main.tscn"

var failures := 0
var checks := 0


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(what)
		print("FAIL: " + what)


func settle(frames: int = 4) -> void:
	for i in range(frames):
		await process_frame


func clear_save() -> void:
	for p in [SAVE, SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


## Marks figure `i` as made by placing each tray piece on its own hidden slot of the same type.
func mark_made(scene, i: int) -> void:
	var fig: Dictionary = scene.figures[i]
	var used := {}
	var pieces: Array = []
	for k in range(7):
		var st := {"rot": 0, "flip": false, "slot": -1, "at": null, "fit": null}
		for j in range(fig["pieces"].size()):
			if not used.has(j) and fig["pieces"][j]["type"] == P.TRAY[k]:
				used[j] = true
				st["slot"] = j
				break
		pieces.append(st)
	scene.progress[str(fig["id"])] = {"pieces": pieces, "help": false}


func pure_checks() -> void:
	var earned_cases := {
		0: [], 1: [1], 9: [1], 10: [1, 10], 11: [1, 10], 24: [1, 10],
		25: [1, 10, 25], 49: [1, 10, 25], 50: [1, 10, 25, 50], 98: [1, 10, 25, 50], 99: [1, 10, 25, 50, 99],
	}
	for n in earned_cases:
		check(M.earned(n) == earned_cases[n], "earned(%d) is %s" % [n, str(earned_cases[n])])
	var seal_cases := [[0, 1, 1], [0, 9, 1], [0, 10, 10], [9, 10, 10], [10, 11, 0], [10, 25, 25],
		[24, 25, 25], [49, 50, 50], [98, 99, 99], [0, 99, 99], [5, 5, 0], [0, 0, 0]]
	for c in seal_cases:
		check(M.new_seal(c[0], c[1]) == c[2], "new_seal(%d, %d) is %d" % [c[0], c[1], c[2]])
	var next_cases := {0: 1, 1: 10, 9: 10, 10: 25, 11: 25, 24: 25, 25: 50, 49: 50, 50: 99, 98: 99, 99: 0}
	for n in next_cases:
		check(M.next_step(n) == next_cases[n], "next_step(%d) is %d" % [n, next_cases[n]])


func run() -> void:
	pure_checks()
	clear_save()
	Display.clear_saved()
	var scene = load(MAIN).instantiate()
	root.add_child(scene)
	await settle(4)
	scene.set_reduced_motion(true)
	await settle(2)

	check(scene.sheets.seal_row.visible == false, "no seal row on a fresh game")
	check(scene.sheets.seal_label.text == "No seals yet. The first comes with your first figure.", "fresh menu says no seals yet")

	for i in range(9):
		mark_made(scene, i)
	scene.goto_figure(9)
	check(scene.made_count() == 9, "nine figures are made before the last one")
	scene.qa_play_moves(7)
	check(scene.is_done(), "the tenth figure is finished by the drops")
	check(scene.made_count() == 10, "ten figures are made after the finish")
	check(scene.win_card.visible, "the win card shows on the finished figure")
	check(scene.win_sub.text.contains("Seal earned: Ten figures."), "win card names the seal earned: '%s'" % scene.win_sub.text)

	scene.sheets.open_menu()
	await settle(2)
	check(scene.sheets.seal_label.text == "10 figures made. Next seal at 25.", "menu says 10 made, next at 25: '%s'" % scene.sheets.seal_label.text)
	check(scene.sheets.seal_row.visible, "the seal row shows once a seal is earned")
	var shown := 0
	for s in scene.sheets.seal_marks:
		if scene.sheets.seal_marks[s].visible:
			shown += 1
	check(shown == 2, "two seals are drawn (first and ten): %d" % shown)
	scene.sheets.close()

	scene.queue_free()
	await settle(2)
	clear_save()
	Display.clear_saved()
	print("MILESTONES checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
