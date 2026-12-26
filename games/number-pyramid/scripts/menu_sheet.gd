extends Control
## The Menu: moving between puzzles, today's board, settings, language and links. The controls
## live here for the whole game and main.gd fills them in, so the play screen stays almost wordless.

signal closed

const Look = preload("res://scripts/look.gd")
const SafeArea = preload("res://scripts/safe_area.gd")
const TouchScroll = preload("res://scripts/touch_scroll.gd")
const Feedback = preload("res://scripts/feedback.gd")
const PRIVACY_URL := "https://runlumi.app/games/privacy/"
const SUPPORT_URL := "https://runlumi.app/games/number-pyramid/"

var column: VBoxContainer
var close_button: Button
var scroll: ScrollContainer
var copy_button: Button
## Opens a web page. Tests replace it to read the address.
var open_url: Callable = OS.shell_open


static func attach(host: Control) -> Control:
    var sheet: Control = load("res://scripts/menu_sheet.gd").new()
    host.add_child(sheet)
    return sheet


func _ready() -> void:
    visible = false
    mouse_filter = Control.MOUSE_FILTER_STOP
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var back := ColorRect.new()
    back.color = Look.SHEET
    back.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(back)
    back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    scroll = ScrollContainer.new()
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
    add_child(scroll)
    scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    SafeArea.attach(scroll)
    TouchScroll.attach(scroll)
    var margin := MarginContainer.new()
    margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
        margin.add_theme_constant_override(side, 16)
    scroll.add_child(margin)
    column = VBoxContainer.new()
    column.add_theme_constant_override("separation", 10)
    margin.add_child(column)
    var head := HBoxContainer.new()
    head.add_theme_constant_override("separation", 12)
    column.add_child(head)
    close_button = Look.round_button("", preload("res://assets/art/tool-back.svg"), "Back", close)
    head.add_child(close_button)
    var title := Look.title("Menu")
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    head.add_child(title)


## Builds the rows and hands the controls to the game (main.gd), which keeps them up to date.
func fill(game: Control) -> void:
    _add_navigation(game)
    _add_switches(game)
    game.language_button = Look.button("Language", game._open_languages)
    column.add_child(game.language_button)
    copy_button = Look.button("Copy challenge", game._share, "quiet")
    copy_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(copy_button)
    column.add_child(Look.button("Privacy policy", _visit.bind(PRIVACY_URL), "quiet"))
    column.add_child(Look.button("Help and contact", _visit.bind(SUPPORT_URL), "quiet"))
    _attach_switches.call_deferred(game)


func _add_navigation(game: Control) -> void:
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 8)
    column.add_child(row)
    game.prev_button = Look.button("Previous", _leave.bind(game._previous))
    game.next_button = Look.button("Next", _leave.bind(game._next))
    game.next_button.clip_text = true   # a long name is trimmed; accessibility_name carries it all
    game.next_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    row.add_child(game.prev_button)
    row.add_child(game.next_button)
    game.daily_button = Look.button("Today's board", _leave.bind(game._toggle_daily))
    game.daily_button.accessibility_description = tr("Plays the same board as everyone today. Does not change your progress.")
    column.add_child(game.daily_button)
    game.daily_label = Look.label("", 16, Look.INK_MUTED)
    column.add_child(game.daily_label)
    game.badge_label = Look.label("", 16, Look.INK_MUTED)
    column.add_child(game.badge_label)


func _add_switches(game: Control) -> void:
    var toggle := CheckButton.new()
    toggle.text = "Reduce motion"
    toggle.name = "ReduceMotionToggle"
    toggle.accessibility_name = tr("Reduce motion")
    toggle.custom_minimum_size = Vector2(0, 48)
    toggle.add_theme_font_size_override("font_size", 16)
    Look.ink(toggle, Look.INK)
    toggle.add_theme_stylebox_override("focus", Look.focus_ring())
    toggle.set_pressed_no_signal(game.motion.reduced_motion)
    toggle.add_theme_icon_override("checked", preload("res://assets/art/switch-on.svg"))
    toggle.add_theme_icon_override("unchecked", preload("res://assets/art/switch-off.svg"))
    toggle.toggled.connect(game._on_reduce_toggled)
    game.reduce_toggle = toggle
    column.add_child(toggle)


## Sound, Vibration, Larger text and High contrast follow the Reduce motion switch.
func _attach_switches(game: Control) -> void:
    if not is_inside_tree():
        return
    Feedback.attach_toggles(game)
    # These two change the painted stones too, so the boards are drawn again.
    for switch_name in ["DisplayLargeTextToggle", "DisplayHighContrastToggle"]:
        var toggle := find_child(switch_name, true, false) as BaseButton
        if toggle != null:
            toggle.toggled.connect(func(_on: bool) -> void: game._redraw_board.call_deferred())


func _leave(action: Callable) -> void:
    close()
    action.call()


func _visit(address: String) -> void:
    open_url.call(address)


## The button itself answers: nothing else on this page would show that anything happened.
func say_copied() -> void:
    copy_button.text = "Challenge copied. Paste it to a friend."
    copy_button.accessibility_name = tr(copy_button.text)


func open() -> void:
    copy_button.text = "Copy challenge"
    copy_button.accessibility_name = tr(copy_button.text)
    visible = true
    scroll.scroll_vertical = 0
    close_button.grab_focus(true)


func close() -> void:
    if not visible:
        return
    visible = false
    closed.emit()


func _unhandled_key_input(event: InputEvent) -> void:
    if visible and event.is_action_pressed(&"ui_cancel"):
        close()
        get_viewport().set_input_as_handled()
