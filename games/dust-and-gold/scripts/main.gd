extends Control
## Dust & Gold screen controller. Owns the saved progress and turns taps into rule calls
## (dust_rules.gd, garden_run.gd, progress.gd). The pages only render and call these actions.

const Rules = preload("res://scripts/dust_rules.gd")
const GardenRun = preload("res://scripts/garden_run.gd")
const Gardens = preload("res://scripts/gardens.gd")
const Progress = preload("res://scripts/progress.gd")
const Copy = preload("res://scripts/copy.gd")
const Palette = preload("res://scripts/palette.gd")
const UiTheme = preload("res://scripts/ui_theme.gd")
const UiKit = preload("res://scripts/ui_kit.gd")
const SafeArea = preload("res://scripts/safe_area.gd")
const PlayScreen = preload("res://scripts/screen_play.gd")
const GardensScreen = preload("res://scripts/screen_gardens.gd")
const MenuScreen = preload("res://scripts/screen_menu.gd")

const GUTTER: int = 16
const GAP: float = 12.0
const STACK_GAP: int = 10
const BOARD_MIN: float = 240.0
const BOARD_MAX: float = 420.0
const BOARD_FLOOR: float = 120.0

var progress: Dictionary = {}
var kind_selected: int = Rules.STONE
var sweep_armed: bool = false
var message: String = ""
var text_scale: float = 1.0
var page_name: String = "play"
var play_page: PlayScreen
var gardens_page: GardensScreen
var menu_page: MenuScreen
var page_scroll: ScrollContainer
var header: HBoxContainer
var frame: Control
var title_label: Label
var pages: Dictionary = {}
var restart_armed: bool = false
var help_overlay: PanelContainer
## Dims the page behind the first-run overlay so the half-hidden status text does not show through.
var overlay_dimmer: ColorRect
var overlay_scroll: ScrollContainer
var overlay_heading: Label
var overlay_body: GridContainer
var overlay_close: Button


func _ready() -> void:
	progress = Progress.load_saved()
	_build()
	message = Copy.START_TEXT
	apply_text_scale(float(progress["settings"]["text_percent"]) / 100.0)
	show_page("play")
	_set_overlay(not bool(progress["settings"]["help_seen"]))
	resized.connect(_relayout)
	## Chip rows and wrapped text change the controls' height as the width settles, so re-size the board then too.
	play_page.primary.minimum_size_changed.connect(_relayout)
	_relayout()


func _build() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Palette.PAPER
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)

	var safe := Control.new()
	safe.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(safe)
	SafeArea.attach(safe)
	frame = safe
	safe.resized.connect(_relayout)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, GUTTER)
	safe.add_child(margin)

	var column := UiKit.column(STACK_GAP)
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(column)

	# One-line header: the title and a Menu button.
	header = HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(header)
	title_label = UiKit.label("Dust & Gold", true)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(title_label)
	var menu_button := UiKit.button("Menu", false)
	menu_button.pressed.connect(_on_menu_pressed)
	header.add_child(menu_button)

	page_scroll = ScrollContainer.new()
	page_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(page_scroll)
	var stack := UiKit.column(16)
	page_scroll.add_child(stack)

	play_page = PlayScreen.new()
	play_page.build(self)
	stack.add_child(play_page)
	play_page.board.card_closed.connect(_on_card_closed)
	pages["play"] = play_page
	gardens_page = GardensScreen.new()
	gardens_page.build(self)
	stack.add_child(gardens_page)
	pages["gardens"] = gardens_page
	menu_page = MenuScreen.new()
	menu_page.build(self)
	stack.add_child(menu_page)
	pages["menu"] = menu_page
	_build_overlay()


## First-run overlay: opens on a new player's first launch, and from the Menu at any time.
## Sized to its content: centred in the safe frame, never more than 90% of it in either direction.
## Close sits directly under the text. Only when the text is taller than that does it scroll inside.
func _build_overlay() -> void:
	help_overlay = PanelContainer.new()
	help_overlay.anchor_left = 0.5
	help_overlay.anchor_right = 0.5
	help_overlay.anchor_top = 0.5
	help_overlay.anchor_bottom = 0.5
	help_overlay.visible = false
	help_overlay.add_theme_stylebox_override("panel", UiTheme.panel_box())
	overlay_dimmer = ColorRect.new()
	overlay_dimmer.color = Color(Palette.PAPER, 0.92)
	overlay_dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay_dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay_dimmer.visible = false
	frame.add_child(overlay_dimmer)
	frame.add_child(help_overlay)
	var inner := UiKit.column(8)
	help_overlay.add_child(inner)
	overlay_heading = UiKit.label("How to play", true)
	overlay_heading.autowrap_mode = TextServer.AUTOWRAP_OFF
	inner.add_child(overlay_heading)
	overlay_scroll = ScrollContainer.new()
	overlay_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	overlay_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	inner.add_child(overlay_scroll)
	overlay_body = GridContainer.new()
	overlay_body.columns = 1
	overlay_body.add_theme_constant_override("v_separation", 8)
	overlay_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	overlay_scroll.add_child(overlay_body)
	for paragraph in Copy.OVERLAY_PARAGRAPHS:
		overlay_body.add_child(UiKit.label(String(paragraph)))
	overlay_close = UiKit.button("Close")
	overlay_close.add_to_group("primary")
	overlay_close.custom_minimum_size = Vector2(0.0, 56.0)
	overlay_close.pressed.connect(dismiss_help)
	inner.add_child(overlay_close)
	overlay_body.minimum_size_changed.connect(_place_overlay_deferred)


func _place_overlay_deferred() -> void:
	call_deferred("_place_overlay")


## Measures the text at the overlay's width, then sizes and centres the panel.
func _place_overlay() -> void:
	if help_overlay == null or frame == null:
		return
	var box: Vector2 = frame.size
	var max_w: float = floorf(box.x * 0.9)
	var max_h: float = floorf(box.y * 0.9)
	help_overlay.custom_minimum_size = Vector2(max_w, 0.0)
	overlay_scroll.custom_minimum_size = Vector2.ZERO
	overlay_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	help_overlay.size = Vector2(max_w, max_h)
	var heading: float = overlay_heading.get_combined_minimum_size().y if overlay_heading.visible else 0.0
	var chrome: float = heading + overlay_close.get_combined_minimum_size().y + 2.0 * 8.0 + 24.0
	var body: float = overlay_body.get_combined_minimum_size().y
	var cap: float = max_h - chrome
	if body > cap:
		overlay_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		body = cap
	overlay_scroll.custom_minimum_size = Vector2(0.0, body)
	var height: float = chrome + body
	help_overlay.offset_left = -max_w * 0.5
	help_overlay.offset_right = max_w * 0.5
	help_overlay.offset_top = -height * 0.5
	help_overlay.offset_bottom = height * 0.5


func show_how_to() -> void:
	_set_overlay(true)
	restart_armed = false


## Sets the text scale on the whole screen. Every font size comes from the theme.
func apply_text_scale(scale: float) -> void:
	text_scale = clampf(scale, 1.0, 1.5)
	theme = UiTheme.make(text_scale, bool(progress["settings"]["strong_contrast"]))
	if overlay_scroll != null:
		overlay_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if text_scale > 1.0 else ScrollContainer.SCROLL_MODE_DISABLED
	_refresh()
	call_deferred("_relayout")


## Portrait: the board fills the width, and the controls must still fit under it.
## Landscape: the board and the controls sit side by side, the board as tall as the space allows.
func _relayout() -> void:
	_place_overlay_deferred()
	if play_page == null or header == null:
		return
	# Sized from the safe-area frame, so a notch or menu bar inset is never covered.
	var box: Vector2 = frame.size if frame != null else size
	var landscape: bool = box.x > box.y
	if overlay_body != null:
		## Landscape is short: no heading, so the text and Close fit within 90% of the height.
		overlay_heading.visible = not landscape
	var header_h: float = header.get_combined_minimum_size().y
	var primary: Vector2 = play_page.primary_min_size()
	var avail_w: float = box.x - 2.0 * float(GUTTER)
	var avail_h: float = box.y - 2.0 * float(GUTTER) - header_h - float(STACK_GAP)
	## The larger floor applies only at larger text; at 100% the board gives way before the controls do.
	var floor_px: float = BOARD_MIN if text_scale > 1.0 else BOARD_FLOOR
	var side: float
	if landscape:
		side = minf(avail_h, avail_w - GAP - primary.x)
	else:
		side = minf(avail_w, maxf(floor_px, avail_h - primary.y - GAP))
	side = clampf(minf(side, BOARD_MAX), floor_px, BOARD_MAX)
	play_page.set_layout(landscape, side)


func show_page(name: String) -> void:
	page_name = name
	for key in pages:
		pages[key].visible = key == name
	if page_scroll != null:
		page_scroll.scroll_vertical = 0
	_refresh()


func _on_menu_pressed() -> void:
	show_page("menu" if page_name != "menu" else "play")


func select_kind(kind: int) -> void:
	_hide_card()
	kind_selected = kind
	sweep_armed = false
	restart_armed = false
	message = "Selected tile: %s." % PlayScreen.KIND_NAMES[kind - 1]
	_refresh()


func place_at(cell: int) -> void:
	sweep_armed = false
	var garden_before: int = int(progress["run"]["garden"])
	var result: Dictionary = GardenRun.place(progress["run"], cell, kind_selected)
	if not bool(result["ok"]):
		message = String(result["reason"])
		_refresh()
		return
	_apply(result["run"], int(result["banked"]), garden_before, Copy.PLACED_TEXT)
	restart_armed = false


func sweep_pressed() -> void:
	_hide_card()
	restart_armed = false
	if not sweep_armed:
		sweep_armed = true
		message = Copy.SWEEP_ARM_TEXT
		_refresh()
		return
	sweep_armed = false
	var garden_before: int = int(progress["run"]["garden"])
	var result: Dictionary = GardenRun.sweep(progress["run"])
	if not bool(result["ok"]):
		message = String(result["reason"])
		_refresh()
		return
	var before: int = Rules.unlocked_palettes(int(progress["total_banked"])).size()
	progress["sweeps"] = int(progress["sweeps"]) + 1
	var banked: int = int(result["banked"])
	var text: String = "Swept. Nothing was banked." if banked == 0 else "Swept. Banked %d." % banked
	var after: Array = Rules.unlocked_palettes(int(progress["total_banked"]) + banked)
	if after.size() > before:
		text += " New palette unlocked: %s." % String(after[after.size() - 1])
	_apply(result["run"], banked, garden_before, text)


## Takes back the last placement, one step only. Banks nothing, so Progress.after_run is not called.
func undo_pressed() -> void:
	_hide_card()
	sweep_armed = false
	restart_armed = false
	var result: Dictionary = GardenRun.undo(progress["run"])
	if not bool(result["ok"]):
		message = String(result["reason"])
		_refresh()
		return
	progress["run"] = result["run"]
	_commit(Copy.UNDO_TEXT)


## Restart is in the Menu and takes two taps: the first arms it, the second restarts.
func restart_pressed() -> void:
	if not restart_armed:
		restart_armed = true
		message = Copy.RESTART_ARM_TEXT
		_refresh()
		return
	restart_armed = false
	restart_garden()


## Plays the first stretch of stage 1 through the rules so the board shows real tiles of
## different ages for the screenshots: dismisses the overlay, opens garden 1, places five tiles.
func capture_play_state() -> void:
	if help_overlay.visible:
		dismiss_help()
	open_garden(0)
	var kinds: Array = progress["run"]["board"]["kinds"]
	for step in range(5):
		select_kind(int(kinds[step % kinds.size()]))
		var cell: int = _first_open_square()
		if cell >= 0:
			place_at(cell)


func _first_open_square() -> int:
	var state: Dictionary = progress["run"]["board"]
	var cells: Array = state["cells"]
	for index in range(cells.size()):
		var square: Dictionary = cells[index]
		if int(square["kind"]) == Rules.EMPTY and not bool(square["dust"]):
			return index
	return -1


func restart_garden() -> void:
	_hide_card()
	sweep_armed = false
	restart_armed = false
	progress["run"] = GardenRun.start(int(progress["run"]["garden"]))
	_commit(Copy.RESTART_TEXT)


func dismiss_help() -> void:
	progress["settings"]["help_seen"] = true
	_set_overlay(false)
	_commit("Ready. Choose a tile, then tap an empty square.")


func cycle_palette() -> void:
	var available: int = Rules.unlocked_palettes(int(progress["total_banked"])).size()
	progress["palette"] = (int(progress["palette"]) + 1) % available
	_commit("Palette changed.")


func open_garden(index: int) -> void:
	_hide_card()
	if index >= Progress.unlocked_count(progress):
		message = "That garden is still locked. Pass the one before it."
		_refresh()
		return
	sweep_armed = false
	progress["run"] = GardenRun.start(index)
	_commit("Garden %d, %s, opened. Its attempt starts fresh." % [index + 1, Gardens.garden(index)["title"]])
	show_page("play")


func cycle_pace() -> void:
	var settings: Dictionary = progress["settings"]
	settings["pace"] = 1 - int(settings["pace"])
	_commit("Pace changed.")


func cycle_text() -> void:
	var settings: Dictionary = progress["settings"]
	var index: int = (Progress.TEXT_PERCENTS.find(int(settings["text_percent"])) + 1) % Progress.TEXT_PERCENTS.size()
	settings["text_percent"] = Progress.TEXT_PERCENTS[index]
	apply_text_scale(float(settings["text_percent"]) / 100.0)
	_commit("Text size changed.")


func toggle_motion() -> void:
	var settings: Dictionary = progress["settings"]
	settings["reduce_motion"] = not bool(settings["reduce_motion"])
	_commit("Motion setting changed.")


func toggle_contrast() -> void:
	var settings: Dictionary = progress["settings"]
	settings["strong_contrast"] = not bool(settings["strong_contrast"])
	apply_text_scale(text_scale)
	_commit("Contrast setting changed.")


## Closes the seam card when the player acts elsewhere. Safe before the page exists.
func _hide_card() -> void:
	if play_page != null and play_page.board != null:
		play_page.board.hide_card()


## A tap on the board closed the seam card; the message stays as it is.
func _on_card_closed() -> void:
	_refresh()


func _apply(run: Dictionary, banked: int, garden_before: int, plain_text: String) -> void:
	Progress.after_run(progress, run, banked)
	var text: String = plain_text
	var status: String = String(run["status"])
	if status == GardenRun.PASSED:
		var passed_title: String = String(Gardens.garden(garden_before)["title"])
		play_page.board.show_card("Garden %d, %s" % [garden_before + 1, passed_title], "Passed. Banked %d of %d." % [int(run["run_banked"]), int(run["target"])], 9001 + garden_before)
		text = "Garden %d, %s, passed with %d banked." % [garden_before + 1, Gardens.garden(garden_before)["title"], int(run["run_banked"])]
		if garden_before + 1 < Gardens.count():
			text += " Garden %d, %s, is open." % [garden_before + 2, Gardens.garden(garden_before + 1)["title"]]
		else:
			text += " " + Copy.ALL_PASSED_TEXT
	elif status == GardenRun.FAILED:
		text = "Placements used up. The garden was taken as it stands. %d banked of %d needed in this attempt. Start it again to retry." % [
			int(run["run_banked"]), int(run["target"]),
		]
	elif Rules.is_locked(run["board"]) and status == GardenRun.PLAYING:
		text = Copy.LOCKED_TEXT
	_commit(text)


## Saves, then shows the message. A failed save still lets play continue.
func _commit(text: String) -> void:
	var saved: bool = Progress.save(progress)
	message = text if saved else Copy.SAVE_FAILED_TEXT
	_refresh()


func _set_overlay(open: bool) -> void:
	help_overlay.visible = open
	overlay_dimmer.visible = open
	_place_overlay_deferred()
	if play_page != null:
		play_page.set_controls_shown(not open)


func _refresh() -> void:
	if play_page == null:
		return
	play_page.refresh()
	call_deferred("_relayout")
	gardens_page.refresh()
	menu_page.refresh()
