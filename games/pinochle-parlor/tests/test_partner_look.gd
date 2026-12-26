extends SceneTree
## Every partners screen and sheet: characters exist in the bundled fonts, text is 16 px or more and
## readable (also in High contrast), nothing leaves the screen at two phone sizes with normal and
## larger text, nothing overlaps the hand, touch targets are 44 pt, the status line has 10 words at
## most, and the "?" sheet explains the marks and gives focus back.
const Display = preload("res://scripts/kit/display.gd")
const STATES := ["p_bid", "p_bidhint", "p_trump", "p_meld", "p_play", "p_hint", "p_refuse", "p_trick", "p_help", "p_menu", "p_over", "p_set", "p_won"]
const SHEETS := ["p_help", "p_menu", "p_over", "p_set", "p_won"]
var checks := 0
var failures := 0
var scene: Node


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(110.0).timeout.connect(func() -> void:
		push_error("FAIL: partner look watchdog")
		quit(1))
	call_deferred("_run")


func _has(font: Font, code: int) -> bool:
	if font is FontVariation:
		font = (font as FontVariation).base_font
	return font != null and font.has_char(code)


func _run() -> void:
	for p in ["user://partners_v1.json", "user://playtest_v1.json"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	Display.clear_saved()
	root.size = Vector2i(414, 896)
	scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	scene.set_reduced_motion(true)
	for i in 3:
		await process_frame
	expect(not _has(scene.F["ui"], "♠".unicode_at(0)), "the font check notices a missing symbol")
	for large in [false, true]:
		Display.set_large_text(large)
		Display.apply(scene)
		for size in [Vector2i(414, 896), Vector2i(375, 667)]:
			root.size = size
			for state in STATES:
				scene.qa_mode(state)
				for i in 3:
					await process_frame
				_look("%s %d%s" % [state, size.y, " large" if large else ""], state)
	Display.set_large_text(false)
	Display.apply(scene)
	for state in ["mid", "melds", "late", "menu", "win"]:
		scene.qa_mode(state)
		await process_frame
		_letters("two-hand " + state)
	await _two_hand()
	await _help()
	Display.set_high_contrast(true)
	Display.apply(scene)
	for state in STATES:
		scene.qa_mode(state)
		for i in 2:
			await process_frame
		var high := Display.contrast_failures(scene, 7.0, 7.0)
		expect(high.is_empty(), "%s in High contrast: %s" % [state, "; ".join(high)])
	Display.clear_saved()
	print("partner look checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


## The two-hand page keeps to the screen and to 44 pt after every change of size.
func _two_hand() -> void:
	scene.qa_mode("mid")
	for size in [Vector2i(414, 896), Vector2i(1024, 1366), Vector2i(375, 667), Vector2i(430, 932), Vector2i(320, 568), Vector2i(375, 667)]:
		root.size = size
		for i in 3:
			await process_frame
		var view: Vector2 = scene.get_viewport().get_visible_rect().size
		var pt: float = root.size.x / view.x
		expect(scene.scroll.size.x <= view.x + 1.0, "two-hand %s: page %d in %d" % [size, scene.scroll.size.x, view.x])
		for b in scene.scroll.find_children("*", "Button", true, false):
			if b.is_visible_in_tree() and b.mouse_filter != Control.MOUSE_FILTER_IGNORE and size.x >= 375:
				expect(minf(b.size.x, b.size.y) * pt >= 44.0, "two-hand %s: %s is %s pt" % [size, b.accessibility_name if b.text == "" else b.text, b.size * pt])
	# Nothing needed to play is below the edge of an iPhone SE or a tall phone.
	for size in [Vector2i(375, 667), Vector2i(414, 896)]:
		root.size = size
		for state in ["mid", "melds", "late"]:
			scene.qa_mode(state)
			for i in 4:
				await process_frame
			var bar: VScrollBar = scene.scroll.get_v_scroll_bar()
			expect(bar.max_value <= bar.page + 1.0, "two-hand %s %s fits: %d in %d" % [state, size, bar.max_value, bar.page])
	root.size = Vector2i(414, 896)
	await process_frame


func _letters(label: String) -> void:
	var missing := {}
	for node in scene.find_children("*", "Control", true, false):
		if (node is Label or node is Button) and node.is_visible_in_tree():
			var text := str(node.get("text"))
			for i in text.length():
				if text.unicode_at(i) > 0x20 and not _has(node.get_theme_font("font"), text.unicode_at(i)):
					missing[text[i]] = text.left(30)
	expect(missing.is_empty(), "%s: bundled characters only: %s" % [label, missing])


func _look(label: String, state: String) -> void:
	var view: Vector2 = scene.get_viewport().get_visible_rect().size
	var room = scene.room
	var pt: float = root.size.x / view.x  # what one unit measures on the phone
	var out: Array = []
	var small: Array = []
	for node in scene.find_children("*", "Control", true, false):
		var c := node as Control
		if not c.is_visible_in_tree():
			continue
		var r := c.get_global_rect()
		var in_scroll := _inside_scroll(c)
		if not c is ScrollBar and r.size.x > 0 and (r.end.x > view.x + 1.0 or r.position.x < -1.0 or (not in_scroll and r.end.y > view.y + 1.0)):
			out.append("%s %s" % [c.name, r])
		if c is Button and not (c as Button).disabled and c.mouse_filter != Control.MOUSE_FILTER_IGNORE and (r.size.x * pt < 44.0 or r.size.y * pt < 44.0):
			small.append("%s %s" % [c.accessibility_name, r.size * pt])
		if c is Label or c is Button:
			expect(c.get_theme_font_size("font_size") >= 16, "%s: 16 px text: %s" % [label, c.get("text")])
	_letters(label)
	expect(out.is_empty(), "%s: everything is on the screen: %s" % [label, out.slice(0, 4)])
	expect(small.is_empty(), "%s: touch targets: %s" % [label, small])
	var low := Display.contrast_failures(scene, 4.5, 3.0)
	expect(low.is_empty(), "%s: contrast: %s" % [label, "; ".join(low)])
	expect(room.status.text.split(" ", false).size() <= 10, "%s: ten words at most: %s" % [label, room.status.text])
	if state in SHEETS:
		return
	# The table's middle stays on the felt, below the name plates, and clear of the hand.
	var felt: Rect2 = room.felt.get_global_rect()
	for part in [room.high_label, room.bid_box, room.suit_row, room.meld_box]:
		if part.is_visible_in_tree():
			var r: Rect2 = part.get_global_rect()
			expect(r.position.y >= room.seats[2]["box"].get_global_rect().end.y - 1.0 and r.end.y <= felt.end.y + 1.0, "%s: %s fits the table: %s in %s" % [label, part.name, r, felt])
	for s in 4:
		if room.trick_faces[s].is_visible_in_tree():
			expect(felt.grow(1.0).encloses(room.trick_faces[s].get_global_rect()), "%s: card %d is on the table" % [label, s])
	for s in [1, 3]:
		expect(not room.seats[s]["box"].get_global_rect().intersects(room.seats[2]["box"].get_global_rect()), "%s: name plates are apart" % label)


func _inside_scroll(c: Control) -> bool:
	var p := c.get_parent()
	while p != null:
		if p is ScrollContainer:
			return true
		p = p.get_parent()
	return false


func _help() -> void:
	scene.sheets.close()
	scene.qa_mode("p_play")
	scene.room.why = ""
	var btn: Button = scene.room.help_btn
	btn.pressed.emit()
	await process_frame
	await process_frame
	var sheet: Control = scene.sheets.help_root
	expect(sheet != null and sheet.is_visible_in_tree(), "? opens the help sheet")
	var keys := ""
	for node in get_nodes_in_group("help_key"):
		if sheet.is_ancestor_of(node):
			keys += str(node.accessibility_name) + "|"
	for word in ["Raised card", "Pale card", "Try", "Suit in a circle", "Bright frame", "Bar"]:
		expect(keys.contains(word), "the key explains: " + word)
	expect((sheet.find_child("WhyLabel", true, false) as Label).text == "Ask for a hint first, then look here.", "Why? before a hint")
	scene.sheets.close()
	expect(scene.sheets.help_root == null and root.gui_get_focus_owner() == btn, "closing gives focus back to ?")
	scene.room.hint()
	btn.pressed.emit()
	await process_frame
	expect((scene.sheets.help_root.find_child("WhyLabel", true, false) as Label).text.length() > 25, "Why? explains the hint")
	scene.sheets.close()
	var opened: Array = []
	scene.sheets.open_url = func(u: String) -> void: opened.append(u)
	scene._open_menu()
	for n in ["PrivacyButton", "SupportButton"]:
		(scene.sheet_layer.find_child(n, true, false) as Button).pressed.emit()
	expect(opened == ["https://runlumi.app/games/privacy/", "https://runlumi.app/games/pinochle-parlor/"], "the menu links to privacy and support")
	scene.sheets.close()
