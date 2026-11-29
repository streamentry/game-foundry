extends SceneTree
## Word content (QA checklist L10): every word is used on at most three boards, and
## no offensive word can be read in any straight line of any grid. A line is every
## run of cells along a row, a column or a diagonal; each is read both ways, which
## covers all eight directions. The blocklist is a small, deliberately conservative
## list of profanity, slurs and sexual terms, not a full moderation list.
const Factory = preload("res://scripts/level_factory.gd")
const BLOCKLIST: Array = ["SHIT", "FUCK", "DAMN", "PISS", "CUNT", "SLUT", "DICK", "COCK",
    "RAPE", "NAZI", "PORN", "SEX", "HELL"]
const MAX_BOARDS_PER_WORD := 3
const SIZE := 6

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


## Every straight run of cells on a square grid: rows, columns and both diagonal families.
func _lines(n: int) -> Array:
    var out: Array = []
    for r in range(n):
        var row: Array = []
        for c in range(n):
            row.append(r * n + c)
        out.append(row)
    for c in range(n):
        var column: Array = []
        for r in range(n):
            column.append(r * n + c)
        out.append(column)
    for s in range(-(n - 1), n):
        var down: Array = []
        for r in range(n):
            var c: int = r + s
            if c >= 0 and c < n:
                down.append(r * n + c)
        out.append(down)
    for s in range(0, 2 * n - 1):
        var up: Array = []
        for r in range(n):
            var c: int = s - r
            if c >= 0 and c < n:
                up.append(r * n + c)
        out.append(up)
    return out


func _reversed(text: String) -> String:
    var out: String = ""
    for i in range(text.length() - 1, -1, -1):
        out += text[i]
    return out


func _initialize() -> void:
    var uses: Dictionary = {}
    var lines: Array = _lines(SIZE)
    var offensive_hits: Array = []
    for index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(index)
        for word in board["words"]:
            uses[str(word)] = int(uses.get(str(word), 0)) + 1
        var letters: String = str(board["letters"])
        for line in lines:
            var run: String = ""
            for cell in line:
                run += letters[int(cell)]
            var backwards: String = _reversed(run)
            for bad in BLOCKLIST:
                if run.contains(bad) or backwards.contains(bad):
                    offensive_hits.append("level %d reads %s in %s" % [index + 1, bad, run])

    for word in uses.keys():
        expect(int(uses[word]) <= MAX_BOARDS_PER_WORD,
            "%s is used on %d boards (limit %d)" % [word, int(uses[word]), MAX_BOARDS_PER_WORD])
    var hit_text := PackedStringArray(offensive_hits)
    expect(offensive_hits.is_empty(), "no offensive word in any straight line (%s)" % ", ".join(hit_text))
    expect(uses.size() > 0, "the word list is not empty (%d distinct words)" % uses.size())
    print("Word Search Shores word content: %d checks, %d failures, %d distinct words, max uses %d"
        % [checks, failures, uses.size(), _max(uses)])
    quit(0 if failures == 0 else 1)


func _max(uses: Dictionary) -> int:
    var top: int = 0
    for word in uses.keys():
        top = maxi(top, int(uses[word]))
    return top
