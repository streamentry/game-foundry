extends SceneTree
## Digits already in the selected square's row or column (keypad caption, QA checklist G8).
## Pure rules: the square itself never counts, diagonals never count, and the result is
## sorted with no duplicates. The caption is a hint; legality is still checked elsewhere.
const Rules = preload("res://scripts/rules.gd")
var checks: int = 0
var failures: int = 0

func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)

func _initialize() -> void:
    # Row 0: 2 . . 3   Row 1: . 4 . .   Row 2: . . . .   Row 3: 1 . . .
    var entries: Array = [2, 0, 0, 3, 0, 4, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0]
    expect(Rules.digits_in_line(4, entries, 0) == [1, 3], "square r1c1 sees 3 in its row and 1 in its column, not the diagonal 4")
    expect(Rules.digits_in_line(4, entries, 5) == [], "square r2c2 holds 4 itself and sees nothing else in its row or column")
    expect(Rules.digits_in_line(4, entries, 6) == [4], "square r2c3 sees the 4 in its row")
    expect(Rules.digits_in_line(4, entries, 15) == [1, 3], "square r4c4 sees 1 in its row and 3 in its column")
    expect(Rules.digits_in_line(4, entries, 8) == [1, 2], "empty square r3c1 sees the 2 and the 1 that share its column")

    var blank: Array = []
    blank.resize(16)
    blank.fill(0)
    expect(Rules.digits_in_line(4, blank, 7) == [], "an empty board shows no digits in any line")

    var repeated: Array = [2, 2, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    expect(Rules.digits_in_line(4, repeated, 3) == [2], "repeated digits in a line are listed once")
    expect(Rules.digits_in_line(4, repeated, 0) == [2], "a repeated digit is not listed for the square that holds it")

    print("line digits checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
