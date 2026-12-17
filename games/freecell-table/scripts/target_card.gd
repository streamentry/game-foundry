extends "res://scripts/kit/card_face.gd"
## A kit card that also says ", can take it" in its accessibility name while it is a
## destination for the selected card. The name is built here, in the current language, on
## every draw, so the suffix and the card words are translated (I18n.t) in this override.

const I18n = preload("res://scripts/i18n.gd")
const RANK_CAP := {"A": "Ace", "J": "Jack", "Q": "Queen", "K": "King"}
const CARD_SUIT := {"S": "spades", "H": "hearts", "D": "diamonds", "C": "clubs"}

var can_take := false:
	set(v):
		if v == can_take:
			return
		can_take = v
		_update_name()
		queue_redraw()


func _update_name() -> void:
	if face_down:
		accessibility_name = I18n.t("Face-down card")
	else:
		var r: String = I18n.t(RANK_CAP[rank]) if RANK_CAP.has(rank) else rank
		accessibility_name = I18n.t("%s of %s") % [r, I18n.t(CARD_SUIT.get(suit, suit))]
	if can_take:
		accessibility_name += I18n.t(", can take it")
	tooltip_text = accessibility_name
