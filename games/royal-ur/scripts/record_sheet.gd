extends "res://scripts/sheet.gd"
## The dice record: for each side, how often each total from 0 to 4 has come up (app throws
## and hand throws apart) next to what four two-sided dice give on average, and the games won
## and lost against each computer player.

const Art = preload("res://scripts/art.gd")
const Words = preload("res://scripts/words.gd")
const Rules = preload("res://scripts/rules.gd")


func fill() -> void:
	heading.text = I18n.k("Dice record")
	Ui.text(body, I18n.k("How often each total came up. Average is what four two-sided dice give."), 18, P.SHELL_SOFT)
	var counts: Dictionary = app.data["counts"]
	for side in 2:
		side_table(body, side, [counts["app"][side], counts["hand"][side]], [I18n.k("App"), I18n.k("Coins")], true)
	section(I18n.k("Games against the computer"))
	var record: Dictionary = app.data["record"]
	var box := Ui.card(body)
	box.get_parent().name = "Record"
	for level in 3:
		var line := Ui.text(box, I18n.t("%s: won %d, lost %d") % [Words.level_name(level), int(record["won"][level]), int(record["lost"][level])])
		line.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED


## One side's counts: the five totals across, then a line for each list in `columns` under its
## name, and the average. Five narrow columns of numbers hold in every language, where a column
## for each name would not. The side is shown by its disc as well as its name.
static func side_table(parent: Node, side: int, columns: Array, names: Array, with_average: bool) -> void:
	var box := Ui.card(parent, 4)
	box.get_parent().name = "Side%d" % side
	var head := Ui.row(box, 8)
	Ui.picture(head, Vector2(28, 28), func(c: Control) -> void: Art.piece(c, c.size / 2.0, 12.0, side))
	Ui.title(head, I18n.k("Ivory") if side == 0 else I18n.k("Stone"), 20)
	Ui.text(box, I18n.k("Total"), 17, P.SHELL_SOFT)
	var totals := _line(box)
	for total in 5:
		_cell(totals, str(total), P.SHELL, true).name = "Total%d" % total
	for i in columns.size():
		var sum := 0
		for n in columns[i]:
			sum += int(n)
		var named := Ui.row(box, 6)
		Ui.text(named, names[i], 17, P.SHELL_SOFT)
		var all := Ui.text(named, I18n.k("All"), 17, P.SHELL_SOFT, false, HORIZONTAL_ALIGNMENT_RIGHT)
		all.autowrap_mode = TextServer.AUTOWRAP_OFF
		all.size_flags_horizontal = Control.SIZE_SHRINK_END
		_cell(named, str(sum), P.SHELL, false).size_flags_horizontal = Control.SIZE_SHRINK_END
		var line := _line(box)
		for total in 5:
			_cell(line, str(int(columns[i][total])), P.SHELL, false).name = "Count%d_%d" % [i, total]
		# What four two-sided dice give on average from this many throws.
		if with_average and (sum > 0 or i == 0):
			Ui.text(box, I18n.k("Average"), 17, P.SHELL_SOFT)
			var expected := _line(box)
			for total in 5:
				_cell(expected, amount(sum * Rules.WEIGHTS[total] / 16.0), P.SHELL_SOFT, false).name = "Average%d_%d" % [i, total]


## A count with at most one decimal, with the language's decimal mark (18.5 or 18,5).
static func amount(x: float) -> String:
	if is_equal_approx(x, roundf(x)):
		return str(int(roundf(x)))
	var said := "%.1f" % x
	var locale := TranslationServer.get_locale()
	return said if locale in I18n.DECIMAL_POINT or locale.get_slice("_", 0) in I18n.DECIMAL_POINT else said.replace(".", ",")


## A line of five equal columns, totals read from the start of the line.
static func _line(parent: Node) -> HBoxContainer:
	return Ui.row(parent, 2)


static func _cell(line: Container, value: String, colour: Color, big: bool) -> Label:
	var l := Ui.text(line, value, 20 if big else 18, colour, big, HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.custom_minimum_size.x = 30.0
	if big:
		l.add_theme_font_override("font", P.number_font())
	return l
