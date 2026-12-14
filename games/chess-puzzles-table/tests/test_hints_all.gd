extends SceneTree
## Hints for all 60 puzzles: the first hint shows the piece, the second the square, both
## match the key move. The "why" sentence is short, has no digits and no developer words.
## Playing the key (and the reply, for two-step puzzles) leaves a legal hint behind.
const R = preload("res://scripts/rules.gd")
const P = preload("res://scripts/puzzles.gd")
const Session = preload("res://scripts/session.gd")
const MAX_WORDS := 16
const BANNED := ["todo", "test", "fixme", "debug", "placeholder", "lorem", "xxx", "hack", "dev"]
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(170.0)
	watchdog.timeout.connect(func() -> void:
		push_error("hints watchdog")
		quit(1))
	call_deferred("_run")


func _run() -> void:
	for i in P.count():
		_check_puzzle(P.get_puzzle(i))
	print("test_hints_all: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _check_puzzle(p: Dictionary) -> void:
	var tag := str(p["id"])
	var key := P.key_move(p)
	var s := Session.new()
	s.start(p)

	expect(s.hint() == 1, "%s: the first hint is level 1" % tag)
	expect(s.hint_from() == R.from_of(key), "%s: the first hint shows the piece to move" % tag)
	expect(s.hint_to() == -1, "%s: the first hint does not show the square" % tag)
	expect(s.hint() == 2, "%s: the second hint is level 2" % tag)
	expect(s.hint_to() == R.to_of(key), "%s: the second hint shows the destination" % tag)
	expect(s.hint_from() == R.from_of(key), "%s: the second hint still shows the piece" % tag)

	_check_why(tag, P.why(p))

	var res: Dictionary = s.play(key)
	if p["kind"] == "mate1":
		expect(res["result"] == "solved", "%s: the key solves a mate in one" % tag)
		return
	expect(res["result"] == "correct", "%s: the key is accepted (%s)" % [tag, res["result"]])
	s.apply_reply()
	expect(s.phase == "play", "%s: play resumes after the reply" % tag)
	expect(s.hint() == 1, "%s: a hint after the reply starts at level 1" % tag)
	var next: int = s.expected_move()
	expect(next >= 0 and R.is_legal(s.pos, next), "%s: the hint after the reply is a legal move" % tag)
	expect(s.hint_from() == R.from_of(next), "%s: the follow-up hint points at the expected piece" % tag)
	expect(s.hint() == 2 and s.hint_to() == R.to_of(next), "%s: the follow-up hint points at the expected square" % tag)


func _check_why(tag: String, why: String) -> void:
	expect(not why.strip_edges().is_empty(), "%s: the why sentence is not empty" % tag)
	var words := why.strip_edges().split(" ", false)
	expect(words.size() <= MAX_WORDS, "%s: the why sentence has at most %d words (%d)" % [tag, MAX_WORDS, words.size()])
	var has_digit := false
	for ch in why:
		if ch >= "0" and ch <= "9":
			has_digit = true
	expect(not has_digit, "%s: the why sentence has no digits: %s" % [tag, why])
	var letters := _letter_words(why)
	for bad in BANNED:
		expect(not letters.has(bad), "%s: the why sentence has no developer word '%s'" % [tag, bad])


## Lower-case runs of letters, so punctuation and spacing never hide a word.
func _letter_words(text: String) -> PackedStringArray:
	var out := PackedStringArray()
	var cur := ""
	for ch in text.to_lower():
		if ch >= "a" and ch <= "z":
			cur += ch
		elif not cur.is_empty():
			out.append(cur)
			cur = ""
	if not cur.is_empty():
		out.append(cur)
	return out
