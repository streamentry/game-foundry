extends Control
## Slowstep screen. Builds its UI in code and turns Step taps (or the space bar)
## into timestamps for the pure rules. Pages: walk, menu, gallery and painting view,
## plus a How to play overlay. No sensors, permissions or network.

const Rules = preload("res://scripts/slowstep_rules.gd")
const Painting = preload("res://scripts/painting.gd")
const Progress = preload("res://scripts/progress.gd")
const Gallery = preload("res://scripts/gallery.gd")
const Copy = preload("res://scripts/copy.gd")
const Palette = preload("res://scripts/palette.gd")
const ThemeBuilder = preload("res://scripts/theme_builder.gd")
const Ui = preload("res://scripts/ui_kit.gd")
const SafeArea = preload("res://scripts/safe_area.gd")
const BoardScript = preload("res://scripts/board.gd")
const OverlayFit = preload("res://scripts/overlay_fit.gd")
const Telemetry = preload("res://scripts/telemetry/telemetry.gd")

const SIDE_MARGIN: int = 16
const TOP_MARGIN: int = 12
const SEPARATION: int = 10
const BODY: int = 22
const TITLE: int = 30
const STEP_FONT: int = 32
const BUTTON_H: float = 52.0
const STEP_MIN_H: float = 100.0
const STEP_LANDSCAPE_H: float = 88.0
const OVERLAY_MAX_W: float = 560.0
const SEAL_SECONDS: float = 0.28
const MIN_LAID_OUT_W: float = 100.0
const BOARD_MIN_H: float = 150.0
const BOARD_MAX_H: float = 520.0
## Portrait painting height is a share of the screen, not of its content, so the
## controls below it can change without moving Step.
const BOARD_PORTRAIT_RATIO: float = 0.42
const SIDE_COLUMN_W: float = 280.0
const LENGTH_NAMES: Dictionary = {"short": "Short", "medium": "Medium", "long": "Long"}
const PACE_NAMES: Dictionary = {"normal": "Normal", "slow": "Slow"}
const SCALE_NAMES: Dictionary = {1.0: "100%", 1.25: "125%", 1.5: "150%"}

var data: Dictionary = {}
var state: Dictionary = {}
var text_scale: float = 1.0
var board = null
var view_board = null
var layout_root: BoxContainer
var controls_col: VBoxContainer
var walk_options: VBoxContainer
var portrait_spacer: Control
var controls_scroll: ScrollContainer
var header: HFlowContainer
var message_panel: PanelContainer
var progress_row: HBoxContainer
var message_label: Label
var hint_label: Label
var progress_label: Label
var progress_bar: ProgressBar
var step_button: Button
var restart_panel: PanelContainer
var restart_button: Button
var length_row: HFlowContainer
var new_walk_button: Button
var menu_button: Button
var walk_caption: Label
var length_buttons: Dictionary = {}
var pace_buttons: Dictionary = {}
var scale_buttons: Dictionary = {}
var motion_button: Button
var contrast_button: Button
var backdrop: ColorRect
var overlay: PanelContainer
var overlay_button: Button
var overlay_scroll: ScrollContainer
var overlay_body: Label
var pages: Dictionary = {}
var stack: Control
var gallery_list: VBoxContainer
var empty_gallery_label: Label
var collection_label: Label
var view_summary: Label
var confirm_panel: PanelContainer
var _clock_base_ms: int = 0
var _ramp: float = 1.0
var _seal_ramp: float = 1.0
var _landscape_key: String = ""
var _landscape: Dictionary = {}
var _viewing_n: int = -1
var _save_recovered: bool = false


func _ready() -> void:
    set_anchors_preset(Control.PRESET_FULL_RECT)
    var loaded: Dictionary = Progress.load_result()
    data = loaded["data"]
    theme = ThemeBuilder.build(_high_contrast())
    _save_recovered = bool(loaded["recovered"])
    _build_ui()
    _apply_contrast()
    resized.connect(_relayout)
    get_window().focus_exited.connect(_on_app_left)
    _restore_walk()
    apply_text_scale(float(data["settings"]["text_scale"]))
    _show_page("walk")
    _refresh_all()
    # A first run opens straight onto the walk; How to play stays reachable from Menu.
    overlay.visible = false
    _sync_overlay()


func _process(delta: float) -> void:
    if state.is_empty():
        return
    if _ramp < 1.0:
        _ramp = minf(1.0, _ramp + delta * 2.0)
        _refresh()
    if _seal_ramp < 1.0:
        _seal_ramp = minf(1.0, _seal_ramp + delta / SEAL_SECONDS)
        _refresh()
    var before: String = Rules.current_prompt(state)
    if not before.is_empty():
        state = Rules.tick(state, _now())
        if Rules.current_prompt(state) != before:
            _refresh()


func _input(event: InputEvent) -> void:
    var key := event as InputEventKey
    if key == null or not key.pressed or key.echo or key.keycode != KEY_SPACE:
        return
    if pages["walk"].visible and not overlay.visible:
        _on_step_pressed()
        accept_event()


## Scales every font and minimum height on the screen. Public so tests can check it.
func apply_text_scale(scale: float) -> void:
    text_scale = scale
    Ui.apply_scale(self, scale)
    _relayout()


func capture_play_state() -> void:
    _dismiss_overlay()
    _show_page("walk")
    data["length"] = "short"
    _begin_new_walk()
    for i in range(8):
        var t: float = _now() if not _started() else _seconds_after(float(state["last_event_t"]), 2000)
        var result: Dictionary = Rules.add_step(state, t)
        if result["ok"]:
            state = result["state"]
    _ensure_clock_after(float(state["last_event_t"]))
    _ramp = 1.0
    _save()
    _refresh_all()


func _build_ui() -> void:
    backdrop = ColorRect.new()
    backdrop.color = Palette.PAPER
    backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
    add_child(backdrop)
    var content := MarginContainer.new()
    content.set_anchors_preset(Control.PRESET_FULL_RECT)
    content.add_theme_constant_override("margin_left", SIDE_MARGIN)
    content.add_theme_constant_override("margin_right", SIDE_MARGIN)
    content.add_theme_constant_override("margin_top", TOP_MARGIN)
    content.add_theme_constant_override("margin_bottom", TOP_MARGIN)
    add_child(content)
    SafeArea.attach(content)
    stack = Control.new()
    stack.set_anchors_preset(Control.PRESET_FULL_RECT)
    content.add_child(stack)
    _build_walk_page()
    _build_menu_page()
    _build_gallery_page()
    _build_view_page()
    _build_overlay()


func _build_walk_page() -> void:
    var page := VBoxContainer.new()
    page.set_anchors_preset(Control.PRESET_FULL_RECT)
    stack.add_child(page)
    pages["walk"] = page
    var scroll := _scroll()
    page.add_child(scroll)
    layout_root = BoxContainer.new()
    layout_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    layout_root.size_flags_vertical = Control.SIZE_EXPAND_FILL
    layout_root.add_theme_constant_override("separation", SEPARATION)
    scroll.add_child(layout_root)
    header = _build_header()
    layout_root.add_child(header)
    board = BoardScript.new()
    board.add_to_group("board")
    board.custom_minimum_size = Vector2(160.0, BOARD_MIN_H)
    board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    board.size_flags_vertical = Control.SIZE_EXPAND_FILL
    layout_root.add_child(board)
    controls_scroll = _scroll()
    layout_root.add_child(controls_scroll)
    controls_col = VBoxContainer.new()
    controls_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    controls_col.add_theme_constant_override("separation", SEPARATION)
    controls_scroll.add_child(controls_col)
    message_panel = _build_message()
    controls_col.add_child(message_panel)
    progress_row = _build_progress_row()
    controls_col.add_child(progress_row)
    step_button = Ui.button("Step", STEP_FONT, STEP_MIN_H)
    step_button.add_to_group("primary")
    step_button.pressed.connect(_on_step_pressed)
    controls_col.add_child(step_button)
    walk_options = _build_walk_options()
    controls_col.add_child(walk_options)
    portrait_spacer = Control.new()
    portrait_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
    layout_root.add_child(portrait_spacer)


func _build_header() -> HFlowContainer:
    var row := HFlowContainer.new()
    row.add_theme_constant_override("h_separation", SEPARATION)
    row.add_theme_constant_override("v_separation", SEPARATION)
    row.add_child(Ui.heading(Copy.TITLE, TITLE, false))
    menu_button = Ui.button("Menu", BODY, BUTTON_H)
    menu_button.add_to_group("primary")
    menu_button.pressed.connect(_show_page.bind("menu"))
    row.add_child(menu_button)
    return row


func _build_message() -> PanelContainer:
    var panel := PanelContainer.new()
    var box := VBoxContainer.new()
    box.add_theme_constant_override("separation", 6)
    panel.add_child(box)
    message_label = Ui.label("", BODY)
    box.add_child(message_label)
    hint_label = Ui.label("", BODY)
    hint_label.visible = false
    box.add_child(hint_label)
    return panel


func _build_progress_row() -> HBoxContainer:
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", SEPARATION)
    progress_bar = ProgressBar.new()
    progress_bar.show_percentage = false
    progress_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    progress_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    progress_bar.custom_minimum_size = Vector2(60.0, 18.0)
    row.add_child(progress_bar)
    progress_label = Ui.label("", BODY, false)
    row.add_child(progress_label)
    return row


func _build_walk_options() -> VBoxContainer:
    var box := VBoxContainer.new()
    box.add_theme_constant_override("separation", SEPARATION)
    walk_caption = Ui.label("", BODY)
    box.add_child(walk_caption)
    length_row = HFlowContainer.new()
    length_row.add_theme_constant_override("h_separation", SEPARATION)
    length_row.add_theme_constant_override("v_separation", SEPARATION)
    for key in Rules.LENGTH_ORDER:
        var choice: Button = Ui.button("%s %d" % [LENGTH_NAMES[key], Rules.target_for(key)], BODY, BUTTON_H)
        choice.toggle_mode = true
        choice.pressed.connect(_on_length_pressed.bind(key))
        length_buttons[key] = choice
        length_row.add_child(choice)
    box.add_child(length_row)
    new_walk_button = Ui.button("New walk", BODY, BUTTON_H)
    new_walk_button.pressed.connect(_on_new_walk_pressed)
    box.add_child(new_walk_button)
    return box


func _build_menu_page() -> void:
    var inner: VBoxContainer = _page("menu")
    inner.add_child(Ui.heading("Menu", TITLE, false))
    var back := Ui.button("Back to walk", BODY, BUTTON_H)
    back.pressed.connect(_show_page.bind("walk"))
    inner.add_child(back)
    inner.add_child(Ui.label("Pace for new walks", BODY))
    var paces := HFlowContainer.new()
    paces.add_theme_constant_override("h_separation", SEPARATION)
    paces.add_theme_constant_override("v_separation", SEPARATION)
    for key in Rules.PACES:
        var choice: Button = Ui.button(PACE_NAMES[key], BODY, BUTTON_H)
        choice.toggle_mode = true
        choice.pressed.connect(_on_pace_pressed.bind(key))
        pace_buttons[key] = choice
        paces.add_child(choice)
    inner.add_child(paces)
    inner.add_child(Ui.label("Text size", BODY))
    var sizes := HFlowContainer.new()
    sizes.add_theme_constant_override("h_separation", SEPARATION)
    sizes.add_theme_constant_override("v_separation", SEPARATION)
    for option in Progress.TEXT_SCALES:
        var choice: Button = Ui.button(SCALE_NAMES[option], BODY, BUTTON_H)
        choice.toggle_mode = true
        choice.pressed.connect(_on_scale_pressed.bind(option))
        scale_buttons[option] = choice
        sizes.add_child(choice)
    inner.add_child(sizes)
    motion_button = Ui.button("", BODY, BUTTON_H)
    motion_button.pressed.connect(_on_motion_pressed)
    inner.add_child(motion_button)
    contrast_button = Ui.button("", BODY, BUTTON_H)
    contrast_button.pressed.connect(_on_contrast_pressed)
    inner.add_child(contrast_button)
    _add_share_switch(inner)
    restart_button = Ui.button("Restart this walk", BODY, BUTTON_H)
    restart_button.pressed.connect(_on_restart_requested)
    inner.add_child(restart_button)
    restart_panel = PanelContainer.new()
    restart_panel.visible = false
    inner.add_child(restart_panel)
    var confirm_box := VBoxContainer.new()
    confirm_box.add_theme_constant_override("separation", SEPARATION)
    restart_panel.add_child(confirm_box)
    confirm_box.add_child(Ui.label("Restart this walk? The painting so far is lost.", BODY))
    var choices := HFlowContainer.new()
    choices.add_theme_constant_override("h_separation", SEPARATION)
    choices.add_theme_constant_override("v_separation", SEPARATION)
    var keep := Ui.button("Keep walking", BODY, BUTTON_H)
    keep.pressed.connect(_on_restart_kept)
    choices.add_child(keep)
    var confirm := Ui.button("Restart", BODY, BUTTON_H)
    confirm.pressed.connect(_on_restart_confirmed)
    choices.add_child(confirm)
    confirm_box.add_child(choices)
    var gallery := Ui.button("Gallery", BODY, BUTTON_H)
    gallery.pressed.connect(_show_page.bind("gallery"))
    inner.add_child(gallery)
    var help := Ui.button("How to play", BODY, BUTTON_H)
    help.pressed.connect(_show_overlay)
    inner.add_child(help)


## Usage statistics switch after High contrast. Builds without telemetry config add nothing.
func _add_share_switch(parent: VBoxContainer) -> void:
    var share: BaseButton = Telemetry.switch_in(parent)
    if share == null:
        return
    share.add_theme_font_size_override("font_size", BODY)
    Ui.track(share, BODY, BUTTON_H)
    # The theme styles Button inks only; keep an on switch readable while hovered.
    share.add_theme_color_override("font_hover_pressed_color", share.get_theme_color("font_color"))


func _build_gallery_page() -> void:
    var inner: VBoxContainer = _page("gallery")
    inner.add_child(Ui.heading("Gallery", TITLE, false))
    var back := Ui.button("Back to menu", BODY, BUTTON_H)
    back.pressed.connect(_show_page.bind("menu"))
    inner.add_child(back)
    inner.add_child(Ui.label("Finished walks, newest first. The last %d are kept." % Gallery.LIMIT, BODY))
    collection_label = Ui.label("", BODY)
    collection_label.visible = false
    inner.add_child(collection_label)
    empty_gallery_label = Ui.label("No finished walks yet. A walk appears here when it ends.", BODY)
    inner.add_child(empty_gallery_label)
    gallery_list = VBoxContainer.new()
    gallery_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    gallery_list.add_theme_constant_override("separation", SEPARATION)
    inner.add_child(gallery_list)


func _build_view_page() -> void:
    var inner: VBoxContainer = _page("view")
    var back := Ui.button("Back to gallery", BODY, BUTTON_H)
    back.pressed.connect(_show_page.bind("gallery"))
    inner.add_child(back)
    view_board = BoardScript.new()
    view_board.add_to_group("board")
    view_board.custom_minimum_size = Vector2(0.0, 260.0)
    view_board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    inner.add_child(view_board)
    view_summary = Ui.label("", BODY)
    inner.add_child(view_summary)
    var delete := Ui.button("Delete painting", BODY, BUTTON_H)
    delete.pressed.connect(_on_delete_requested)
    inner.add_child(delete)
    confirm_panel = PanelContainer.new()
    confirm_panel.visible = false
    inner.add_child(confirm_panel)
    var box := VBoxContainer.new()
    box.add_theme_constant_override("separation", SEPARATION)
    confirm_panel.add_child(box)
    box.add_child(Ui.label("Delete this painting? It cannot be undone.", BODY))
    var choices := HFlowContainer.new()
    choices.add_theme_constant_override("h_separation", SEPARATION)
    choices.add_theme_constant_override("v_separation", SEPARATION)
    var keep := Ui.button("Keep it", BODY, BUTTON_H)
    keep.pressed.connect(_on_keep_pressed)
    choices.add_child(keep)
    var confirm := Ui.button("Delete", BODY, BUTTON_H)
    confirm.pressed.connect(_on_delete_confirmed)
    choices.add_child(confirm)
    box.add_child(choices)


func _build_overlay() -> void:
    overlay = PanelContainer.new()
    overlay.visible = false
    stack.add_child(overlay)
    var box := VBoxContainer.new()
    box.add_theme_constant_override("separation", SEPARATION)
    overlay.add_child(box)
    box.add_child(Ui.heading("How to play", TITLE))
    overlay_scroll = _scroll()
    box.add_child(overlay_scroll)
    overlay_body = Ui.label(Copy.HOW_TO_PLAY, BODY)
    overlay_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    overlay_body.resized.connect(_place_overlay)
    overlay_scroll.add_child(overlay_body)
    overlay_button = Ui.button("Start walking", BODY, BUTTON_H)
    overlay_button.add_to_group("primary")
    overlay_button.pressed.connect(_dismiss_overlay)
    box.add_child(overlay_button)
    # The card is fitted to its children; any child whose width or height settles later refits it.
    overlay.resized.connect(_place_overlay)
    for node in box.get_children():
        node.resized.connect(_place_overlay)


func _scroll() -> ScrollContainer:
    var scroll := ScrollContainer.new()
    scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    return scroll


## A full-screen page: one scroll area holding a vertical column. Returns the column.
func _page(page_name: String) -> VBoxContainer:
    var page := VBoxContainer.new()
    page.set_anchors_preset(Control.PRESET_FULL_RECT)
    page.visible = false
    stack.add_child(page)
    pages[page_name] = page
    var scroll := _scroll()
    page.add_child(scroll)
    var inner := VBoxContainer.new()
    inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    inner.add_theme_constant_override("separation", SEPARATION)
    scroll.add_child(inner)
    return inner


## Portrait stacks header, board and controls. Landscape puts the board on the left
## and the header with the controls on the right. Only nodes move; state is untouched.
## Landscape: the board takes the full height; the controls column scrolls inside its own area.
func _relayout() -> void:
    if layout_root == null:
        return
    var landscape: bool = size.x > size.y
    layout_root.vertical = not landscape
    controls_scroll.visible = landscape
    portrait_spacer.visible = not landscape
    _place_overlay()
    board.size_flags_vertical = Control.SIZE_EXPAND_FILL if landscape else Control.SIZE_FILL
    board.custom_minimum_size.y = BOARD_MIN_H if landscape else clampf(size.y * BOARD_PORTRAIT_RATIO, BOARD_MIN_H, BOARD_MAX_H)
    if landscape:
        _place(board, layout_root, 0)
        _place(controls_scroll, layout_root, 1)
        _place(controls_col, controls_scroll, 0)
        _place(header, controls_col, 0)
        _place(step_button, controls_col, 1)
        _place(progress_row, controls_col, 2)
        _place(message_panel, controls_col, 3)
        _place(walk_options, controls_col, 4)
        controls_col.custom_minimum_size.x = SIDE_COLUMN_W * minf(text_scale, 1.25)
        step_button.custom_minimum_size.y = STEP_LANDSCAPE_H * text_scale
    else:
        _place(header, layout_root, 0)
        _place(board, layout_root, 1)
        _place(controls_col, layout_root, 2)
        _place(portrait_spacer, layout_root, 3)
        _place(step_button, controls_col, 0)
        _place(progress_row, controls_col, 1)
        _place(message_panel, controls_col, 2)
        _place(walk_options, controls_col, 3)
        step_button.custom_minimum_size.y = STEP_MIN_H * text_scale
        controls_col.custom_minimum_size.x = 0.0
    _sync_overlay()


## Centred, at most 90% of the screen in each direction and never larger than the text needs.
func _place_overlay() -> void:
    if overlay == null:
        return
    overlay.anchor_left = 0.5
    overlay.anchor_right = 0.5
    overlay.anchor_top = 0.5
    overlay.anchor_bottom = 0.5
    OverlayFit.fit(size, overlay, overlay_scroll, overlay_body, OVERLAY_MAX_W)


func _place(node: Node, parent: Node, index: int) -> void:
    if node.get_parent() == parent:
        parent.move_child(node, mini(index, parent.get_child_count() - 1))
        return
    if node.get_parent() != null:
        node.get_parent().remove_child(node)
    parent.add_child(node)
    parent.move_child(node, mini(index, parent.get_child_count() - 1))


func _show_page(key: String) -> void:
    for page_key in pages.keys():
        (pages[page_key] as Control).visible = page_key == key
    if key == "menu":
        _refresh_menu()
    elif key == "gallery":
        _refresh_gallery()


func _show_overlay() -> void:
    overlay.visible = true
    _place_overlay()
    _sync_overlay()


func _dismiss_overlay() -> void:
    overlay.visible = false
    _sync_overlay()
    data["settings"]["intro_seen"] = true
    _save()


## While How to play is open it is the only control on screen; the board stays visible behind it.
func _sync_overlay() -> void:
    if header == null:
        return
    header.visible = not overlay.visible
    controls_col.visible = not overlay.visible


## Rule timestamps are whole milliseconds, so they survive the save file exactly.
## The clock keeps running from the last saved event on relaunch.
func _now() -> float:
    return float(Time.get_ticks_msec() + _clock_base_ms) / 1000.0


func _ensure_clock_after(t: float) -> void:
    var floor_ms: int = int(roundf(t * 1000.0)) + 1000
    _clock_base_ms = maxi(_clock_base_ms, floor_ms - int(Time.get_ticks_msec()))


func _seconds_after(t: float, milliseconds: int) -> float:
    return float(int(roundf(t * 1000.0)) + milliseconds) / 1000.0


func _reduce_motion() -> bool:
    return bool(data["settings"]["reduce_motion"])


func _started() -> bool:
    return not (state["events"] as Array).is_empty()


func _restore_walk() -> void:
    state = Progress.current_state(data)
    _seal_ramp = 1.0
    if state.is_empty():
        _begin_new_walk()
    _ensure_clock_after(float(state["last_event_t"]))


## Starts a walk with the next walk number, the saved pace and the chosen length.
func _begin_new_walk() -> void:
    data["walk_number"] = int(data["walk_number"]) + 1
    _seal_ramp = 1.0
    _rebuild_unstarted()


## Replaces a walk that has no steps yet, so pace and length changes take effect at once.
func _rebuild_unstarted() -> void:
    var n: int = int(data["walk_number"])
    state = Rules.new_walk(Rules.seed_for_walk(n), str(data["settings"]["pace"]),
        Rules.target_for(str(data["length"])))
    _ramp = 1.0 if _reduce_motion() else 0.0


func _sync_current() -> void:
    data["current"] = Gallery.record_of(state, int(data["walk_number"]))


func _save() -> void:
    _sync_current()
    Progress.save(data)


func _on_step_pressed() -> void:
    if Rules.is_done(state):
        return
    var result: Dictionary = Rules.add_step(state, _now())
    if not result["ok"]:
        return
    state = result["state"]
    _ramp = 1.0 if _reduce_motion() else 0.0
    _save_recovered = false
    if not bool(data["settings"]["intro_seen"]):
        data["settings"]["intro_seen"] = true
    if Rules.is_done(state):
        data = Gallery.finish(data, state)
        _seal_ramp = 1.0 if _reduce_motion() else 0.0
    _save()
    _refresh()


## Leaving the app is a real event: the walk smudges where the next piece would go.
## Outside a walk (none started, or finished) nothing happens.
func _on_app_left() -> void:
    if not _started() or Rules.is_done(state):
        return
    state = Rules.app_switched(state, _now())
    _save()
    _refresh()


func _on_length_pressed(key: String) -> void:
    if _started() and not Rules.is_done(state):
        _refresh()
        return
    data["length"] = key
    if not _started():
        _rebuild_unstarted()
    _save()
    _refresh()


func _on_new_walk_pressed() -> void:
    if not Rules.is_done(state):
        return
    _begin_new_walk()
    _save()
    _refresh()


func _on_pace_pressed(key: String) -> void:
    data["settings"]["pace"] = key
    if not _started():
        _rebuild_unstarted()
    _save()
    _refresh_all()


func _on_scale_pressed(scale: float) -> void:
    data["settings"]["text_scale"] = scale
    apply_text_scale(scale)
    _save()
    _refresh_menu()


func _high_contrast() -> bool:
    return bool(data["settings"]["high_contrast"])


## Applies the saved high-contrast setting to the theme, page paper and both paintings.
func _apply_contrast() -> void:
    var hc: bool = _high_contrast()
    backdrop.color = Palette.HC_PAPER if hc else Palette.PAPER
    board.high_contrast = hc
    view_board.high_contrast = hc


func _on_contrast_pressed() -> void:
    data["settings"]["high_contrast"] = not _high_contrast()
    theme = ThemeBuilder.build(_high_contrast())
    _apply_contrast()
    apply_text_scale(text_scale)
    _save()
    _refresh_all()


func _on_motion_pressed() -> void:
    data["settings"]["reduce_motion"] = not _reduce_motion()
    _ramp = 1.0
    _seal_ramp = 1.0
    _save()
    _refresh_all()


func restart_button_disabled_sync() -> void:
    if restart_button != null:
        restart_button.disabled = not _started() or Rules.is_done(state)


func _on_restart_requested() -> void:
    if not _started() or Rules.is_done(state):
        return
    restart_panel.visible = true


func _on_restart_kept() -> void:
    restart_panel.visible = false


func _on_restart_confirmed() -> void:
    restart_panel.visible = false
    _begin_new_walk()
    _save()
    _refresh_all()


func _notification(what: int) -> void:
    if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
        _on_app_left()


func _refresh_all() -> void:
    _refresh()
    _refresh_menu()


func _refresh() -> void:
    if step_button == null or state.is_empty():
        return
    var done: bool = Rules.is_done(state)
    var started: bool = _started()
    var locked: bool = started and not done
    _sync_board()
    progress_bar.value = Rules.progress(state) * 100.0
    progress_label.text = "%d of %d steps" % [int(state["steps"]), int(state["target"])]
    step_button.disabled = done
    step_button.text = "Walk finished" if done else "Step"
    # During a walk the chooser and message keep their largest height: a shorter column
    # would clamp a scrolled page and move Step.
    _hold_heights(locked)
    length_row.visible = not locked
    for key in Rules.LENGTH_ORDER:
        (length_buttons[key] as Button).button_pressed = key == str(data["length"])
    var length_name: String = LENGTH_NAMES[str(data["length"])]
    var target: int = Rules.target_for(str(data["length"]))
    if locked:
        walk_caption.text = "%s walk, %d steps. Landscape: %s." % [length_name, target, Painting.display_name(int(state["seed"]))]
    else:
        walk_caption.text = "Walk length: %s, %d steps. Choose before you begin." % [length_name, target]
    new_walk_button.visible = done
    restart_button_disabled_sync()
    message_label.text = _message_text(done, started)
    var hint: String = "" if done else Copy.hint_for(Rules.hint_stage(int(data["heavy_walks"])))
    hint_label.text = hint
    hint_label.visible = not hint.is_empty()


## Records laid-out heights only once the layout has run: a label with near-zero width
## reports a huge wrapped height, which must never be held.
func _hold_heights(locked: bool) -> void:
    if not locked:
        walk_options.custom_minimum_size.y = 0.0
        message_panel.custom_minimum_size.y = 0.0
        return
    if length_row.visible and walk_options.size.x > MIN_LAID_OUT_W:
        walk_options.custom_minimum_size.y = walk_options.size.y
    if message_panel.size.x > MIN_LAID_OUT_W:
        message_panel.custom_minimum_size.y = maxf(message_panel.custom_minimum_size.y, message_panel.size.y)


func _message_text(done: bool, started: bool) -> String:
    if done:
        return Copy.FINISHED % [Rules.clean_count(state), Rules.smudge_count(state)]
    var prompt: String = Rules.current_prompt(state)
    if not prompt.is_empty():
        return prompt
    if started:
        return Copy.WALKING
    if _save_recovered:
        return Copy.SAVE_RECOVERED
    if not bool(data["settings"]["intro_seen"]):
        return Copy.FIRST_STEP
    return Copy.START_HINT


func _sync_board() -> void:
    var seed_value: int = int(state["seed"])
    var target: int = int(state["target"])
    var key: String = "%d:%d" % [seed_value, target]
    if key != _landscape_key:
        _landscape_key = key
        _landscape = Painting.landscape(seed_value, target)
    board.landscape = _landscape
    board.strokes = Rules.strokes(state)
    board.smudges = Rules.smudges(state)
    board.ramp = _ramp
    board.motion = not _reduce_motion()
    var finished: bool = Rules.is_done(state)
    board.sealed = finished
    board.seal_number = int(data["walk_number"])
    board.seal_ramp = _seal_ramp
    var name_format: String = "Painting for walk %d: %d of %d pieces painted, %d smudges."
    if finished:
        name_format = "Finished painting for walk %d, sealed: %d of %d pieces painted, %d smudges."
    board.accessibility_name = name_format % [
        int(data["walk_number"]), int(state["steps"]), target, Rules.smudge_count(state)]
    board.queue_redraw()


func _refresh_menu() -> void:
    if pace_buttons.is_empty():
        return
    for key in pace_buttons.keys():
        (pace_buttons[key] as Button).button_pressed = key == str(data["settings"]["pace"])
    for option in scale_buttons.keys():
        (scale_buttons[option] as Button).button_pressed = is_equal_approx(float(option), text_scale)
    motion_button.text = "Reduce motion: On" if _reduce_motion() else "Reduce motion: Off"
    contrast_button.text = "High contrast: On" if _high_contrast() else "High contrast: Off"
    restart_button_disabled_sync()


func _refresh_gallery() -> void:
    for child in gallery_list.get_children():
        gallery_list.remove_child(child)
        child.queue_free()
    var walks: Array = data["walks"]
    empty_gallery_label.visible = walks.is_empty()
    var collection: String = Gallery.collection_line(data)
    collection_label.text = collection
    collection_label.visible = not collection.is_empty()
    for index in range(walks.size() - 1, -1, -1):
        var record: Dictionary = walks[index]
        var summary: Dictionary = Gallery.summary(record)
        var length: String = LENGTH_NAMES[Rules.length_for_target(int(record["target"]))]
        var entry: Button = Ui.button("Walk %d · %s, %s, %d clean, %d smudges" % [
            int(record["n"]), Painting.display_name(int(record["seed"])), length,
            int(summary["clean"]), int(summary["smudges"])], BODY, BUTTON_H)
        entry.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        entry.pressed.connect(_open_painting.bind(int(record["n"])))
        gallery_list.add_child(entry)


func _open_painting(n: int) -> void:
    var record: Dictionary = Gallery.find(data, n)
    if record.is_empty():
        return
    var replayed: Dictionary = Gallery.replay(record)
    if replayed.is_empty():
        return
    _viewing_n = n
    view_board.high_contrast = _high_contrast()
    view_board.landscape = Painting.landscape(int(record["seed"]), int(record["target"]))
    view_board.strokes = Rules.strokes(replayed)
    view_board.smudges = Rules.smudges(replayed)
    view_board.ramp = 1.0
    view_board.motion = false
    view_board.sealed = true
    view_board.seal_number = n
    view_board.seal_ramp = 1.0
    view_board.accessibility_name = "Saved painting for walk %d, sealed, redrawn from its record." % n
    view_board.queue_redraw()
    var summary: Dictionary = Gallery.summary(record)
    view_summary.text = "Walk %d · %s, %d of %d steps. Clean strokes: %d. Smudges: %d." % [
        n, Painting.display_name(int(record["seed"])), int(summary["steps"]), int(summary["target"]),
        int(summary["clean"]), int(summary["smudges"])]
    confirm_panel.visible = false
    _show_page("view")


func _on_delete_requested() -> void:
    confirm_panel.visible = true


func _on_keep_pressed() -> void:
    confirm_panel.visible = false


func _on_delete_confirmed() -> void:
    data = Gallery.remove(data, _viewing_n)
    _save()
    _show_page("gallery")
