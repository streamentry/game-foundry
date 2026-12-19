extends VBoxContainer
## Menu page: back to the garden, the gardens list, the full how-to-play text,
## settings and the palette choice. Holds no rules; calls the host's actions.

const Copy = preload("res://scripts/copy.gd")
const Palettes = preload("res://scripts/palettes.gd")
const Rules = preload("res://scripts/dust_rules.gd")
const UiKit = preload("res://scripts/ui_kit.gd")
const Telemetry = preload("res://scripts/telemetry/telemetry.gd")

const PACE_NAMES: Array = ["Slow", "Normal"]

var host: Node
var pace_button: Button
var text_button: Button
var contrast_button: Button
var motion_button: Button
var palette_button: Button
var restart_button: Button
var how_button: Button


func build(owner: Node) -> void:
	host = owner
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)
	add_child(UiKit.button("Back to the garden"))
	(get_child(get_child_count() - 1) as Button).pressed.connect(host.show_page.bind("play"))
	add_child(UiKit.button("Gardens", false))
	(get_child(get_child_count() - 1) as Button).pressed.connect(host.show_page.bind("gardens"))
	how_button = UiKit.button("How to play")
	how_button.pressed.connect(host.show_how_to)
	add_child(how_button)
	restart_button = UiKit.button("")
	restart_button.pressed.connect(host.restart_pressed)
	add_child(restart_button)
	add_child(UiKit.label("Settings", true))
	pace_button = UiKit.button("")
	pace_button.pressed.connect(host.cycle_pace)
	add_child(pace_button)
	text_button = UiKit.button("")
	text_button.pressed.connect(host.cycle_text)
	add_child(text_button)
	contrast_button = UiKit.button("")
	contrast_button.pressed.connect(host.toggle_contrast)
	add_child(contrast_button)
	motion_button = UiKit.button("")
	motion_button.pressed.connect(host.toggle_motion)
	add_child(motion_button)
	palette_button = UiKit.button("")
	palette_button.pressed.connect(host.cycle_palette)
	add_child(palette_button)
	add_child(UiKit.label("Restart takes two taps. Reduce motion turns off the fading animation; ageing and dust are shown at once. Palettes unlock from points banked.", false, true))
	add_child(UiKit.label("There are no sound effects in this build. Progress is saved on this device only, and there is no account. The game sends anonymous usage statistics (you can switch this off below).", false, true))
	# The switch copies the settings buttons' look but sits under the line that points to it.
	var share := Telemetry.switch_after(palette_button)
	if share != null:
		move_child(share, -1)


func refresh() -> void:
	if pace_button == null:
		return
	var progress: Dictionary = host.progress
	var settings: Dictionary = progress["settings"]
	pace_button.text = "Pace: " + PACE_NAMES[int(settings["pace"])]
	text_button.text = "Text size: %d%%" % int(settings["text_percent"])
	contrast_button.text = "Strong contrast: " + ("On" if bool(settings["strong_contrast"]) else "Off")
	motion_button.text = "Reduce motion: " + ("On" if bool(settings["reduce_motion"]) else "Off")
	var unlocked: int = Rules.unlocked_palettes(int(progress["total_banked"])).size()
	restart_button.text = "Tap again to restart this garden" if bool(host.restart_armed) else "Restart this garden"
	palette_button.text = "Palette: %s (%d of %d unlocked)" % [
		Palettes.get_set(int(progress["palette"]))["name"], unlocked, Rules.PALETTE_UNLOCKS.size(),
	]
