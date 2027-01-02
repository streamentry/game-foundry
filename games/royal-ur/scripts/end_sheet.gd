extends "res://scripts/sheet.gd"
## The end of a game: who won, how often each total came up for each side in this game, and,
## for app dice, the code, the number behind it and every throw, ready to be checked.

const Art = preload("res://scripts/art.gd")
const Words = preload("res://scripts/words.gd")
const Ledger = preload("res://scripts/ledger.gd")
const PlayScreen = preload("res://scripts/play_screen.gd")
const DiceSheet = preload("res://scripts/dice_sheet.gd")

const Display = preload("res://scripts/kit/display.gd")


func fill() -> void:
	var game: Dictionary = app.data["game"]
	var state: Dictionary = game["state"]
	var level := int(game["level"])
	var winner := int(state["winner"])
	heading.text = PlayScreen.win_line(winner, level)
	heading.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED

	var crest := Ui.picture(body, Vector2(132, 132), func(c: Control) -> void:
		var m := c.size / 2.0
		Art.bloom(c, m, 78.0, 1.0)
		Art.piece(c, m, 27.0, winner))
	crest.name = "Crest"

	var buttons := Ui.row(body, 8)
	var again := Ui.button(buttons, I18n.k("Play again"), "primary", 21)
	again.name = "AgainButton"
	again.pressed.connect(func() -> void: app.new_game())
	var menu := Ui.button(buttons, I18n.k("Menu"), "plain")
	menu.name = "MenuButton"
	menu.size_flags_stretch_ratio = 0.6
	menu.pressed.connect(func() -> void: app.open_sheet("home"))

	section(I18n.k("This game"))
	_counts(Ledger.game_counts(state), level)

	var coins: Array = game["hand"]
	if bool(coins[0]) and bool(coins[1]):
		Ui.text(body, I18n.k("Every throw was made with your own coins, so there is no dice number."))
		return
	var seed_value := int(game["seed"])
	var box := Ui.card(body, 4)
	box.get_parent().name = "Seed"
	var code := Ui.text(box, I18n.t("Dice code %s") % str(game["code"]), 20, P.SHELL, true)
	code.name = "EndCode"
	code.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	Ui.text(box, I18n.k("Dice number"), 18, P.SHELL_SOFT)
	var number := Ui.text(box, str(seed_value), 22, P.GOLD, true)
	number.name = "Number"
	number.add_theme_font_override("font", P.number_font())
	number.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	number.text_direction = Control.TEXT_DIRECTION_LTR
	var copy := Ui.button(box, I18n.k("Copy number and throws"), "plain")
	copy.name = "CopyButton"
	copy.pressed.connect(func() -> void:
		app.copy_text.call(record_text(seed_value, str(game["code"]), state["history"], coins))
		copy.text = I18n.k("Copied"))

	section(I18n.k("Every throw"))
	_throws(state["history"], coins)
	section(I18n.k("Check the app dice"))
	DiceSheet.recipe(body)


## What the copy button puts on the clipboard: plain facts, not translated. The code, the
## number, the recipe in one line, and every throw with the side that made it.
static func record_text(seed_value: int, code_said: String, history: Array, coins: Array) -> String:
	var lines := PackedStringArray([
		"dice code %s" % code_said,
		"number %d" % seed_value,
		"code = first 8 hex of SHA-256(\"ur-seed:%d\"); throw N = count of 1 bits in the low 4 bits of byte 0 of SHA-256(\"ur:%d:N\")" % [seed_value, seed_value],
	])
	for i in history.size():
		var entry: Dictionary = history[i]
		var side := int(entry["side"])
		lines.append("%d: %d %s%s" % [i, int(entry["throw"]), "ivory" if side == 0 else "stone", " (by hand)" if bool(coins[side]) else ""])
	return "\n".join(lines)


## One row per side: the side's disc, then how often it threw 0, 1, 2, 3 and 4.
func _counts(counts: Array, level: int) -> void:
	var box := Ui.card(body, 4)
	box.get_parent().name = "Counts"
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 4)
	box.add_child(grid)
	var corner := Ui.text(grid, I18n.k("Total"), 17, P.SHELL_SOFT)
	corner.autowrap_mode = TextServer.AUTOWRAP_OFF
	for total in 5:
		_number(grid, str(total), P.SHELL_SOFT)
	for side in 2:
		var line := Ui.row(grid, 4)
		var disc := Ui.picture(line, Vector2(26, 26), func(c: Control) -> void: Art.piece(c, c.size / 2.0, 11.0, side))
		disc.accessibility_name = Words.side_name(side, level)
		for total in 5:
			_number(grid, str(int(counts[side][total])), P.SHELL).name = "Game%d_%d" % [side, total]


func _number(grid: GridContainer, value: String, colour: Color) -> Label:
	var l := Ui.text(grid, value, 20, colour, true, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_font_override("font", P.number_font())
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	return l


## Every throw in order, "N: total" with the thrower's disc; N counts from 0 as in the recipe.
## A star marks a throw made with coins by hand.
func _throws(history: Array, coins: Array) -> void:
	var grid := GridContainer.new()
	grid.name = "Throws"
	grid.columns = 3 if Display.large_text else 4
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 4)
	body.add_child(grid)
	var by_hand := false
	for i in history.size():
		var entry: Dictionary = history[i]
		var side := int(entry["side"])
		var hand := bool(coins[side])
		by_hand = by_hand or hand
		var line := Ui.row(grid, 4)
		line.name = "Throw%d" % i
		Ui.picture(line, Vector2(18, 18), func(c: Control) -> void: Art.piece(c, c.size / 2.0, 8.0, side))
		var said := Ui.text(line, "%d: %d%s" % [i, int(entry["throw"]), " *" if hand else ""], 17)
		said.name = "Said"
		said.autowrap_mode = TextServer.AUTOWRAP_OFF
		said.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		# "N: total" reads left to right in every language, as the recipe counts.
		said.text_direction = Control.TEXT_DIRECTION_LTR
	if by_hand:
		Ui.text(body, I18n.k("* thrown by hand"), 17, P.SHELL_SOFT)
