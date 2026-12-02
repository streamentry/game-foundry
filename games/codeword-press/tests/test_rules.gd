extends SceneTree
const R = preload("res://scripts/rules.gd")
var failures = 0
func check(ok: bool, description: String) -> void:
    if not ok:
        push_error(description)
        failures += 1
func _initialize() -> void:
    for p in R.LEVELS:
        check(R.solve_count(p)==1,"unique bank-constrained solution")
        check(R.complete(p,p["answer"]),"answer valid")
        check(not R.complete(p,R.blank(p)),"blank not solved")
        check(R.assign(p,R.blank(p),p["givens"][0],"Z")==R.blank(p),"given immutable")
    for p in R.LEVELS:
        check(R.hint(p, p["answer"]) == {}, "hint is empty when solved")
        var walk: Array = R.blank(p)
        var steps := 0
        var walk_ok := true
        while not R.complete(p, walk) and steps < 26:
            var h: Dictionary = R.hint(p, walk)
            if h.is_empty():
                walk_ok = false
                break
            check(not (h["code"] in p["givens"]), "hint never returns a given")
            check(h["letter"] == p["answer"][h["code"]], "hint letter matches answer")
            walk = R.assign(p, walk, h["code"], h["letter"])
            steps += 1
        check(walk_ok and R.complete(p, walk), "hint walk solves within 26 steps")

        var base: Array = R.blank(p)
        var target := -1
        for n in R.used_codes(p):
            if not (n in p["givens"]):
                target = n
                break
        var bad := ""
        for i in range(R.LETTERS.length()):
            var c: String = R.LETTERS.substr(i, 1)
            if not (c in p["answer"]):
                bad = c
                break
        var bad_board: Array = R.assign(p, base, target, bad)
        var bad_before: Array = bad_board.duplicate()
        var p_before: Dictionary = p.duplicate(true)
        var hw: Dictionary = R.hint(p, bad_board)
        check(hw.get("code", -1) == target and hw.get("kind", "") == "fix", "wrong code gets a fix hint")
        check(bad_board == bad_before, "hint does not mutate board")

        var nb: int = R.next_open(p, base, 0)
        var bl: Array = R.blank(p)
        check(nb > 0 and (nb in R.used_codes(p)) and not (nb in p["givens"]) and bl[nb] == "", "next_open finds an empty non-given code")
        check(R.next_open(p, p["answer"], 0) == 0, "next_open returns 0 when full")
        var nw: int = R.next_open(p, bad_board, target)
        check(nw != target and not (nw in p["givens"]) and nw > 0 and bad_board[nw] == "", "next_open skips the filled code")
        check(bad_board == bad_before, "next_open does not mutate board")

        var free: Array = []
        for n in R.used_codes(p):
            if not (n in p["givens"]):
                free.append(n)
        check(not free.is_empty(), "level has free codes")
        var start: int = R.step_code(p, 0, 1)
        check(start == free[0], "step_code from 0 forward is smallest free code")
        check(R.step_code(p, 0, -1) == free[free.size() - 1], "step_code from 0 backward is largest free code")
        var cur: int = start
        for i in range(free.size()):
            cur = R.step_code(p, cur, 1)
            check(not (cur in p["givens"]), "step_code never returns a given")
            if i < free.size() - 1:
                check(cur != start, "step_code does not cycle early")
        check(cur == start, "step_code cycles back after one lap")
        check(R.step_code(p, free[0], -1) == free[free.size() - 1], "step_code backward wraps")
        check(p == p_before, "level dictionary not mutated")

    for d in range(-5, 41):
        var idx: int = R.daily_index(d)
        check(idx >= 0 and idx < R.LEVELS.size(), "daily_index in range")
        check(R.daily_index(d) != R.daily_index(d + 1), "consecutive days give different indices")

    print("Failures: ",failures)
    quit(0 if failures == 0 else 1)
