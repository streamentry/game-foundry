extends RefCounted
## The one place for this game's colours, buttons and painted stones (DESIGN.md sections 2 to 5).
## Pure builders: no state and no signals, so every screen looks the same.

const Display = preload("res://scripts/display.gd")
const TITLE_FONT = preload("res://fonts/Arvo-Bold.ttf")
const BOLD = preload("res://theme/bold.tres")
const SKY := Color("#C3E7FC")
const SHEET := Color("#FBF5E8")
const SURFACE := Color("#FFFFFF")
const TOOL := Color("#EFE4CC")
const TOOL_EDGE := Color("#CDBD9A")
const INK := Color("#1D3140")
const INK_MUTED := Color("#44596A")
const ACCENT := Color("#2F6349")
const ACCENT_DEEP := Color("#1F4633")
const ACCENT_INK := Color("#FFFFFF")
const SUCCESS := Color("#27613F")
const ERROR := Color("#A5301F")
const FOCUS := Color("#1F5FA8")
const GOLD_LINE := Color("#C99A2E")
const GLOW := Color("#FFE9A8")
## "plain": yours to fill. "clue": printed, carved. "gold": part of a finished pyramid.
const STONES := {
    "plain": preload("res://assets/art/stone.png"),
    "clue": preload("res://assets/art/stone-carved.png"),
    "gold": preload("res://assets/art/stone-gold.png"),
}
const INKS := ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]


static func t(text: String) -> String:
    return String(TranslationServer.translate(text))


static func ink(item: Control, color: Color) -> void:
    for mode in INKS:
        item.add_theme_color_override(mode, color)


static func label(text: String, px: int = 16, color: Color = INK) -> Label:
    var item := Label.new()
    item.text = text
    item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    item.add_theme_font_size_override("font_size", px)
    item.add_theme_color_override("font_color", color)
    return item


## Languages whose every letter is in Arvo. Elsewhere a title would mix two typefaces inside
## one word, so titles there use the bold text font. Numbers are Arvo everywhere.
const ARVO_LANGUAGES := ["en", "ca", "da", "de", "es", "fi", "fr", "id", "it", "ms", "nb", "nl", "pt", "sv"]


static func title(text: String, px: int = 24) -> Label:
    var item := label(text, px)
    var plain: bool = TranslationServer.get_locale().get_slice("_", 0) in ARVO_LANGUAGES
    item.add_theme_font_override("font", TITLE_FONT if plain else BOLD)
    return item


## Takes the largest of these sizes at which one line of the title fits `room` (16 px at least).
static func fit_title(item: Label, room: float) -> void:
    var font := item.get_theme_font("font")
    var scale: float = Display.LARGE_SCALE if Display.large_text else 1.0
    var px := 26
    while px > 16 and font.get_string_size(item.text, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(px * scale)).x > room:
        px -= 2
    item.set_meta(&"_display_px", px)   # display.gd scales from this base
    item.add_theme_font_size_override("font_size", roundi(px * scale))


static func focus_ring() -> StyleBoxFlat:
    var ring := StyleBoxFlat.new()
    ring.bg_color = Color.TRANSPARENT
    ring.border_color = FOCUS
    ring.set_border_width_all(3)
    ring.set_corner_radius_all(14)
    return ring


## kind: "primary" (green), "tool" (sand) or "quiet" (text only).
static func button(text: String, action: Callable, kind: String = "tool") -> Button:
    var item := Button.new()
    item.text = text
    item.accessibility_name = t(text)
    item.custom_minimum_size = Vector2(0, 54)
    item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    item.add_theme_font_size_override("font_size", 17)
    style(item, kind)
    if action.is_valid():
        item.pressed.connect(action)
    return item


static func style(item: Button, kind: String) -> void:
    var back := ACCENT if kind == "primary" else TOOL
    var edge := ACCENT_DEEP if kind == "primary" else TOOL_EDGE
    for mode in ["normal", "hover", "pressed", "disabled"]:
        var shape := StyleBoxFlat.new()
        shape.set_corner_radius_all(14)
        if kind == "quiet":
            shape.bg_color = Color(0, 0, 0, 0)
        else:
            shape.bg_color = back.lerp(Color.WHITE, 0.08) if mode == "hover" else (back.darkened(0.07) if mode == "pressed" else back)
            shape.border_color = edge
            shape.border_width_bottom = 1 if mode == "pressed" else 4
            if mode == "disabled":
                shape.bg_color = Color(back, 0.5)
                shape.border_color = Color(edge, 0.4)
        item.add_theme_stylebox_override(mode, shape)
    item.add_theme_stylebox_override("focus", focus_ring())
    ink(item, ACCENT_INK if kind == "primary" else (INK_MUTED if kind == "quiet" else INK))
    item.add_theme_color_override("font_disabled_color", INK_MUTED)


## Round header button, 48 px, with a drawn icon (assets/art/tool-*.svg) or a short text such as "?".
static func round_button(text: String, icon: Texture2D, spoken: String, action: Callable) -> Button:
    var item := Button.new()
    item.text = text
    item.icon = icon
    item.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
    item.expand_icon = icon != null
    item.accessibility_name = t(spoken)
    item.custom_minimum_size = Vector2(48, 48)
    item.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
    item.add_theme_font_override("font", TITLE_FONT)
    item.add_theme_font_size_override("font_size", 22)
    for mode in ["normal", "hover", "pressed", "disabled"]:
        var shape := StyleBoxFlat.new()
        shape.bg_color = SHEET if mode != "pressed" else TOOL
        shape.set_corner_radius_all(24)
        shape.set_content_margin_all(12 if icon != null else 4)
        shape.shadow_color = Color(0.2, 0.15, 0.05, 0.16)
        shape.shadow_size = 3
        item.add_theme_stylebox_override(mode, shape)
    var ring := focus_ring()
    ring.set_corner_radius_all(24)
    item.add_theme_stylebox_override("focus", ring)
    ink(item, INK)
    if action.is_valid():
        item.pressed.connect(action)
    return item


## A painted stone as a button. Its picture is the child "face"; call dress() after changing it.
static func stone(size: Vector2, px: int, action: Callable) -> Button:
    var item := Button.new()
    item.custom_minimum_size = size
    item.text_direction = Control.TEXT_DIRECTION_LTR   # "≠ 29" also in Arabic and Hebrew
    item.add_theme_font_size_override("font_size", px)
    item.add_theme_font_override("font", TITLE_FONT)
    var face := TextureRect.new()
    face.name = "face"
    face.show_behind_parent = true
    face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    face.mouse_filter = Control.MOUSE_FILTER_IGNORE
    item.add_child(face)
    face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    if action.is_valid():
        item.pressed.connect(action)
    dress(item, "plain")
    return item


## kind: a key of STONES. faded: see-through, for a stone that is not there yet.
## A clue keeps its carved line, so kinds differ by shape and not only by colour.
static func dress(item: Button, kind: String, faded: bool = false, chosen: bool = false, wrong: bool = false, carved: bool = false) -> void:
    var face: TextureRect = item.get_node("face")
    face.texture = STONES[kind]
    var strong: bool = Display.high_contrast
    face.self_modulate = Color(1, 1, 1, 0.5) if faded else (Color(1.5, 1.5, 1.5) if strong and kind == "clue" else Color.WHITE)
    item.set_meta("open", faded)
    for mode in ["normal", "hover", "pressed", "disabled"]:
        var ring := StyleBoxFlat.new()
        ring.bg_color = Color(1, 1, 1, 0.14) if mode == "hover" else (Color(0, 0, 0, 0.10) if mode == "pressed" else Color(1, 1, 1, 0))
        ring.set_corner_radius_all(12)
        if wrong or chosen:
            ring.border_color = ERROR if wrong else FOCUS
            ring.set_border_width_all(4)
        elif kind == "clue" or carved:
            ring.border_color = Color(INK, 0.55)
            ring.set_border_width_all(2)
            ring.set_corner_radius_all(8)
            ring.set_expand_margin_all(-6.0)
        if item.icon != null:   # the tick stands inside the carved line
            ring.content_margin_left = 11
            ring.content_margin_right = 9
        item.add_theme_stylebox_override(mode, ring)
    item.add_theme_stylebox_override("focus", focus_ring())
    ink(item, Display.DARK_INK if strong else INK)
    item.add_theme_color_override("font_disabled_color", Display.DARK_INK if strong else INK)


## White card with a gold line, for the words over a finished pyramid.
static func plaque(content: Control) -> PanelContainer:
    var card := PanelContainer.new()
    var shape := StyleBoxFlat.new()
    shape.bg_color = SURFACE
    shape.border_color = GOLD_LINE
    shape.set_border_width_all(2)
    shape.set_corner_radius_all(12)
    shape.set_content_margin_all(8)
    card.add_theme_stylebox_override("panel", shape)
    card.add_child(content)
    return card


## A drawn tick before the words. Our fonts have no tick, and iOS draws nothing for a missing letter.
static func tick(item: Button, on: bool, color: Color = INK) -> void:
    item.icon = preload("res://assets/art/tick.svg") if on else null
    item.add_theme_constant_override("icon_max_width", 13)
    item.add_theme_constant_override("h_separation", 3)
    for mode in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color", "icon_hover_pressed_color", "icon_disabled_color"]:
        item.add_theme_color_override(mode, color)


## A stone a hint points at: paler, with a thick green ring; the stone to write on is ringed in blue.
static func light(item: Button, target: bool) -> void:
    for mode in ["normal", "hover", "pressed", "disabled"]:
        var ring := StyleBoxFlat.new()
        ring.bg_color = Color(1, 1, 1, 0.38)
        ring.border_color = FOCUS if target else ACCENT
        ring.set_border_width_all(5)
        ring.set_corner_radius_all(12)
        item.add_theme_stylebox_override(mode, ring)


## Frees every page of the game but the sound players, with their hooks on the window size: a
## freed page that still listens would raise an error at the next change of size.
static func clear_pages(host: Control) -> void:
    var resized := host.get_viewport().size_changed
    for link in resized.get_connections():
        var bound: Array = (link["callable"] as Callable).get_bound_arguments()
        if not bound.is_empty() and bound[0] is Node and host.is_ancestor_of(bound[0]):
            resized.disconnect(link["callable"])
    for child in host.get_children():
        if child.name != "FeedbackAudio":
            host.remove_child(child)
            child.queue_free()
