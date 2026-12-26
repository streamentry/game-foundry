extends RefCounted
## The "?" sheet: three illustrated steps, a key of every mark on the board, "Why?" for the last
## hint, and the four words liberty, atari, ko and komi. It closes with one tap and gives focus back.

const HelpArt = preload("res://scripts/help_art.gd")
const I18n = preload("res://scripts/i18n.gd")

const STEPS := [
	["step_take", "Fill the last breath of a group and you take it."],
	["step_count", "When both sides pass, stones and the points only one side surrounds are counted."],
	["step_repeat", "A move may not bring back an earlier position. Play somewhere else first."],
]
const KEY := [
	["black", "Black stone"],
	["white", "White stone, with the lines of its shell"],
	["last", "Small square on a stone: the last move"],
	["one_breath", "Open dot and a notch in the ring: one breath left"],
	["breaths", "Open dots: the breaths of the stone you are about to place"],
	["ring", "Ring round a stone: the stone you are about to place"],
	["dead", "Faded stone with a cross: taken off at the count"],
	["owner_black", "Small black square on an empty point: counted for black"],
	["owner_white", "Small pale square on an empty point: counted for white"],
	["hint", "Dashed ring: the hint"],
	["target", "Triangle on a stone: a stone the position is about"],
]
const WORDS := [
	["Liberty", "An empty point next to a stone. A group's breaths are its liberties."],
	["Atari", "A group with one breath left, so the next move can take it."],
	["Ko", "A repeat of an earlier position, which the rules do not allow."],
	["Komi", "Points given to white for playing second: 6.5, or 0.5 after a head start."],
]

var sheets = null


func _init(s) -> void:
	sheets = s


func open() -> void:
	var host = sheets.host
	var v: VBoxContainer = sheets._sheet("HelpSheet", host.help_btn)
	sheets.help_root = v
	if host.hint_why != "":  # asked for just now, so it comes first
		sheets.heading(v, "Why?", 26)
		sheets.text(v, host.hint_why).name = "WhyLabel"
	sheets.heading(v, "How to play", 26)
	for i in STEPS.size():
		_step(v, str(i + 1), STEPS[i][0], STEPS[i][1])
	sheets.heading(v, "Key")
	for row in KEY:
		_key(v, row[0], row[1])
	sheets.heading(v, "Words")
	for w in WORDS:
		sheets.text(v, "%s: %s" % [I18n.t(w[0]), I18n.t(w[1])], 17)
	var close: Button = sheets.button(v, I18n.t("Close"), sheets.close_and_return, true)
	close.name = "CloseButton"
	sheets.focus_later(close, true)


func _step(v: Control, number: String, kind: String, line: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	row.add_child(_art(kind, Vector2(104, 80)))
	var l: Label = sheets.text(row, "%s. %s" % [number, I18n.t(line)])
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _key(v: Control, kind: String, line: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.accessibility_name = I18n.t(line)
	row.add_to_group("help_key")
	v.add_child(row)
	row.add_child(_art(kind, Vector2(48, 44)))
	var l: Label = sheets.text(row, I18n.t(line))
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _art(kind: String, dims: Vector2) -> Control:
	var a := HelpArt.new()
	a.kind = kind
	a.pal = sheets.pal
	a.custom_minimum_size = dims
	a.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return a
