extends SceneTree
## Not a test (no test_ prefix): prints the hands that FIT in bot.gd was fitted to.
## Godot --headless --path games/pinochle-parlor --script res://tests/sim_partner_fit.gd -- <seed> <hands>
const A = preload("res://scripts/partners/auction.gd")
const Bot = preload("res://scripts/partners/bot.gd")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(args[0])
	for i in int(args[1]):
		var st := A.new_game(i % 4, rng)
		var seat := 0
		var top := -1
		for s in 4:
			var v: int = Bot.value(st["hands"][s])["total"]
			if v > top:
				top = v
				seat = s
		var hand: Array = st["hands"][seat]
		var suit := Bot.choose_trump(hand)
		st["phase"] = "trump"
		st["bidder"] = seat
		st["turn"] = seat
		st["high"] = 250
		st = A.start_play(A.name_trump(st, seat, suit))
		var f := Bot.features(hand, suit)
		while st["phase"] == "play":
			var t: int = st["turn"]
			st = A.play(st, t, Bot.choose_card(st["hands"][t], t, st)["card"])
		print("FIT,%d,%d,%d,%d,%d,%d,%d,%d" % [f["length"], f["trump_ace"], f["trump_ten"], f["ace"], f["short"],
			st["taken"][A.side(seat)], st["melds"][seat], st["melds"][(seat + 2) % 4]])
	quit()
