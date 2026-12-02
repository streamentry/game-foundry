extends SceneTree
const R = preload("res://scripts/rules.gd")
const ROUNDS = 500
const MAX_TURNS = 16
var failures = 0
func check(ok: bool, description: String) -> void:
    if not ok:
        push_error(description)
        failures += 1
# Hands, table, deck and both captured piles must together hold each id 0..47 exactly once.
func _conserved(hands: Array, table: Array, deck: Array, taken: Array) -> bool:
    var all: Array = []
    for h in hands:
        all.append_array(h)
    all.append_array(table)
    all.append_array(deck)
    for t in taken:
        all.append_array(t)
    all.sort()
    return all == R.deck()
# Shuffle and deal until the table is a valid deal; returns the full shuffled deck or [] on failure.
func _deal() -> Array:
    for _attempt in range(100):
        var d: Array = R.deck()
        d.shuffle()
        if R.valid_deal(d.slice(16, 24)):
            return d
    return []
# Captures one card and returns the pile; asserts the capture succeeded and only took cards of the played month.
func _capture_step(card: int, table: Array, pile: Array) -> void:
    var before_size: int = pile.size()
    var choice: int = R.choose_match(card, table)
    check(R.capture(card, table, pile, choice), "capture of card %d returned true" % card)
    var month: int = R.CARDS[card]["month"]
    for x in pile.slice(before_size):
        check(R.CARDS[x]["month"] == month, "card %d captured card %d from another month" % [card, x])
func _check_yaku(pile: Array) -> void:
    var y: Dictionary = R.yaku(pile)
    var pts: int = y["points"]
    var sets: Array = y["sets"]
    check(pts >= 0, "yaku points never negative")
    check((pts > 0) == (not sets.is_empty()), "yaku points > 0 exactly when sets non-empty")
    check((pts == 0) == sets.is_empty(), "yaku sets empty exactly when points zero")
func _play_round(round_seed: int) -> void:
    seed(round_seed)
    var d: Array = _deal()
    check(not d.is_empty(), "round %d found a valid deal" % round_seed)
    if d.is_empty():
        return
    var hands: Array = [d.slice(0, 8), d.slice(8, 16)]
    var table: Array = d.slice(16, 24)
    var deck: Array = d.slice(24, 48)
    var taken: Array = [[], []]
    var turn: int = 0
    while turn < MAX_TURNS and not (hands[0].is_empty() and hands[1].is_empty()):
        var p: int = turn % 2
        turn += 1
        var hand: Array = hands[p]
        if hand.is_empty():
            check(false, "round %d player %d ran out of cards early" % [round_seed, p])
            continue
        var card: int = R.choose_card(hand, table)
        check(hand.has(card), "round %d chose a card from the hand" % round_seed)
        hand.erase(card)
        _capture_step(card, table, taken[p])
        if not deck.is_empty():
            var drawn: int = deck.pop_front()
            _capture_step(drawn, table, taken[p])
        check(_conserved(hands, table, deck, taken), "round %d turn %d conserves all 48 cards" % [round_seed, turn])
        _check_yaku(taken[0])
        _check_yaku(taken[1])
    check(hands[0].is_empty() and hands[1].is_empty(), "round %d ended within %d turns" % [round_seed, MAX_TURNS])
func _initialize() -> void:
    for i in range(ROUNDS):
        _play_round(i)
    print("Failures: ",failures)
    quit(0 if failures == 0 else 1)
