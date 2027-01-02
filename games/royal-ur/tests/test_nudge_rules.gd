extends "res://tests/harness.gd"
## The return notes: a hand-written English bank of at least twenty lines that are never sent by
## this build. Nothing in the game reads them, asks for a permission or schedules anything, and
## no line presses, invents a person or carries a number about the player's game.

const Nudges = preload("res://scripts/nudges.gd")
const BANNED := ["miss you", "brain", "streak", "hurry", "don't forget", "last chance", "level up", "ready to", "lose your",
	"now or", "today only", "friends are", "someone beat", "lucky", "best move", "certified", "guarantee"]


func run() -> void:
	label = "test_nudge_rules"
	expect(Nudges.LINES.size() >= 20, "at least twenty lines (%d)" % Nudges.LINES.size())
	var seen := {}
	for line: String in Nudges.LINES:
		expect(not seen.has(line), "no line repeats: %s" % line)
		seen[line] = true
		expect(line.length() <= 90 and line.ends_with("."), "short, and a sentence: %s" % line)
		for word: String in BANNED:
			expect(not line.to_lower().contains(word), "no \"%s\" in: %s" % [word, line])
		var plain := true
		for i in line.length():
			if line.unicode_at(i) > 0x2000:
				plain = false
		expect(plain, "no emoji or symbols: %s" % line)
	var used := {}
	var at := -1
	for i in 30:
		at = Nudges.next_line(at)
		used[at] = true
	expect(used.size() == mini(30, Nudges.LINES.size()), "a month of notes repeats no line early")
	expect(not Nudges.earned(Ledger.blank()), "nothing to return to without a game")
	var data := Ledger.blank()
	Ledger.start_game(data, 1, [true, true])
	expect(not Nudges.earned(data), "nothing before the first throw")
	Ledger.throw_dice(data, 2)
	expect(Nudges.earned(data), "a game under way earns one")
	data["game"]["state"]["winner"] = 0
	expect(not Nudges.earned(data), "a finished game does not")
	# Never sent: no script or scene reads the bank, and there is no notification code.
	for folder in ["res://scripts", "res://scenes"]:
		for file: String in DirAccess.get_files_at(folder):
			if file == "nudges.gd" or not (file.ends_with(".gd") or file.ends_with(".tscn")):
				continue
			var code := FileAccess.get_file_as_string("%s/%s" % [folder, file])
			expect(not code.contains("nudges.gd") and not code.contains("LocalNotifications") and not code.contains("OS.request_permission"), "%s schedules and asks nothing" % file)
