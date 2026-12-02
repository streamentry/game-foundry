extends VBoxContainer
## Garden list: passed gardens can be replayed, the next one is open, the rest are locked.

const Gardens = preload("res://scripts/gardens.gd")
const UiKit = preload("res://scripts/ui_kit.gd")
const Progress = preload("res://scripts/progress.gd")
const GROUP_SIZE: int = 10

var host: Node
var buttons: Array = []
var summary: Label


func build(owner: Node) -> void:
	host = owner
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)
	var back := UiKit.button("Back to the garden")
	back.pressed.connect(host.show_page.bind("play"))
	add_child(back)
	add_child(UiKit.label("Gardens", true))
	summary = UiKit.label("")
	add_child(summary)
	add_child(UiKit.label("Pass a garden to open the next one. Points banked from every garden unlock palettes. Passed gardens can be played again.", false, true))
	var list := UiKit.column(8)
	add_child(list)
	for index in range(Gardens.count()):
		if index % GROUP_SIZE == 0:
			var stage: int = index / GROUP_SIZE
			var first: int = index + 1
			var last: int = mini(index + GROUP_SIZE, Gardens.count())
			list.add_child(UiKit.label("%s · gardens %d–%d" % [Gardens.stage_name(stage), first, last], true))
			list.add_child(UiKit.label(Gardens.stage_note(stage), false, true))
		var entry := UiKit.button("")
		entry.pressed.connect(host.open_garden.bind(index))
		list.add_child(entry)
		buttons.append(entry)


func refresh() -> void:
	if summary == null:
		return
	var progress: Dictionary = host.progress
	var passed: int = int(progress["passed"])
	var unlocked: int = Progress.unlocked_count(progress)
	summary.text = "Passed %d of %d gardens." % [passed, Gardens.count()]
	for index in range(buttons.size()):
		var garden: Dictionary = Gardens.garden(index)
		var button: Button = buttons[index]
		var title: String = String(garden["title"])
		if index < passed:
			button.text = "%d · %s · %s · target %d · passed" % [index + 1, title, garden["size"], int(garden["target"])]
			button.disabled = false
		elif index < unlocked:
			button.text = "%d · %s · %s · target %d · open" % [index + 1, title, garden["size"], int(garden["target"])]
			button.disabled = false
		else:
			button.text = "%d · %s · locked" % [index + 1, title]
			button.disabled = true
