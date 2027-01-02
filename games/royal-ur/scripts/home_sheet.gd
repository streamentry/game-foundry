extends "res://scripts/sheet.gd"
## Home: who plays, whose dice, how many pieces, the middle rosette switch, the ways to
## Settings, the dice record and "About the dice", and "Start game" always in reach below, with
## a line saying that the choices are for the next game.
## The choices are saved as made.

## Set after the first press of "Start game" while a game is in progress.
var armed := false
var start_btn: Button
var _sides: Array[Label] = []


func setup() -> Dictionary:
	return app.data["setup"]


func fill() -> void:
	heading.text = I18n.k("Royal Game of Ur")
	_sides = []
	section(I18n.k("Against the computer"))
	var group := ButtonGroup.new()
	var strength := Ui.flow(body)
	for entry: Array in [[0, I18n.k("Easy")], [1, I18n.k("Steady")], [2, I18n.k("Sharp")]]:
		_player(strength, group, entry[0], entry[1]).autowrap_mode = TextServer.AUTOWRAP_OFF
	_player(Ui.row(body), group, -1, I18n.k("Two people, one phone"))

	for side in 2:
		var l := section("")
		_sides.append(l)
		var line := Ui.flow(body)
		var pair := ButtonGroup.new()
		for coins in [false, true]:
			var c := Ui.choice(line, I18n.k("Own coins") if coins else I18n.k("App dice"), bool(setup()["hand"][side]) == coins)
			c.name = ("Coins%d" if coins else "App%d") % side
			c.autowrap_mode = TextServer.AUTOWRAP_OFF
			c.button_group = pair
			c.toggled.connect(func(on: bool) -> void:
				if on:
					setup()["hand"][side] = coins
					_disarm()
					app.save_data())
	_label_sides()

	section(I18n.k("Pieces each"))
	var count := Ui.row(body, 8)
	var sizes := ButtonGroup.new()
	for n in [7, 5]:
		var b := Ui.choice(count, str(n), int(setup()["pieces"]) == n, 22)
		b.name = "Pieces%d" % n
		b.button_group = sizes
		b.toggled.connect(func(on: bool) -> void:
			if on:
				setup()["pieces"] = n
				_disarm()
				app.save_data())
	var safe := Ui.switch(body, I18n.k("Middle rosette is safe"), bool(setup()["safe_middle"]))
	safe.name = "SafeSwitch"
	safe.toggled.connect(func(on: bool) -> void:
		setup()["safe_middle"] = on
		_disarm()
		app.save_data())

	Ui.gap(body, 2)
	var links := Ui.flow(body)
	var settings := Ui.button(links, I18n.k("Settings"))
	settings.name = "SettingsButton"
	settings.autowrap_mode = TextServer.AUTOWRAP_OFF
	settings.pressed.connect(func() -> void: app.open_sheet("settings"))
	var record := Ui.button(links, I18n.k("Dice record"))
	record.name = "RecordButton"
	record.autowrap_mode = TextServer.AUTOWRAP_OFF
	record.pressed.connect(func() -> void: app.open_sheet("record"))
	var about := Ui.button(body, I18n.k("About the dice"))
	about.name = "AboutButton"
	about.pressed.connect(func() -> void: app.open_sheet("about"))

	var note := Ui.text(footer, I18n.k("These apply to the next game."), 16, P.SHELL_SOFT, false, HORIZONTAL_ALIGNMENT_CENTER)
	note.name = "NextNote"
	start_btn = Ui.button(footer, I18n.k("Start game"), "primary", 22)
	start_btn.name = "StartButton"
	start_btn.custom_minimum_size.y = 56.0
	start_btn.pressed.connect(_start)


## One choice of who plays: a computer player (0..2) or two people (-1).
func _player(parent: Node, group: ButtonGroup, level: int, words: String) -> Button:
	var b := Ui.choice(parent, words, int(setup()["level"]) == level)
	b.name = "Level%d" % level if level >= 0 else "TwoPeople"
	b.button_group = group
	b.toggled.connect(func(on: bool) -> void:
		if on:
			setup()["level"] = level
			_label_sides()
			_disarm()
			app.save_data())
	return b


func _label_sides() -> void:
	var two := int(setup()["level"]) < 0
	if _sides.size() == 2:
		_sides[0].text = I18n.k("Ivory's dice") if two else I18n.k("Your dice")
		_sides[1].text = I18n.k("Stone's dice") if two else I18n.k("Computer's dice")


func _disarm() -> void:
	if armed:
		armed = false
		start_btn.text = I18n.k("Start game")


## A game in progress is only thrown away on a second press.
func _start() -> void:
	if app.game_in_progress() and not armed:
		armed = true
		start_btn.text = I18n.k("Tap again to end this game")
		shown.emit()
		return
	app.new_game()
