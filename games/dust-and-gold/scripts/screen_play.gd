extends GridContainer
## The garden page: board, status chips, tile picker and Sweep. Portrait stacks the board above
## the controls; landscape puts them side by side. Board is in group "board"; the chips,
## tile picker and Sweep are in group "primary". Restart and How to play live in the Menu.
## Reads the host's state and calls its actions; it holds no rules of its own.

const Rules = preload("res://scripts/dust_rules.gd")
const GardenRun = preload("res://scripts/garden_run.gd")
const Gardens = preload("res://scripts/gardens.gd")
const Progress = preload("res://scripts/progress.gd")
const Palettes = preload("res://scripts/palettes.gd")
const Copy = preload("res://scripts/copy.gd")
const UiKit = preload("res://scripts/ui_kit.gd")
const UiTheme = preload("res://scripts/ui_theme.gd")
const BoardView = preload("res://scripts/board_view.gd")
const StatusChips = preload("res://scripts/status_chips.gd")

const KIND_NAMES: Array = ["Stone", "Reed", "Pool"]
const PACE_SPEEDS: Array = [1.2, 3.0]
## Chip order: garden, beauty, peak, banked, placements left, dust.
const CHIP_SHAPES: Array = [5, 0, 1, 2, 3, 4]

var host: Node
var board: BoardView
var primary: VBoxContainer
var chips: StatusChips
var kind_buttons: Array = []
var sweep_button: Button
var undo_button: Button
var status_label: Label
var hint_label: Label
var fades: Array = []
var shown_key: String = ""


func build(owner: Node) -> void:
	host = owner
	columns = 1
	add_theme_constant_override("h_separation", 16)
	add_theme_constant_override("v_separation", 12)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL

	board = BoardView.new()
	board.cell_pressed.connect(host.place_at)
	add_child(board)

	var right := UiKit.column(8)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(right)

	primary = UiKit.column(8)
	right.add_child(primary)
	chips = StatusChips.new()
	chips.add_to_group("primary")
	chips.build([
		[CHIP_SHAPES[0], "Garden 1/60"], [CHIP_SHAPES[1], "Beauty 0"], [CHIP_SHAPES[2], "Peak 0"],
		[CHIP_SHAPES[3], "Banked 0/0"], [CHIP_SHAPES[4], "Left 0"], [CHIP_SHAPES[5], "Dust 0/0"],
	])
	primary.add_child(chips)
	var tiles := UiKit.flow(8)
	primary.add_child(tiles)
	for index in range(KIND_NAMES.size()):
		var tile := UiKit.button(KIND_NAMES[index], false)
		tile.add_to_group("primary")
		tile.pressed.connect(host.select_kind.bind(index + 1))
		tiles.add_child(tile)
		kind_buttons.append(tile)
	undo_button = UiKit.button(Copy.UNDO_LABEL, false)
	undo_button.add_to_group("primary")
	undo_button.pressed.connect(host.undo_pressed)
	## Undo shares a row with Sweep so it never adds a row of its own (landscape phones are short).
	var actions := UiKit.flow(8)
	primary.add_child(actions)
	actions.add_child(undo_button)
	sweep_button = UiKit.button("Sweep garden")
	sweep_button.add_to_group("primary")
	sweep_button.pressed.connect(host.sweep_pressed)
	actions.add_child(sweep_button)

	status_label = UiKit.label("")
	right.add_child(status_label)
	hint_label = UiKit.label("")
	right.add_child(hint_label)
	set_process(true)


## While the first-run overlay is open, the controls behind it are hidden so nothing can be tapped through it.
func set_controls_shown(shown: bool) -> void:
	for tile in kind_buttons:
		(tile as Button).visible = shown
	undo_button.visible = shown
	sweep_button.visible = shown


## The smallest size the controls can take; the layout uses it to size the board.
func primary_min_size() -> Vector2:
	return primary.get_combined_minimum_size()


func set_layout(landscape: bool, side: float) -> void:
	columns = 2 if landscape else 1
	board.custom_minimum_size = Vector2(side, side)


func refresh() -> void:
	if board == null:
		return
	var progress: Dictionary = host.progress
	var run: Dictionary = progress["run"]
	var state: Dictionary = run["board"]
	var key: String = "%d:%d" % [int(run["garden"]), int(state["sweeps"])]
	if key != shown_key or fades.size() != state["cells"].size():
		shown_key = key
		fades = _settled_fades(state)
	board.set_garden(state, fades, Palettes.get_set(int(progress["palette"])), host.text_scale)
	board.reduce_motion = bool(progress["settings"]["reduce_motion"])
	board.strong = bool(progress["settings"]["strong_contrast"])
	chips.set_text(0, "Garden %d/%d" % [int(run["garden"]) + 1, Gardens.count()])
	chips.set_text(1, "Beauty %d" % Rules.beauty(state))
	chips.set_text(2, "Peak %d" % int(state["peak"]))
	chips.set_text(3, "Banked %d/%d" % [int(run["run_banked"]), int(run["target"])])
	chips.set_text(4, "Left %d" % (int(run["budget"]) - int(run["placed"])))
	chips.set_text(5, "Dust %d/%d" % [Rules.dust_count(state), int(state["lock_dust"])])
	for index in range(kind_buttons.size()):
		var tile: Button = kind_buttons[index]
		if index + 1 == int(host.kind_selected):
			tile.add_theme_stylebox_override("normal", UiTheme.selected_box())
		else:
			tile.remove_theme_stylebox_override("normal")
	undo_button.disabled = not GardenRun.can_undo(run)
	sweep_button.text = "Tap Sweep again to confirm" if bool(host.sweep_armed) else "Sweep garden"
	var lines: String = String(host.message)
	if String(run["status"]) == GardenRun.PLAYING:
		lines += "\nSweeping now would bank %d." % Rules.banked_value(state)
	status_label.text = lines
	var level: int = Rules.hint_level(Progress.failures_here(progress))
	hint_label.visible = level > 0
	if level == 1:
		hint_label.text = "Hint: " + Copy.HINT_QUESTION
	elif level == 2:
		hint_label.text = "Hint: " + Copy.HINT_PLAIN
	board.queue_redraw()


func _settled_fades(state: Dictionary) -> Array:
	var prime: int = Rules.prime_age(state)
	var values: Array = []
	for cell in state["cells"]:
		values.append(Rules.fade_target(cell, prime))
	return values


func _process(delta: float) -> void:
	if host == null or board == null or not is_visible_in_tree():
		return
	board.advance_card(delta)
	var progress: Dictionary = host.progress
	var state: Dictionary = progress["run"]["board"]
	if fades.size() != state["cells"].size():
		return
	var prime: int = Rules.prime_age(state)
	var instant: bool = bool(progress["settings"]["reduce_motion"])
	var speed: float = float(PACE_SPEEDS[int(progress["settings"]["pace"])])
	var moved: bool = false
	for index in range(fades.size()):
		var before: float = float(fades[index])
		var target: float = Rules.fade_target(state["cells"][index], prime)
		fades[index] = target if instant else Rules.fade_towards(before, target, delta, speed)
		moved = moved or absf(float(fades[index]) - before) > 0.001
	if moved:
		board.queue_redraw()
