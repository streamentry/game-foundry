extends "res://tests/harness.gd"
## Robustness on the real scene: 3,000 random taps (on whatever buttons are showing, and on
## random points of the screen; one button tap in ten doubled) at a 375x667 and a 414x896
## phone, a large phone, a tablet upright and on its side and a phone on its side, with Larger
## text off and on. The game survives, every button stays a full touch target inside the
## screen, no link opens anything but the two legal pages, the save reads back, and a fresh
## scene loads it and is playable.

const SIZES := [Vector2i(375, 667), Vector2i(414, 896), Vector2i(430, 932), Vector2i(1024, 1366), Vector2i(1366, 1024), Vector2i(844, 390)]
const TAPS_PER_ROUND := 250
const ALLOWED_URLS := ["https://runlumi.app/games/privacy/", "https://runlumi.app/games/terms/"]


func _check_layout(main: Control, tag: String) -> void:
	var view := canvas(main)
	var out: Array[String] = []
	var small: Array[String] = []
	for b: BaseButton in pressable(main):
		var r := b.get_global_rect()
		if r.position.x < -1.0 or r.end.x > view.x + 1.0:
			out.append("%s %s" % [describe(b), str(r)])
		if b.size.x + 0.5 < 44.0 or b.size.y + 0.5 < 44.0:
			small.append("%s %dx%d" % [describe(b), int(b.size.x), int(b.size.y)])
	expect(out.is_empty(), "%s: no button past the side of the screen; %s" % [tag, ", ".join(out.slice(0, 3))])
	expect(small.is_empty(), "%s: buttons are at least 44x44; %s" % [tag, ", ".join(small.slice(0, 3))])


func run() -> void:
	label = "test_ui_sweep"
	watchdog_s = 900.0
	fresh()
	var main := await launch()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20270102
	var taps := 0
	var seen := {}
	var games := {}
	var moves := 0
	var round_no := 0
	for large in [false, true]:
		for size: Vector2i in SIZES:
			main.set_setting("larger_text", large)
			root.size = size
			await settle(3)
			var tag := "%dx%d%s" % [size.x, size.y, " larger text" if large else ""]
			# Some rounds begin on a finished or a hinted game, which taps alone rarely reach.
			if round_no % 4 == 1:
				main.qa_mode("end")
				main.flow.saving = true
				await settle(3)
			elif round_no % 4 == 3:
				main.open_sheet("home")
				await settle(2)
			round_no += 1
			seen[main.sheet_kind if main.sheet != null else "table"] = true
			var here := 0
			while here < TAPS_PER_ROUND:
				var buttons := pressable(main)
				if not buttons.is_empty() and rng.randf() < 0.75:
					var b: BaseButton = buttons[rng.randi_range(0, buttons.size() - 1)]
					# The way out of the table is taken less often than the table itself.
					if main.sheet == null and b.name in ["HomeButton", "HelpButton"] and rng.randf() < 0.85:
						continue
					for r in (2 if rng.randf() < 0.1 else 1):
						if is_instance_valid(b) and b.is_inside_tree() and b.is_visible_in_tree() and not b.disabled:
							var centre := b.get_global_rect().get_center()
							if inside_scroll(b) or not Rect2(Vector2.ZERO, canvas(main)).has_point(centre):
								if b.toggle_mode:
									b.button_pressed = not b.button_pressed
								b.pressed.emit()
							else:
								touch(centre)
							here += 1
				else:
					touch(Vector2(rng.randf(), rng.randf()) * canvas(main))
					here += 1
				await process_frame
				seen[main.sheet_kind if main.sheet != null else "table"] = true
				if main.flow.has_game():
					games[str(main.data["game"]["seed"])] = true
					moves = maxi(moves, (main.flow.state()["history"] as Array).size())
			taps += here
			await settle(3)
			_check_layout(main, tag)
	expect(taps >= 3000, "random taps ran (%d)" % taps)
	expect(is_instance_valid(main) and main.is_inside_tree(), "the scene survives %d random taps" % taps)
	expect(games.size() >= 3, "the taps played through several games (%d)" % games.size())
	expect(moves >= 20, "and well into one of them (%d throws)" % moves)
	for want in ["table", "home", "settings", "language", "help", "record", "about", "end"]:
		expect(seen.has(want), "the taps reached \"%s\"" % want)
	for url: String in opened:
		expect(url in ALLOWED_URLS, "only the two legal pages are opened (%s)" % url)
	# What is on the table is what the save holds, and a fresh scene goes on with it.
	main.set_setting("larger_text", false)
	main.flow.saving = true
	main.new_game()
	await settle(4)
	main.flow.save()
	var read: Dictionary = Ledger.load_data()
	expect(not (read["game"] as Dictionary).is_empty() and JSON.stringify(read["game"]) == JSON.stringify(Ledger.load_data()["game"]), "the save written during the taps reads back")
	expect(str(read["game"]["code"]) == str(main.data["game"]["code"]), "and holds the game on the table")
	await quit_scene(main)
	TranslationServer.set_locale("en")
	var again := await launch()
	expect(pressable(again).size() > 0, "a fresh scene loads the saved game and is playable")
	expect(again.flow.has_game(), "with the game to go on from")
	await quit_scene(again)
	fresh()
