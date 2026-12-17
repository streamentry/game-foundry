extends SceneTree
## Hints and computer reasons over 300 seeded hands in the real scene. Pass hints are
## three distinct cards from the hand. Play hints are legal. Every reason has at most 16
## words and no exclamation mark. Computer seats get the same checks, and each computer
## turn is played by its own choice, which must be legal for that seat.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const HANDS := 300
const MAX_WORDS := 16
var checks := 0
var failures := 0
var positions := 0
var pass_positions := 0
var play_positions := 0
var computer_positions := 0
var longest := ""
var longest_words := 0
var longest_shown := ""
var longest_shown_words := 0
var families: Dictionary = {}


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
	for p in ["user://hearts_v1.json", "user://hearts_v1.json.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


## Groups a reason by its first three words with card names reduced to "<card>".
func _family(words: PackedStringArray) -> String:
	var out: Array = []
	for w in words.slice(0, 3):
		var is_card := false
		for g in R.GLYPHS:
			is_card = is_card or g in w
		out.append("<card>" if is_card else w)
	return " ".join(out)


func _check_reason(reason: String, where: String) -> void:
	var words: PackedStringArray = reason.split(" ", false)
	positions += 1
	expect(words.size() <= MAX_WORDS, "%s: reason has %d words, the limit is %d: %s" % [where, words.size(), MAX_WORDS, reason])
	expect(not "!" in reason, "%s: reason has an exclamation mark: %s" % [where, reason])
	expect(not reason.strip_edges().is_empty(), "%s: reason is not empty" % where)
	if words.size() > longest_words:
		longest_words = words.size()
		longest = reason
	var fam := _family(words)
	families[fam] = int(families.get(fam, 0)) + 1


func _check_pass_cards(cards: Array, hand: Array, where: String) -> void:
	var seen := {}
	for c in cards:
		seen[c] = true
	expect(cards.size() == R.PASS_COUNT, "%s: three cards are passed (%d)" % [where, cards.size()])
	expect(seen.size() == cards.size(), "%s: the passed cards are distinct" % where)
	for c in cards:
		expect(c in hand, "%s: a passed card is in the hand (%d)" % [where, c])


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = false  # computer turns are played below, one check at a time
	root.add_child(scene)
	for i in 4:
		await process_frame
	for h in HANDS:
		_deal(scene, h)
		_play_hand(scene)
	scene.queue_free()
	await process_frame
	_clean()
	print("hint positions=%d pass=%d play=%d computer=%d hands=%d" % [
		positions, pass_positions, play_positions, computer_positions, HANDS])
	print("longest reason: %d words: %s" % [longest_words, longest])
	print("longest play Why text with its card prefix: %d words: %s" % [longest_shown_words, longest_shown])
	print("reason families (first three words, card names as <card>):")
	var keys: Array = families.keys()
	keys.sort()
	for k in keys:
		print("  %4d  %s" % [families[k], k])
	print("hint checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _deal(scene: Node, h: int) -> void:
	scene.step_timer.stop()
	scene.scores = [0, 0, 0, 0]
	scene.hand_no = 1 + h % 4  # all four passing directions, including hold
	scene.next_seed = 5000 + h
	scene.deal()
	scene.step_timer.stop()


func _play_hand(scene: Node) -> void:
	var guard := 0
	while scene.phase != "hand_end" and scene.phase != "finished" and guard < 200:
		guard += 1
		scene.step_timer.stop()
		if scene.phase == "pass":
			_pass_decision(scene)
		elif scene.phase == "play" and scene.turn == 0:
			_human_decision(scene)
		elif scene.phase == "play":
			_computer_turn(scene, scene.turn)
		elif scene.phase == "trick":
			scene.collect()
		else:
			break
	expect(guard < 200, "a hand finishes within 200 steps")


func _pass_decision(scene: Node) -> void:
	scene.hint()
	pass_positions += 1
	var hand: Array = scene.hands[0].duplicate()
	var picks: Array = scene.pass_pick.duplicate()
	_check_pass_cards(picks, hand, "pass hint")
	var p: Dictionary = AI.choose_pass(hand)
	expect(_same_cards(p["cards"], picks), "the pass hint is the computer's pass choice")
	expect(scene.why_text == p["reason"], "the pass hint shows the pass reason")
	_check_reason(p["reason"], "pass hint")
	for s in [1, 2, 3]:
		var q: Dictionary = AI.choose_pass(scene.hands[s])
		_check_pass_cards(q["cards"], scene.hands[s], "computer seat %d pass" % s)
		_check_reason(q["reason"], "computer seat %d pass" % s)
		computer_positions += 1
	scene.confirm_pass()


func _human_decision(scene: Node) -> void:
	var legal: Array = R.legal(scene.hands[0], scene.trick, scene.broken, scene.first_trick())
	scene.hint()
	play_positions += 1
	var card: int = scene.hint_card
	expect(card in legal, "the play hint is a legal card (%s)" % R.name_card(card))
	var p: Dictionary = AI.choose(scene.context(0))
	expect(p["card"] == card, "the play hint is the computer's choice for you")
	_check_reason(p["reason"], "play hint for you")
	var shown: String = scene.why_text
	expect(shown == p["reason"], "the play hint shows its reason")
	expect(shown.contains(R.name_card(card)) or shown.contains(R.words(card)), "the play reason names the hinted card")
	expect(shown.split(" ", false).size() <= 16, "the shown Why? is at most 16 words")
	var shown_words: int = shown.split(" ", false).size()
	if shown_words > longest_shown_words:
		longest_shown_words = shown_words
		longest_shown = shown
	# Other seats' choices from this same position: reasons checked, cards from their hands.
	# Seats not on turn get a hypothetical choice from their own hand. A seat with no cards left has none.
	for s in [1, 2, 3]:
		if scene.hands[s].is_empty():
			continue
		var q: Dictionary = AI.choose(scene.context(s))
		expect(q["card"] in scene.hands[s], "computer seat %d chooses a card it holds" % s)
		_check_reason(q["reason"], "computer seat %d" % s)
		computer_positions += 1
	scene.play_human(card)


func _computer_turn(scene: Node, seat: int) -> void:
	var ctx: Dictionary = scene.context(seat)
	var p: Dictionary = AI.choose(ctx)
	var legal: Array = R.legal(scene.hands[seat], scene.trick, scene.broken, scene.first_trick())
	expect(p["card"] in legal, "computer seat %d plays a legal card (%s)" % [seat, R.name_card(p["card"])])
	_check_reason(p["reason"], "computer seat %d turn" % seat)
	computer_positions += 1
	scene._play(seat, p["card"])


func _same_cards(a: Array, b: Array) -> bool:
	return JSON.stringify(a) == JSON.stringify(b)
