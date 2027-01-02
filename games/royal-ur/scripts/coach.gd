extends RefCounted
## The first-game coach: three lines that follow the real actions (throw, choose a piece,
## confirm the move). It never touches the dice. The person's first move ends it, and so does
## Skip. data.settings.coach is 0 while it teaches.

const I18n = preload("res://scripts/i18n.gd")

const DONE := 3


## True while the coach is teaching and it is a person's turn to act.
static func active(flow: Node) -> bool:
	if not flow.has_game() or int(flow.data["settings"].get("coach", 0)) != 0:
		return false
	return flow.phase() in ["throw", "value", "choose"] and not flow.computer_to_act()


## The step the person is on: 1 throw, 2 choose, 3 confirm.
static func step(flow: Node) -> int:
	if flow.phase() != "choose":
		return 1
	return 2 if flow.chosen < 0 else 3


static func line(flow: Node) -> String:
	match step(flow):
		1:
			# Against the computer the first line also says which pieces are the person's.
			var alone: bool = flow.level() >= 0
			if flow.phase() == "value":
				return I18n.t("1 of 3. You are ivory, on the left. Tap how many of your coins show heads.") if alone \
					else I18n.t("1 of 3. Tap how many of your coins show heads.")
			return I18n.t("1 of 3. You are ivory, on the left. Tap Throw.") if alone else I18n.t("1 of 3. Tap Throw.")
		2:
			return I18n.t("2 of 3. Tap a gold-ringed piece.")
	return I18n.t("3 of 3. Tap again to move.")


static func finish(data: Dictionary) -> void:
	data["settings"]["coach"] = DONE
