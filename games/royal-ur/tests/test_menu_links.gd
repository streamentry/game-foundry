extends "res://tests/harness.gd"
## The legal links and what the game says about itself: the privacy policy and the terms are
## two taps from the play screen (Home, Settings), each a full touch target, each opening
## exactly the runlumi.app page; there is one Privacy policy button, not two; the settings do
## what they say; and no string claims what the game cannot keep.

const PRIVACY := "https://runlumi.app/games/privacy/"
const TERMS := "https://runlumi.app/games/terms/"


func run() -> void:
	label = "test_menu_links"
	fresh()
	var main := await launch(Vector2i(375, 667))
	await tap(main.screen.home_btn)
	expect(main.sheet_kind == "home", "one tap: Home")
	await tap(main.sheet.body.find_child("SettingsButton", true, false))
	expect(main.sheet_kind == "settings", "two taps: Settings")
	await settle(6)
	var privacy := main.sheet.body.find_child("PrivacyButton", true, false) as Button
	var terms := main.sheet.body.find_child("TermsButton", true, false) as Button
	for pair: Array in [[privacy, PRIVACY, "Privacy policy"], [terms, TERMS, "Terms of Service"]]:
		var b: Button = pair[0]
		expect(b != null and b.is_visible_in_tree() and not b.disabled, "%s is in the settings" % pair[2])
		if b == null:
			continue
		expect(b.text == pair[2], "it says %s" % pair[2])
		expect(b.size.y >= 44.0 and b.size.x >= 44.0, "%s is a full touch target" % pair[2])
		opened.clear()
		await tap(b)
		expect(opened.size() == 1 and opened[0] == pair[1], "%s opens %s (%s)" % [pair[2], pair[1], str(opened)])
	expect(root.find_children("PrivacyButton", "BaseButton", true, false).size() == 1, "there is one Privacy policy button, not two")
	var t := root.get_node("/root/FoundryTelemetry")
	expect(t.available() or main.sheet.body.find_child("TelemetryShareToggle", true, false) == null, "without the settings file the statistics switch is not shown")
	# The switches do what they say.
	for pair2: Array in [["SoundSwitch", "sound"], ["VibrationSwitch", "haptics"], ["LargeTextSwitch", "larger_text"],
			["HighContrastSwitch", "high_contrast"], ["ReduceMotionSwitch", "reduce_motion"], ["HitChanceSwitch", "hit_chance"]]:
		var sw := main.sheet.body.find_child(pair2[0], true, false) as CheckButton
		expect(sw != null and sw.toggle_mode and sw.size.y >= 44.0, "%s is a switch" % pair2[0])
		var was: bool = main.data["settings"][pair2[1]]
		expect(sw.button_pressed == was, "%s shows the saved choice" % pair2[0])
		await tap(sw)
		expect(bool(main.data["settings"][pair2[1]]) == (not was), "%s changes the setting" % pair2[0])
		expect(bool(Ledger.load_data()["settings"][pair2[1]]) == (not was), "and saves it")
		match pair2[0]:
			"SoundSwitch":
				expect(Feedback.sound_on == (not was), "the sound follows")
			"VibrationSwitch":
				expect(Feedback.haptics_on == (not was), "the vibration follows")
			"LargeTextSwitch":
				expect(Display.large_text == (not was), "Larger text follows")
			"HighContrastSwitch":
				expect(Display.high_contrast == (not was), "High contrast follows")
		await tap(main.sheet.body.find_child(pair2[0], true, false))
		expect(bool(main.data["settings"][pair2[1]]) == was, "%s switches back" % pair2[0])
	# The language list offers what the build carries.
	await tap(main.sheet.body.find_child("LanguageButton", true, false))
	expect(main.sheet_kind == "language", "Language opens the list")
	expect(main.sheet.body.find_child("Lang_device", true, false) != null and main.sheet.body.find_child("Lang_en", true, false) != null, "with the device's language and English")
	await tap(main.sheet.body.find_child("Lang_en", true, false))
	expect(main.data["settings"]["language"] == "en" and main.sheet_kind == "language", "a choice is saved and the screen is rebuilt")
	await tap(main.sheet.close_btn)
	expect(main.sheet_kind == "settings", "closing the list goes back to Settings")
	# Another language is applied at once, the open sheet rebuilt in it, and the choice kept.
	main.set_language("de")
	await settle(4)
	var said: String = main.sheet.heading.atr(main.sheet.heading.text)
	expect(TranslationServer.get_locale() == "de" and main.data["settings"]["language"] == "de", "German is applied and saved (%s)" % TranslationServer.get_locale())
	expect(main.sheet_kind == "settings" and said != "Settings" and said != "", "and the open sheet is rebuilt in it (%s)" % said)
	main.set_language("en")
	await settle(4)
	await tap(main.sheet.close_btn)
	expect(main.sheet_kind == "home", "closing Settings goes back to Home")
	for name: String in ["RecordButton", "AboutButton"]:
		await tap(main.sheet.body.find_child(name, true, false))
		expect(main.sheet_kind == ("record" if name == "RecordButton" else "about"), "%s opens its page" % name)
		await tap(main.sheet.close_btn)
		expect(main.sheet_kind == "home", "and closes back to Home")
	await tap(main.sheet.close_btn)
	expect(main.sheet == null, "closing Home returns to the table")
	# The dice record shows each side's counts beside what four dice give on average.
	await visit(main, "record")
	for side in 2:
		var table: Node = main.sheet.body.find_child("Side%d" % side, true, false)
		expect(table != null, "the record has side %d" % side)
		if table == null:
			continue
		var counts: Dictionary = main.data["counts"]
		var sum := 0
		for n in counts["app"][side]:
			sum += int(n)
		for total in 5:
			var app := table.find_child("Count0_%d" % total, true, false) as Label
			var coin := table.find_child("Count1_%d" % total, true, false) as Label
			var average := table.find_child("Average0_%d" % total, true, false) as Label
			expect(app.text == str(int(counts["app"][side][total])) and coin.text == str(int(counts["hand"][side][total])), "its counts of %d are the saved ones" % total)
			# The expected count: this many throws, times the ways in 16.
			var expected: float = sum * [1, 4, 6, 4, 1][total] / 16.0
			expect(average != null and absf(float(average.text) - expected) <= 0.05 + 0.000001, "beside the average from %d throws: %s for %.2f" % [sum, average.text if average != null else "nothing", expected])
	# No string claims what cannot be kept.
	var file := FileAccess.open("res://i18n/strings.csv", FileAccess.READ)
	var lines := 0
	while file != null and not file.eof_reached():
		var row := file.get_csv_line()
		if row.size() < 2:
			continue
		lines += 1
		for claim in ["provably", "certified", "guarantee", "fair", "proven", "no data collected", "no tracking", "nothing leaves", "best move", "lucky"]:
			expect(not row[1].to_lower().contains(claim), "no string claims \"%s\" (%s)" % [claim, row[1].left(40)])
	expect(lines > 80, "the string table was read (%d lines)" % lines)
	await quit_scene(main)
	fresh()
