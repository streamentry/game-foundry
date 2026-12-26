extends RefCounted
## The shelf of Mill problems: 48 small positions in four chapters, opened from the menu.
## Solved ones are ticked, never by colour alone. Built from the parts in sheets.gd.

const Problems = preload("res://scripts/problems.gd")
const I18n = preload("res://scripts/i18n.gd")

const COLUMNS := 4
const EXPLAIN := "You are pale and move first. One first step lets you close a mill in time, whatever the other side does."

var sheets = null


func _init(s) -> void:
	sheets = s


func open() -> void:
	var host = sheets.host
	var v: VBoxContainer = sheets._sheet("ProblemShelf", host.menu_btn)
	sheets._heading(v, "Mill problems", 26)
	sheets._text(v, I18n.t(EXPLAIN))
	var solved: Array = host.data["solved"]
	sheets._text(v, I18n.t("Solved: %d of %d") % [solved.size(), Problems.count()]).name = "SolvedLine"
	var next: Button = _next_button(v, host)
	for c in Problems.CHAPTERS.size():
		sheets._heading(v, Problems.CHAPTERS[c], 20)
		var grid := GridContainer.new()  # three even rows, whatever is ticked
		grid.columns = COLUMNS
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 8)
		v.add_child(grid)
		for k in Problems.PER_CHAPTER:
			_number(grid, host, c * Problems.PER_CHAPTER + k, solved)
	var close: Button = sheets._button(v, I18n.t("Close"), func() -> void: sheets.open_menu("MillProblems"), true)
	close.name = "CloseButton"
	sheets._focus_later(next if next != null else close)


## The first unsolved problem; when all are solved a line says so and there is no button.
func _next_button(v: VBoxContainer, host) -> Button:
	var j: int = host.problems.next_unsolved(-1)
	if j < 0:
		sheets._heading(v, "All problems solved.").name = "AllSolved"
		return null
	var b: Button = sheets._button(v, I18n.t("Next problem"), func() -> void: host.problems.open(j), true)
	b.name = "NextProblem"
	return b


func _number(grid: Control, host, idx: int, solved: Array) -> void:
	var on: bool = solved.has(idx)
	var n := idx + 1
	var b: Button = sheets._button(grid, str(n), func() -> void: host.problems.open(idx), false, on)
	b.name = "Problem_%d" % idx
	b.custom_minimum_size = Vector2(48, 48)
	b.add_theme_font_override("font", host.f_num)
	b.accessibility_name = (I18n.t("Problem %d, solved") % n) if on else (I18n.t("Problem %d") % n)
