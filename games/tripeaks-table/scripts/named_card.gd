extends "res://scripts/kit/card_face.gd"
## A kit card that names itself in the player's language. main.gd sets card_text (for example
## "7 of spades"); the kit renames a card whenever it turns over, so the name is rebuilt here.

const I18n = preload("res://scripts/i18n.gd")

var card_text := "":
	set(v):
		card_text = v
		_update_name()


func _update_name() -> void:
	accessibility_name = I18n.t("Face-down card") if face_down else card_text
	tooltip_text = accessibility_name
