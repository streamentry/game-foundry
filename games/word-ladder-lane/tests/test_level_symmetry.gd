extends SceneTree
## Duplicate boards, word reuse and offensive words (QA checklist L3, L10).
##
## Word Ladder has no grid, so geometric symmetry does not apply. Two boards are the
## same puzzle when either:
##   - they share the same start and goal pair, in either direction, or
##   - they offer the same set of word cards (order ignored).
## Every board must have a distinct key on both counts.
##
## L10 (report only, does not fail): any word used as a card, start or goal on more
## than 3 boards is listed so the level set can be reviewed by hand.
##
## Offensive words: no card, start or goal may appear on the small blocklist below.
## The list is a floor, not a full profanity filter; extend it if the content grows.
const Factory = preload("res://scripts/level_factory.gd")
const MAX_BOARDS_PER_WORD := 3
const BLOCKED: Array = ["ANAL", "ANUS", "ARSE", "BITCH", "COCK", "CRAP", "CUNT", "DAMN",
    "DICK", "FART", "FUCK", "HELL", "NAZI", "PISS", "PORN", "RAPE", "SHIT", "SLUT",
    "TITS", "TWAT", "WANK", "WHOR",
    "GORE", "BILE", "VILE", "BURP", "BRAT", "OAFS", "NERD", "SPAM", "YEAH", "SCAB", "BLAB"]

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


## Start and goal, sorted so that A->B and B->A share one key.
func _pair_key(board: Dictionary) -> String:
    var ends: Array = [str(board["start"]), str(board["goal"])]
    ends.sort()
    return "%s/%s" % [ends[0], ends[1]]


## Every card, order ignored.
func _set_key(board: Dictionary) -> String:
    var cards: Array = []
    for word in board["words"]:
        cards.append(str(word))
    cards.sort()
    return ",".join(cards)


func _initialize() -> void:
    var pairs: Dictionary = {}
    var sets: Dictionary = {}
    var uses: Dictionary = {}
    var offensive: Array[String] = []
    for index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(index)
        var label: String = "level %d" % (index + 1)

        var pair: String = _pair_key(board)
        expect(not pairs.has(pair), "%s repeats the start/goal pair of level %d (%s)"
            % [label, int(pairs.get(pair, -1)) + 1, pair])
        pairs[pair] = index

        var set_key: String = _set_key(board)
        expect(not sets.has(set_key), "%s offers the same cards as level %d"
            % [label, int(sets.get(set_key, -1)) + 1])
        sets[set_key] = index

        expect(str(board["start"]) != str(board["goal"]), "%s start and goal differ" % label)

        var seen: Dictionary = {}
        var every: Array = board["words"].duplicate()
        every.append(str(board["start"]))
        every.append(str(board["goal"]))
        for word in every:
            var w: String = str(word)
            if BLOCKED.has(w):
                offensive.append("%s:%s" % [label, w])
            if not seen.has(w):
                seen[w] = true
                uses[w] = int(uses.get(w, 0)) + 1

    expect(pairs.size() == Factory.COUNT, "%d distinct start/goal pairs" % pairs.size())
    expect(sets.size() == Factory.COUNT, "%d distinct card sets" % sets.size())
    expect(offensive.is_empty(), "no blocked word on any card or endpoint; found: %s" % ", ".join(offensive))

    # L10 report: words spread over too many boards.
    var heavy: Array = []
    for w in uses.keys():
        if int(uses[w]) > MAX_BOARDS_PER_WORD:
            heavy.append("%s (%d)" % [w, int(uses[w])])
    heavy.sort()
    print("L10 report: %d words appear on more than %d boards: %s"
        % [heavy.size(), MAX_BOARDS_PER_WORD, ", ".join(heavy)])

    print("word ladder level symmetry: %d checks, %d failures, %d distinct pairs, %d distinct card sets"
        % [checks, failures, pairs.size(), sets.size()])
    quit(0 if failures == 0 else 1)
