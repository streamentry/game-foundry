extends "res://tests/harness.gd"
## The "?" sheet and the play screen's text budget: the round Help button is in the header, 44 px
## or more; it opens a sheet with the rules in three drawn steps, a key for every mark the
## board and tray can show, "Why?" for the last hint and the recipe for the app dice, which is
## checked to be true; one tap closes it and the focus is back on the button. The play screen
## itself shows no rules.

const HelpSheet = preload("res://scripts/help_sheet.gd")
const Words = preload("res://scripts/words.gd")
const Dice = preload("res://scripts/dice.gd")

## Words with letters that may be on the play screen at once, the title included.
const BUDGET := 24


func _words_on_screen(main: Control) -> Array:
	var out: Array = []
	for node in shown(main.screen):
		var text := ""
		if node is Label:
			text = (node as Label).text
		elif node is Button and (node as Button).modulate.a > 0.01:
			text = (node as Button).text
		for word in text.split(" ", false):
			var letters := false
			for i in word.length():
				var ch := word.substr(i, 1)
				if ch.to_lower() != ch.to_upper():
					letters = true
			if letters:
				out.append(word)
	return out


func _open(main: Control) -> void:
	await tap(main.screen.help_btn)


func run() -> void:
	label = "test_help_sheet"
	fresh()
	var main := await launch(Vector2i(375, 667))
	var help: Button = main.screen.help_btn
	expect(help.accessibility_name == "Help" and help.text == "?", "it is named Help and shows a question mark")
	expect(help.size.x >= 44.0 and help.size.y >= 44.0 and absf(help.size.x - help.size.y) < 1.0, "it is round and %dx%d" % [int(help.size.x), int(help.size.y)])
	expect(help.get_parent().name == "Header" and help.get_global_rect().position.x > canvas(main).x * 0.75, "at the right end of the header")
	expect(main.sheet == null, "no sheet is open while playing")
	# The text budget, with the coach and later in a game.
	for state in ["coach", "coach2", "mid", "capture", "moment", "own", "over"]:
		await visit(main, state)
		var words := _words_on_screen(main)
		expect(words.size() <= BUDGET, "%s: %d words on the play screen, at most %d (%s)" % [state, words.size(), BUDGET, " ".join(words)])
		# The sentences of the rules stay behind "?"; a result or an event may be said.
		for rule in ["exact throw", "bring every piece", "sends it back", "gives another throw", "one must move"]:
			expect(not " ".join(words).to_lower().contains(rule), "%s: no rule is written on the play screen (%s)" % [state, rule])

	await visit(main, "mid")
	main.flow.unchoose()
	await settle()
	await _open(main)
	expect(main.sheet_kind == "help", "one tap opens the sheet")
	var sheet: Control = main.sheet
	for i in 3:
		var step := sheet.body.get_node_or_null("Step%d" % (i + 1)) as Control
		expect(step != null and step.get_node_or_null("Picture") != null, "step %d is there with its picture" % (i + 1))
		if step != null:
			expect((step.get_node("Picture") as Control).size.x >= 80.0, "and the picture has room")
	expect(sheet.body.get_node_or_null("Step4") == null, "three steps, not more")
	expect(HelpSheet.MARKS.size() >= 12, "the key lists the marks")
	for id: String in HelpSheet.MARKS:
		var row := sheet.body.get_node_or_null("Key_%s" % id) as Control
		expect(row != null, "the key explains the mark \"%s\"" % id)
		if row == null:
			continue
		var picture := row.get_node_or_null("Picture") as Control
		expect(picture != null and picture.size.x >= 40.0, "with its picture")
		var said := ""
		for l in row.find_children("*", "Label", true, false):
			said += (l as Label).text
		expect(said.length() > 12, "and words: %s" % said.left(40))
	expect(sheet.why.text == "Tap Hint while choosing a piece, then look here.", "before any hint, Why? says how to get one")
	# The route, drawn: fourteen numbered squares and one sentence.
	var route := sheet.body.get_node_or_null("Route") as Control
	expect(route != null, "the route is shown")
	if route != null:
		var small := route.find_child("RouteBoard", true, false) as Control
		var said := route.find_child("RouteWords", true, false) as Label
		expect(small != null and small.size.x >= 3 * 40.0 - 0.5 and small.size.y >= 8 * 40.0 - 0.5, "on a small board")
		var numbered := 0
		for pos in range(1, 15):
			var step := small.get_node_or_null("Step_%d" % pos) as Label
			if step != null and step.text == str(pos):
				numbered += 1
		expect(numbered == 14, "with its fourteen squares numbered in order (%d)" % numbered)
		expect(said != null and said.text == "Down your side, up the middle, then two more squares on your side, and off.", "and said in one sentence")
		# What the sentence says is what the board draws: down, up the middle, down again.
		var at := func(pos: int) -> Vector2:
			return (small.get_node("Step_%d" % pos) as Label).position
		expect(at.call(1).x == at.call(4).x and at.call(4).y > at.call(1).y, "down your side")
		expect(at.call(5).x > at.call(4).x and at.call(12).x == at.call(5).x and at.call(12).y < at.call(5).y, "up the middle")
		expect(at.call(13).x == at.call(1).x and at.call(14).x == at.call(1).x and at.call(14).y > at.call(13).y, "two more on your side")
	var ivory_said := ""
	for l3 in sheet.body.get_node("Key_ivory").find_children("*", "Label", true, false):
		ivory_said += (l3 as Label).text
	expect(ivory_said == "Your pieces: ivory, on the left.", "the key says the person is ivory, on the left (%s)" % ivory_said)
	var recipe := sheet.body.get_node_or_null("Recipe") as Control
	expect(recipe != null, "the sheet says how to check the app dice")
	if recipe != null:
		var text := ""
		for l in recipe.find_children("*", "Label", true, false):
			text += (l as Label).text + " "
		for part in ["ur-seed:NUMBER", "ur:NUMBER:N", "SHA-256", "first 8 hex characters", "lowest four bits", "first byte", "from 0"]:
			expect(text.contains(part), "the recipe names: %s" % part)
		for claim in ["provably", "certified", "guarantee", "fair"]:
			expect(not text.to_lower().contains(claim), "and claims nothing it cannot keep (%s)" % claim)
	# What the recipe says is what the dice do.
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var wrong := 0
	for n in 200:
		var number := (rng.randi() << 20) | (rng.randi() & 0xFFFFF)
		number &= (1 << 53) - 1
		if ("ur-seed:%d" % number).sha256_text().left(8) != Dice.code(number):
			wrong += 1
		for index in 20:
			var byte := int(("ur:%d:%d" % [number, index]).sha256_buffer()[0]) & 15
			var ones := 0
			for bit in 4:
				ones += (byte >> bit) & 1
			if ones != Dice.throw_at(number, index):
				wrong += 1
	expect(wrong == 0, "the recipe gives the code and every throw (%d differences)" % wrong)
	await tap(sheet.close_btn)
	expect(main.sheet == null and help.has_focus(), "one tap closes it and the focus is back on Help")

	# After a hint, Why? gives the reason for that move.
	await visit(main, "mid")
	main.flow.unchoose()
	await settle()
	await tap(main.screen.hint_btn)
	expect(main.flow.chosen >= 0 and not main.flow.last_hint.is_empty(), "Hint chooses a piece and keeps its reason")
	var want := Words.reason(main.flow.last_hint)
	await _open(main)
	expect(want != "" and main.sheet.why.text == want, "Why? shows the reason for the hinted move: %s" % main.sheet.why.text)
	expect(not main.sheet.why.text.contains("%"), "with every number filled in")
	var done := main.sheet.body.get_node_or_null("DoneButton") as Button
	expect(done != null and done.size.y >= 44.0, "the sheet ends with a button back to the game")
	if done != null:
		await tap(done)
	expect(main.sheet == null, "which closes it")
	expect(main.flow.chosen >= 0, "and the hinted piece is still chosen")
	# Choosing another piece drops the reason: it was for the hinted one.
	var others: Array = main.flow.movable().filter(func(f: int) -> bool: return f != main.flow.chosen)
	expect(others.size() > 0, "another piece can move")
	if others.size() > 0:
		main.flow.choose(int(others[0]))
		expect(main.flow.last_hint.is_empty(), "choosing another piece drops the hint's reason")
	await _open(main)
	main.go_back()
	await settle()
	expect(main.sheet == null, "Android's back button closes it too")
	# Without the safe middle square the key does not promise one.
	await visit(main, "mid")
	main.flow.state()["options"]["safe_middle"] = false
	await _open(main)
	expect(main.sheet.body.get_node_or_null("Key_safe") == null, "no safe-rosette key in a game without it")
	main.close_sheet()
	main.data["game"]["level"] = -1
	main.screen.render()
	await _open(main)
	var two := ""
	for l4 in main.sheet.body.get_node("Key_ivory").find_children("*", "Label", true, false):
		two += (l4 as Label).text
	expect(two == "Ivory piece: the left side." and main.sheet.body.get_node_or_null("Key_trail") == null, "with two people the sides are Ivory and Stone, and no computer's move is marked (%s)" % two)
	await quit_scene(main)
	fresh()
