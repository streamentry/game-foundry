extends RefCounted
## Brings the partners room to a named state, for tests, tools/qa_shot.gd and the store pictures.
## It plays through the room's own actions, so every state is one a player can reach.

const A = preload("res://scripts/partners/auction.gd")
const Bot = preload("res://scripts/partners/bot.gd")
const Words = preload("res://scripts/partners/words.gd")


static func play(room, until: String, tricks: int = 0) -> void:
	room.instant = true
	for guard in 200:
		if room.st["phase"] == "over" or (room.st["phase"] == until and int(room.st["turn"]) == 0 and room.st["won"][0] + room.st["won"][1] >= tricks) or (room.st["phase"] == "meld" and until == "meld"):
			return
		var hand: Array = room.st["hands"][0]
		match room.st["phase"]:
			"bid": room.call_bid(Bot.choose_bid(hand, 0, room.st))
			"trump": room.call_trump(Bot.choose_trump(hand))
			"meld": room.begin_play()
			"play": room.tap_card(hand.find(Bot.choose_card(hand, 0, room.st)["card"]))


## States for tools/qa_shot.gd and the store pictures. Returns false for a mode that is not ours.
static func mode(room, which: String) -> bool:
	if not which.begins_with("p_"):
		return false
	room.host.show_mode("partners")
	room.instant = true
	room.coach = Words.COACH.size()
	for seed_value in range(3, 400):
		room.host.sheets.close()
		room.rng.seed = seed_value
		room._start(A.new_game(0, room.rng))
		if _reach(room, which.trim_prefix("p_")):
			break
	return true


static func _reach(room, what: String) -> bool:
	match what:
		"bid", "bidhint", "help", "menu":
			if int(room.st["high"]) < 200 or Bot.choose_bid(room.st["hands"][0], 0, room.st) < 200:
				return false
			if what == "bidhint":
				room.hint()
			elif what == "help":
				room.hint()
				room.host.open_help()
			elif what == "menu":
				room.host._open_menu()
			return true
		"trump":
			play(room, "trump")
			return room.st["phase"] == "trump" and int(room.st["turn"]) == 0
		"meld":
			play(room, "meld")
			return room.st["phase"] == "meld" and int(room.st["bidder"]) == 0 and room.st["melds"][0] >= 150 and room.st["meld_lines"][0].size() >= 3
		"play", "hint", "why", "refuse":
			play(room, "play", 3)
			if room.st["phase"] != "play" or room.st["trick"].size() != 3 or A.side(room.st["bidder"]) != 0:
				return false
			var legal := A.legal(room.st["hands"][0], room.st["trick"], room.st["trump"])
			if legal.size() < 2 or legal.size() > 6:
				return false
			if what in ["hint", "why"]:
				room.hint()
			if what == "why":
				room.host.open_help()
			if what == "refuse":
				for i in room.st["hands"][0].size():
					if not room.st["hands"][0][i] in legal:
						room.tap_card(i)
						break
			return true
		"trick":
			play(room, "play", 4)
			return room.st["phase"] == "play" and room.st["trick"].is_empty() and int(room.st["last"].get("points", 0)) >= 30
		"over", "set":
			play(room, "over")
			return bool(room.st["result"]["made"]) == (what == "over") and int(room.st["result"]["side"]) == 0
		"won":
			for hand in 30:
				play(room, "over")
				if int(room.st["result"]["winner"]) >= 0:
					break
				room.next_hand()
			return int(room.st["result"]["winner"]) == 0
	return true
