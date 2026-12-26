extends RefCounted
## The shelf of small positions: six chapters of ten, a tick on each solved one, a Next button that
## goes to the first unsolved position. Opened from the menu; a position opens on the play screen.

const Problems = preload("res://scripts/problems.gd")
const Words = preload("res://scripts/words.gd")
const Tick = preload("res://scripts/tick.gd")
const Look = preload("res://scripts/kit/skin.gd")
const I18n = preload("res://scripts/i18n.gd")

var sheets = null


func _init(s) -> void:
	sheets = s


func open() -> void:
	var host = sheets.host
	var v: VBoxContainer = sheets._sheet("PositionShelf", host.menu_btn)
	sheets.heading(v, "Small positions", 26)
	sheets.text(v, I18n.t("Sixty positions in six chapters. Each has one first move that works. Choose any order."), 16)
	var next: Button = sheets.button(v, I18n.t("Next"), func() -> void: host.open_position(_next_index(host)), true)
	next.name = "ShelfNext"
	for ch in Problems.CHAPTERS.size():
		var idx := _of_chapter(ch)
		sheets.heading(v, Problems.CHAPTERS[ch], 20)
		if not idx.is_empty():
			sheets.text(v, Words.goal(idx[0]), 16)
		var grid := GridContainer.new()
		grid.columns = 5
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 8)
		v.add_child(grid)
		for k in idx.size():
			_tile(grid, host, idx[k], k + 1)
	var close: Button = sheets.button(v, I18n.t("Close"), func() -> void: sheets.open_menu("MillPositions"), true)
	close.name = "CloseButton"
	sheets.focus_later(next)


func _tile(grid: Control, host, i: int, number: int) -> void:
	var solved: bool = i in host.data["solved"]
	var b: Button = sheets.button(grid, str(number), func() -> void: host.open_position(i), false, false)
	b.custom_minimum_size = Vector2(50, 50)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.accessibility_name = I18n.t("Position %d") % number if not solved else I18n.t("Position %d, solved") % number
	b.name = "Position%d" % i
	if solved:
		b.icon = Tick.texture(sheets.pal["on_leaf"])
		b.add_theme_stylebox_override("normal", _solid_box(sheets.pal["leaf"]))
		b.add_theme_stylebox_override("hover", _solid_box(sheets.pal["leaf"]))
		b.add_theme_color_override("font_color", sheets.pal["on_leaf"])


func _next_index(host) -> int:
	var i: int = host.pos_play.next_unsolved()
	return i if i >= 0 else 0


func _of_chapter(ch: int) -> Array:
	var out: Array = []
	for i in Problems.count():
		if Problems.chapter_of(i) == ch:
			out.append(i)
	return out


func _solid_box(fill: Color) -> StyleBoxFlat:
	return Look.box(fill, 26, sheets.pal["ink"], 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(12, 6, 12, 6))
