extends SceneTree
const I18n = preload("res://scripts/i18n.gd")
## Board audit (pure, no scene): for every level and seeds 1..300, the first dig gives a board that
## the generator marks guess-free, and the game's own hints alone clear it. Each hint is a provably
## safe square (never a mine), its explanation is at most 25 words, has no "!" and none of the words
## easy, simply, obviously, just or wrong, and no board is ever lost.
const R = preload("res://scripts/rules.gd")
const SEEDS := 300
const BANNED := ["easy", "simply", "obviously", "just", "wrong"]
var checks := 0
var failures := 0
var boards := 0
var hints_total := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	# English assertions hold on any machine language (the locale gate sets its own).
	I18n.forced_device = "en"
	TranslationServer.set_locale("en")
	var watchdog := create_timer(600.0)
	watchdog.timeout.connect(func() -> void:
		push_error("audit watchdog")
		quit(1))
	call_deferred("_run")


func _run() -> void:
	for level in R.LEVELS.size():
		for seed_no in range(1, SEEDS + 1):
			_audit(level, seed_no)
	print("board_audit seeds=%d levels=%d boards=%d hints=%d" % [SEEDS, R.LEVELS.size(), boards, hints_total])
	print("board_audit checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _audit(level: int, seed_no: int) -> void:
	var w: int = R.LEVELS[level]["w"]
	var h: int = R.LEVELS[level]["h"]
	var rng := RandomNumberGenerator.new()
	rng.seed = level * 100003 + seed_no * 7 + 1
	var first := rng.randi_range(0, w * h - 1)
	var tag := "level %d seed %d first %d" % [level, seed_no, first]
	var st: Dictionary = R.reveal(R.new_game(level, seed_no), first)
	boards += 1
	var g: Dictionary = R.generate(level, seed_no, first)
	expect(bool(g["guess_free"]), "%s: generated board is guess-free" % tag)
	expect(bool(st["guess_free"]) and st["mines"] == g["mines"], "%s: the board in play is the guess-free layout" % tag)
	expect(R.valid(st), "%s: the first dig gives a valid state" % tag)
	var guard := 0
	while st["phase"] == "play" and guard < w * h:
		guard += 1
		hints_total += 1
		var hint: Dictionary = R.hint(st)
		if hint.is_empty():
			expect(false, "%s: no hint while play continues (after %d hints)" % [tag, guard - 1])
			break
		var cell: int = hint["cell"]
		var why: String = hint["why"]
		var is_mine: bool = (st["mines"] as Array).has(cell)
		var banned := _banned(why)
		var words := why.split(" ", false).size()
		expect(not is_mine, "%s: hint %d opens a mine (cell %d)" % [tag, guard, cell])
		expect(not why.is_empty() and not why.contains("!") and words <= 25 and banned == "",
			"%s: hint %d explanation fits the rules (words=%d banned=%s why=%s)" % [tag, guard, words, banned, why])
		st = R.reveal(st, cell)
		expect(st["phase"] != "lost", "%s: no board is lost (hint %d)" % [tag, guard])
	expect(st["phase"] == "won", "%s: hints alone clear the board within %d hints (phase %s)" % [tag, w * h, st["phase"]])


func _banned(text: String) -> String:
	var clean := ""
	for ch in text.to_lower():
		clean += ch if (ch >= "a" and ch <= "z") else " "
	for word in clean.split(" ", false):
		if BANNED.has(word):
			return word
	return ""
