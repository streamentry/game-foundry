extends SceneTree
## Hint reasons (scripts/hint_reason.gd): one sentence per branch, deterministic, and the
## input board is never changed. Prints checks=N failures=M and quits 1 on any failure.
const R = preload("res://scripts/rules.gd")
const HintReason = preload("res://scripts/hint_reason.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(120.0)
	watchdog.timeout.connect(func() -> void:
		push_error("hint reason test watchdog")
		quit(1))
	call_deferred("_run")


## An empty board with the given {index: value} pieces.
func _board(pieces: Dictionary) -> Array:
	var b: Array = []
	b.resize(32)
	b.fill(0)
	for k in pieces:
		b[k] = pieces[k]
	return b


## The legal dark move whose path is `path`, or {} when there is none.
func _move(board: Array, path: Array) -> Dictionary:
	for m in R.legal_moves(board, R.DARK, true):
		if m["path"] == path:
			return m
	return {}


## Looks up the move, then checks its reason text, determinism and that the board is untouched.
func _check(board: Array, path: Array, want: String, label: String) -> void:
	var m: Dictionary = _move(board, path)
	expect(not m.is_empty(), "%s: the move %s is legal" % [label, str(path)])
	if m.is_empty():
		return
	var before: Array = board.duplicate(true)
	var got: String = HintReason.reason(board, m, R.DARK, true)
	var again: String = HintReason.reason(board, m, R.DARK, true)
	expect(got == want, "%s: want \"%s\" got \"%s\"" % [label, want, got])
	expect(again == got, "%s: same input gives the same reason" % label)
	expect(board == before, "%s: the board is not mutated" % label)


func _run() -> void:
	# Single capture: dark 21 jumps light 17 onto 14.
	_check(_board({21: 1, 17: -1}), [21, 14], "It takes one.", "single capture")
	# Double capture: dark 21 over 17 to 14, then over 9 to 5.
	_check(_board({21: 1, 17: -1, 9: -1}), [21, 14, 5], "It takes two.", "double capture")
	# Crowning: dark man on 4 steps onto the far row at 0.
	_check(_board({4: 1}), [4, 0], "It crowns a king.", "crowning move")
	# Escape: light 16 threatens dark 21 (landing 25 is empty). Dark 12 blocks the jump back.
	# Moving 21 to 17 leaves it where no light man can reach it.
	_check(_board({21: 1, 16: -1, 12: 1}), [21, 17], "It moves out of danger.", "escape from danger")
	# Safe landing: the threat on 21 stays, but the man that moves 28 to 24 is not jumpable there.
	_check(_board({21: 1, 16: -1, 12: 1, 28: 1}), [28, 24], "It lands where it cannot be jumped.", "safe landing")
	# Former back-row case: dark 24 steps to 21 into a jump. The back-row branch was removed,
	# so this now falls back.
	_check(_board({24: 1, 16: -1, 31: 1}), [24, 21], "It is the strongest move Rosa sees.", "former back-row case")
	# Fallback: dark 20 steps to 16 into a jump, with no home-row man to guard.
	_check(_board({20: 1, 12: -1}), [20, 16], "It is the strongest move Rosa sees.", "fallback")
	# Nothing can jump anything after a quiet move.
	_check(_board({28: 1, 2: -1}), [28, 24], "Nothing can jump it there.", "nothing can jump")
	# Determinism on a fresh board, with the same move object passed twice.
	var b := _board({21: 1, 16: -1, 12: 1})
	var m: Dictionary = _move(b, [21, 17])
	expect(not m.is_empty(), "determinism: the escape move is legal")
	if not m.is_empty():
		var first: String = HintReason.reason(b, m, R.DARK, false)
		var second: String = HintReason.reason(b, m, R.DARK, true)
		expect(first == second and first != "", "determinism: the jumps flag does not change the reason and it is never empty")
	print("hint reason checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
