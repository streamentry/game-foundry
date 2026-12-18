extends "res://scripts/kit/card_face.gd"
## A kit card that names itself in the current language, and says ", pairs with it" while it
## is a free partner of the selected card. main.gd sets card_text (for example "Seven of
## spades") on every new face; the kit redraws and renames the card, so the name is rebuilt here.

const I18n = preload("res://scripts/i18n.gd")

var card_text := "":  # the translated card name, set by main.gd
	set(v):
		card_text = v
		_update_name()
var pairs := false:
	set(v):
		if v == pairs:
			return
		pairs = v
		_update_name()
		queue_redraw()


func _update_name() -> void:
	accessibility_name = I18n.t("Face-down card") if face_down else card_text
	if pairs:
		accessibility_name += I18n.t(", pairs with it")
	tooltip_text = accessibility_name
