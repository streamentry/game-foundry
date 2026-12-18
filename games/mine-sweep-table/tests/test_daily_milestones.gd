extends SceneTree
const I18n = preload("res://scripts/i18n.gd")
## Shared daily board, forgiving streak and milestone badges.
const Daily = preload("res://scripts/daily.gd")
const Milestones = preload("res://scripts/milestones.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	# English assertions hold on any machine language (the locale gate sets its own).
	I18n.forced_device = "en"
	TranslationServer.set_locale("en")
	Daily.clear_all()
	Milestones.clear_all()
	# Daily index: stable, in range, and walks many boards across a month.
	var seen := {}
	for d in range(1, 31):
		var key := "2026-12-%02d" % d
		var index := Daily.index_for(key, 60)
		expect(index >= 0 and index < 60, "%s index in range" % key)
		expect(index == Daily.index_for(key, 60), "%s index is stable" % key)
		seen[index] = true
	expect(seen.size() == 30, "30 days give 30 different boards (%d)" % seen.size())
	expect(Daily.index_for("2026-12-01", 60) != Daily.index_for("2026-12-02", 60), "consecutive days differ")
	expect(Daily.today().length() == 10, "today() is YYYY-MM-DD")

	# Streak forgives one missed day, restarts after two.
	expect(Daily.record_solve("2026-12-01") == 1, "first solve starts a streak")
	expect(Daily.record_solve("2026-12-02") == 2, "next day grows it")
	expect(Daily.record_solve("2026-12-02") == 2, "solving the same day twice counts once")
	expect(Daily.record_solve("2026-12-04") == 3, "one missed day is forgiven")
	expect(Daily.streak("2026-12-06") == 3, "streak still shows within the grace window")
	expect(Daily.streak("2026-12-07") == 0, "streak resets after two missed days")
	expect(Daily.record_solve("2026-12-08") == 1, "a new streak starts calmly")
	expect(Daily.best() == 3, "best streak is kept")
	expect(Daily.is_solved("2026-12-08") and not Daily.is_solved("2026-12-09"), "solved days are remembered")
	expect(Daily.status_text("2026-12-08") == "Today's board is solved.", "status after a solve")
	expect(Daily.status_text("2026-12-09").begins_with("A new board is ready today."), "status before a solve")
	Daily._loaded = false
	expect(Daily.best() == 3 and Daily.is_solved("2026-12-04"), "daily progress survives a restart")
	var file := FileAccess.open(Daily.PATH, FileAccess.WRITE)
	file.store_string("{not json")
	file.close()
	Daily._loaded = false
	expect(Daily.streak("2026-12-08") == 0, "a corrupted daily file starts fresh instead of crashing")

	# Milestones.
	expect(Milestones.next_text(60) == "10 more boards to the First Ten badge.", "first goal")
	var messages: Array[String] = []
	for i in range(60):
		var line := Milestones.record(str(i), 60)
		if line != "":
			messages.append(line)
	expect(messages.size() == 4, "badges at 10, 25, 50 and all 60 (%d)" % messages.size())
	expect(Milestones.record("3", 60) == "", "re-solving a board earns nothing new")
	expect(Milestones.badges_text(60) == "Badges: First Ten, Quarter Hundred, Half Hundred, Every Board", "badge list")
	expect(Milestones.next_text(60) == "", "no goal left after every board")
	Milestones._loaded = false
	expect(Milestones.solved_count() == 60, "milestones survive a restart")
	# A longer game earns the 100, 150 and 200 badges too.
	Milestones.clear_all()
	var long_lines: Array[String] = []
	for i in range(200):
		var line := Milestones.record(str(i), 200)
		if line != "":
			long_lines.append(line)
	expect(long_lines.size() == 6, "badges at 10, 25, 50, 100, 150 and all 200 (%d)" % long_lines.size())
	expect(long_lines[3].contains("Full Hundred") and long_lines[4].contains("Hundred and Fifty"), "100 and 150 badges named")
	expect(Milestones.badges_text(200).ends_with("Two Hundred, Every Board"), "200 badge listed with Every Board")
	Milestones.clear_all()
	for i in range(120):
		Milestones.record(str(i), 120)
	expect(Milestones.next_text(120) == "", "no goal left after every board of 120")
	expect(Milestones.badges_text(120) == "Badges: First Ten, Quarter Hundred, Half Hundred, Full Hundred, Every Board", "badges for a 120-board game")
	Daily.clear_all()
	Milestones.clear_all()
	print("daily and milestones checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
