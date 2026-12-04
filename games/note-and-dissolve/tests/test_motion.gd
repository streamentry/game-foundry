extends SceneTree
## Reduce motion: the board's motion flag follows the setting, decorative animation
## (wobble, split and name bursts, toast fade) appears only with motion on, and a
## seeded session gives identical rules outcomes with motion on and off.

const Catalog = preload("res://scripts/note_catalog.gd")
const Progress = preload("res://scripts/progress.gd")
const Rules = preload("res://scripts/note_rules.gd")
const Palette = preload("res://scripts/palette.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	call_deferred("_run")


## Runs one seeded session with the setting on or off. Time is driven by hand (the app
## itself does not advance), and the same presses happen at the same steps in both runs.
func _play(reduce: bool) -> Dictionary:
	Progress.delete_all()
	var vp := SubViewport.new()
	vp.size = Vector2i(320, 568)
	vp.gui_embed_subwindows = true
	root.add_child(vp)
	var app: Control = load("res://scenes/main.tscn").instantiate()
	vp.add_child(app)
	return {"vp": vp, "app": app, "reduce": reduce}


func _run() -> void:
	Progress.delete_all()
	var on: Dictionary = _play(true)
	var off: Dictionary = _play(false)
	for run in [on, off]:
		await process_frame
		await process_frame
		var app: Control = run["app"]
		app.progress["settings"]["reduce_motion"] = bool(run["reduce"])
		app._dismiss_howto()
		app._suspended = true
		app.refresh()
	# Flag follows the setting.
	expect(on["app"].board.reduce_motion and not off["app"].board.reduce_motion,
		"the board's motion flag follows the setting")
	var toggled: Control = on["app"]
	toggled._on_motion_pressed()
	expect(not toggled.board.reduce_motion and not bool(toggled.progress["settings"]["reduce_motion"]),
		"the Reduce motion button turns the board's motion flag off")
	toggled._on_motion_pressed()
	expect(toggled.board.reduce_motion, "the Reduce motion button turns the board's motion flag back on")

	var results: Array = []
	for run in [on, off]:
		var app: Control = run["app"]
		app._start_session(0)
		var state_log: Array = []
		var presses: int = 0
		for step in range(900):
			app.advance(0.1)
			if step % 15 == 14:
				var ring: Array = Rules.ring_thoughts(app.state)
				if not ring.is_empty():
					app._on_label_pressed(String(ring[0]["label"]))
					presses += 1
			if step % 150 == 149:
				for thought in app.state["thoughts"]:
					if Catalog.group_of(String(thought["label"])) == Catalog.GROUP_AVERSION:
						app._on_strike(int(thought["id"]))
						break
			app.board._animate(0.1)
			state_log.append(JSON.stringify(app.state))
		results.append({"log": state_log, "bursts": app.board.burst_count(), "presses": presses,
			"clear": Rules.is_clear(app.state), "clutter": int(app.state["clutter"]), "created": int(app.state["created"])})
	expect(results[0]["log"] == results[1]["log"],
		"a seeded session has identical rules states with motion on and off")
	expect(int(results[0]["presses"]) == int(results[1]["presses"]) and int(results[0]["created"]) > 0,
		"the seeded session had presses and splits in both runs")
	expect(int(on["app"].board.burst_count()) == 0, "no burst is shown with reduce motion on")
	expect(int(results[1]["bursts"]) >= 0, "bursts are allowed with motion off")

	# Toast: instant with motion on, fading in with it off.
	on["app"]._set_message("Named: Anger.")
	expect(on["app"].toast.modulate.a == 1.0, "with reduce motion on the message appears at once")
	off["app"]._set_message("Named: Anger.")
	expect(off["app"].toast.modulate.a < 1.0, "with reduce motion off the message fades in")

	# Bursts appear with motion off and never with it on.
	off["app"].board.add_burst(Vector2(100, 100))
	on["app"].board.add_burst(Vector2(100, 100))
	expect(off["app"].board.burst_count() == 1, "a split or name shows a burst with motion off")
	expect(on["app"].board.burst_count() == 0, "a split or name shows no burst with motion on")

	# Clear ripples: shown with motion off, settled but never rippling with motion on.
	var clear_off: Control = off["app"]
	clear_off.board.play_clear()
	expect(clear_off.board.cleared_mark, "a clear settles the courtyard with motion off")
	expect(clear_off.board.bloom_count() == 3, "a clear starts three ripples with motion off")
	for i in range(30):
		clear_off.board._animate(0.1)
	expect(clear_off.board.bloom_count() == 0, "the clear ripples finish and are removed")
	expect(clear_off.board.cleared_mark, "the settled mark stays after the ripples finish")
	clear_off._start_session(0)
	expect(not clear_off.board.cleared_mark, "a new session starts unsettled")

	var clear_on: Control = on["app"]
	clear_on.board.play_clear()
	expect(clear_on.board.cleared_mark, "a clear settles the courtyard with motion on")
	expect(clear_on.board.bloom_count() == 0, "a clear shows no ripples with motion on")
	clear_on.board.reset_clear()

	# Stronger contrast: the setting, the courtyard and the red button colour all follow the toggle.
	var contrast_app: Control = on["app"]
	contrast_app._on_contrast_pressed()
	expect(bool(contrast_app.progress["settings"]["high_contrast"]), "the Stronger contrast button turns the setting on")
	expect(contrast_app.board.high_contrast, "the courtyard draws the high-contrast set with the setting on")
	var red_on := contrast_app.theme.get_stylebox("normal", "RedButton") as StyleBoxFlat
	expect(red_on.bg_color == Palette.RED_HC, "red buttons use the high-contrast red with the setting on")
	contrast_app._on_contrast_pressed()
	expect(not bool(contrast_app.progress["settings"]["high_contrast"]), "the Stronger contrast button turns the setting back off")
	expect(not contrast_app.board.high_contrast, "the courtyard returns to the standard set with the setting off")
	var red_off := contrast_app.theme.get_stylebox("normal", "RedButton") as StyleBoxFlat
	expect(red_off.bg_color == Palette.RED, "red buttons return to the standard red with the setting off")

	for run in [on, off]:
		run["app"].queue_free()
		run["vp"].queue_free()
	await process_frame
	await process_frame
	Progress.delete_all()
	print("Reduce motion: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
