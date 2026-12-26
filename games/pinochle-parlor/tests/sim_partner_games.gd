extends SceneTree
## Not a test: self-play figures for the review log.
## Godot --headless --path games/pinochle-parlor --script res://tests/sim_partner_games.gd -- <seed> <games>
const A = preload("res://scripts/partners/auction.gd")
const Bot = preload("res://scripts/partners/bot.gd")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(args[0])
	for g in int(args[1]):
		var st := A.new_game(g % 4, rng)
		while true:
			while st["phase"] != "over":
				var t: int = st["turn"]
				match st["phase"]:
					"bid": st = A.bid(st, t, Bot.choose_bid(st["hands"][t], t, st))
					"trump": st = A.name_trump(st, t, Bot.choose_trump(st["hands"][t]))
					"meld": st = A.start_play(st)
					"play": st = A.play(st, t, Bot.choose_card(st["hands"][t], t, st)["card"])
			print("HAND,%d,%d,%d,%d" % [st["high"], int(st["result"]["made"]), int(st.get("forced", false)), st["bidder"]])
			if int(st["result"]["winner"]) >= 0 or int(st["hand_no"]) > 60:
				print("GAME,%d,%d" % [st["hand_no"], st["result"]["winner"]])
				break
			st = A.deal(st, rng)
	quit()
