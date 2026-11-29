extends VBoxContainer
## Garden list: passed gardens can be replayed, the next one is open, the rest are locked.

const Gardens = preload("res://scripts/gardens.gd")
const UiKit = preload("res://scripts/ui_kit.gd")
const Progress = preload("res://scripts/progress.gd")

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
		if index < passed:
			button.text = "%s · %s · target %d · passed" % [garden["name"], garden["size"], int(garden["target"])]
			button.disabled = false
		elif index < unlocked:
			button.text = "%s · %s · target %d · open" % [garden["name"], garden["size"], int(garden["target"])]
			button.disabled = false
		else:
			button.text = "%s · locked" % garden["name"]
			button.disabled = true
