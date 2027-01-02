extends "res://scripts/sheet.gd"
## About the dice: what the app dice and your own coins are, and the exact recipe that turns
## the number into the code and into every throw, so that anyone can recompute them.


## The recipe, also shown on the "?" sheet. The two lines of text that go into SHA-256 are not
## translated: they are what a person types.
static func recipe(parent: Node) -> void:
	var box := Ui.card(parent, 4)
	box.get_parent().name = "Recipe"
	Ui.text(box, I18n.k("The dice code is the first 8 hex characters of SHA-256 of:"), 18)
	_code(box, "ur-seed:NUMBER")
	Ui.text(box, I18n.k("Throw N, counting from 0, uses SHA-256 of:"), 18)
	_code(box, "ur:NUMBER:N")
	Ui.text(box, I18n.k("Count the 1 bits among the lowest four bits of its first byte."), 18)


static func _code(parent: Node, line: String) -> void:
	var l := Ui.text(parent, line, 19, P.GOLD, true, HORIZONTAL_ALIGNMENT_CENTER)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.text_direction = Control.TEXT_DIRECTION_LTR


func fill() -> void:
	heading.text = I18n.k("About the dice")
	section(I18n.k("App dice"))
	Ui.text(body, I18n.k("One number is drawn before the first move, and every throw of the game follows from it. A short code of the number shows while you play."))
	Ui.text(body, I18n.k("At the end the number and all throws are shown, so you can check them."))
	section(I18n.k("Own coins"))
	Ui.text(body, I18n.k("Throw four coins at the table and tap how many show heads. The app cannot change a throw it does not make."))
	_previous()
	section(I18n.k("Check the app dice"))
	recipe(body)


## The code and number of the last game that is over for good, finished or abandoned, so that
## no game's number is hidden by starting another. Never those of a game still being played.
func last_game() -> Dictionary:
	var game: Dictionary = app.data.get("game", {})
	if not game.is_empty() and int(game["state"]["winner"]) >= 0:
		var coins: Array = game["hand"]
		if not (bool(coins[0]) and bool(coins[1])):
			return {"seed": int(game["seed"]), "code": str(game["code"])}
		return {}
	return app.data.get("previous", {})


func _previous() -> void:
	var last := last_game()
	if last.is_empty():
		return
	section(I18n.k("Previous game"))
	var box := Ui.card(body, 4)
	box.get_parent().name = "Previous"
	var code := Ui.text(box, I18n.t("Dice code %s") % str(last["code"]), 20, P.SHELL, true)
	code.name = "PreviousCode"
	code.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	Ui.text(box, I18n.k("Dice number"), 18, P.SHELL_SOFT)
	var number := Ui.text(box, str(int(last["seed"])), 22, P.GOLD, true)
	number.name = "PreviousNumber"
	number.add_theme_font_override("font", P.number_font())
	number.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	number.text_direction = Control.TEXT_DIRECTION_LTR
