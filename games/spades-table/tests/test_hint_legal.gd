extends SceneTree
## Hints and computer reasons over 200 seeded hands in the real scene. At every decision
## you make (each bid and each card) the hint is checked: the bid is in range (0 is Nil,
## up to 13), the card is legal by rules.gd, and the Why? text carries the reason. Every
## reason is one calm sentence of at most 16 words, ending with a full stop and with no
## exclamation mark. Computer seats get the same checks at each bid and card they play,
## and each card they play must be legal for them.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const HANDS := 200
const MAX_WORDS := 16
var checks := 0
var failures := 0
var bid_positions := 0
var play_positions := 0
var computer_positions := 0
var longest := ""
var longest_words := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(240.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: hint watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in ["user://spades_v1.json", "user://spades_v1.json.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _check_reason(reason: String, where: String) -> void:
	var words: PackedStringArray = reason.split(" ", false)
	expect(not reason.strip_edges().is_empty(), "%s: reason is not empty" % where)
	expect(words.size() <= MAX_WORDS, "%s: reason has %d words, the limit is %d: %s" % [where, words.size(), MAX_WORDS, reason])
	expect(reason.ends_with("."), "%s: reason ends with a full stop: %s" % [where, reason])
	expect(not "!" in reason, "%s: reason has an exclamation mark: %s" % [where, reason])
	if words.size() > longest_words:
		longest_words = words.size()
		longest = reason


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = false  # computer turns are played below, one decision at a time
	root.add_child(scene)
	for i in 4:
		await process_frame
	for h in HANDS:
		_deal(scene, h)
		_play_hand(scene)
	scene.queue_free()
	await process_frame
	_clean()
	print("hint positions bids=%d plays=%d computer=%d hands=%d" % [bid_positions, play_positions, computer_positions, HANDS])
	print("longest reason: %d words: %s" % [longest_words, longest])
	print("hint checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _deal(scene: Node, h: int) -> void:
	scene.step_timer.stop()
	scene.scores = [0, 0]
	scene.bags = [0, 0]
	scene.next_seed = 5000 + h
	scene.deal()
	scene.step_timer.stop()


func _play_hand(scene: Node) -> void:
	var guard := 0
	while scene.phase != "hand_end" and scene.phase != "finished" and guard < 200:
		guard += 1
		scene.step_timer.stop()
		if scene.phase == "bid" and scene.turn == 0:
			_human_bid(scene)
		elif scene.phase == "bid":
			_computer_bid(scene, scene.turn)
		elif scene.phase == "play" and scene.turn == 0:
			_human_play(scene)
		elif scene.phase == "play":
			_computer_play(scene, scene.turn)
		elif scene.phase == "trick":
			scene.collect()
		else:
			break
	expect(guard < 200, "a hand finishes within 200 steps")


func _human_bid(scene: Node) -> void:
	var hand: Array = scene.hands[0].duplicate()
	var partner_bid: int = scene.bids[R.partner(0)]
	scene.hint()
	bid_positions += 1
	var h: Dictionary = AI.bid_hint(hand, partner_bid)
	expect(scene.bid_pick >= 0 and scene.bid_pick <= 13, "the hinted bid is in range 0 (Nil) to 13 (%d)" % scene.bid_pick)
	expect(scene.bid_pick == h["bid"], "the bid hint is the computer's bid for you")
	var label: String = "Nil" if h["bid"] == 0 else str(h["bid"])
	expect(scene.why_text == "Bid %s. %s" % [label, h["reason"]], "the bid Why? text carries the reason")
	_check_reason(h["reason"], "bid hint for you")
	scene.confirm_bid()


func _computer_bid(scene: Node, seat: int) -> void:
	var hand: Array = scene.hands[seat].duplicate()
	var partner_bid: int = scene.bids[R.partner(seat)]
	var b: int = AI.choose_bid(hand, partner_bid)
	var h: Dictionary = AI.bid_hint(hand, partner_bid)
	expect(b >= 0 and b <= 13, "computer seat %d bids in range (%d)" % [seat, b])
	expect(h["bid"] == b, "computer seat %d's bid agrees with its reason" % seat)
	_check_reason(h["reason"], "computer seat %d bid" % seat)
	computer_positions += 1
	scene.bids[seat] = b
	scene._after_bid(seat)


func _human_play(scene: Node) -> void:
	var legal: Array = R.legal(scene.hands[0], scene.trick, scene.broken)
	scene.hint()
	play_positions += 1
	var card: int = scene.hint_card
	expect(card in legal, "the play hint is a legal card (%s)" % R.name_card(card))
	var p: Dictionary = AI.choose(scene.context(0))
	expect(p["card"] == card, "the play hint is the computer's choice for you")
	_check_reason(p["reason"], "play hint for you")
	expect(scene.why_text == "%s: %s" % [R.name_card(card), p["reason"]], "the play Why? text names the card and its reason")
	# The other seats' choices from this same position: legal for them and explained.
	for s in [1, 2, 3]:
		if scene.hands[s].is_empty():
			continue
		var q: Dictionary = AI.choose(scene.context(s))
		expect(q["card"] in scene.hands[s], "computer seat %d chooses a card it holds" % s)
		expect(q["card"] in R.legal(scene.hands[s], scene.trick, scene.broken), "computer seat %d's choice is legal" % s)
		_check_reason(q["reason"], "computer seat %d" % s)
		computer_positions += 1
	scene.play_human(card)


func _computer_play(scene: Node, seat: int) -> void:
	var p: Dictionary = AI.choose(scene.context(seat))
	var legal: Array = R.legal(scene.hands[seat], scene.trick, scene.broken)
	expect(p["card"] in legal, "computer seat %d plays a legal card (%s)" % [seat, R.name_card(p["card"])])
	_check_reason(p["reason"], "computer seat %d turn" % seat)
	computer_positions += 1
	scene._play(seat, p["card"])
