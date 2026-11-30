extends Control
const PAPER = Color("#F3EFE3")
const INK = Color("#233831")
const ACCENT = Color("#C6DFCE")
const SAVE = "user://playtest_v1.json"
var page: VBoxContainer
var zoom: int = 0
var scroll: ScrollContainer
func setup() -> void:
    var bg = ColorRect.new()
    bg.color = PAPER
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(bg)
    var sc = ScrollContainer.new()
    scroll = sc
    sc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    add_child(sc)
    var margin = MarginContainer.new()
    margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    for side in ["left","right","top","bottom"]:
        margin.add_theme_constant_override("margin_"+side, 16)
    sc.add_child(margin)
    page = VBoxContainer.new()
    page.add_theme_constant_override("separation", 12)
    page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    margin.add_child(page)
func clear() -> void:
    for n in page.get_children():
        page.remove_child(n)
        n.queue_free()
func style(fill: Color, edge: Color) -> StyleBoxFlat:
    var s = StyleBoxFlat.new()
    s.bg_color = fill
    s.border_color = edge
    s.set_border_width_all(1)
    s.set_corner_radius_all(8)
    return s
func label(parent: Node, value: String, points: int = 20) -> Label:
    var l = Label.new()
    l.text = value
    l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    l.add_theme_font_size_override("font_size",points+zoom)
    l.add_theme_color_override("font_color",INK)
    parent.add_child(l)
    return l
func btn(parent: Node, value: String, action: Callable, enabled: bool = true, marked: bool = false, points: int = 18) -> Button:
    var b = Button.new()
    b.text = value
    b.custom_minimum_size = Vector2(48,52)
    b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    b.add_theme_font_size_override("font_size",points+zoom)
    for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_disabled_color"]:
        b.add_theme_color_override(state,INK)
    b.add_theme_stylebox_override("normal",style(ACCENT if marked else Color.WHITE,INK.lightened(0.45)))
    b.add_theme_stylebox_override("hover",style(ACCENT.lightened(0.15),INK))
    b.add_theme_stylebox_override("pressed",style(ACCENT,INK))
    b.add_theme_stylebox_override("disabled",style(PAPER.darkened(0.08),PAPER.darkened(0.15)))
    b.disabled = not enabled
    b.pressed.connect(action)
    parent.add_child(b)
    return b
func row(parent: Node) -> HBoxContainer:
    var g = HBoxContainer.new()
    g.add_theme_constant_override("separation",6)
    parent.add_child(g)
    return g
func grid(parent: Node, cols: int) -> GridContainer:
    var g = GridContainer.new()
    g.columns = cols
    g.add_theme_constant_override("h_separation",5)
    g.add_theme_constant_override("v_separation",5)
    parent.add_child(g)
    return g
func header(title: String, sub: String, redraw: Callable) -> void:
    var r = row(page)
    label(r,title,28)
    var b = btn(r,"A+",func():
        zoom = 4 if zoom == 0 else 0
        if has_method("persist"):
            call("persist")
        redraw.call()
    )
    b.size_flags_horizontal = Control.SIZE_SHRINK_END
    label(page,sub,17)
func save_data(v: Dictionary) -> bool:
    var f = FileAccess.open(SAVE+".tmp",FileAccess.WRITE)
    if f == null:
        return false
    f.store_string(JSON.stringify({"version":1,"state":v}))
    f.flush()
    f.close()
    return DirAccess.rename_absolute(ProjectSettings.globalize_path(SAVE+".tmp"),ProjectSettings.globalize_path(SAVE)) == OK
func read_data() -> Dictionary:
    if not FileAccess.file_exists(SAVE):
        return {}
    var f = FileAccess.open(SAVE,FileAccess.READ)
    if f == null or f.get_length() > 65536:
        return {}
    var v = JSON.parse_string(f.get_as_text())
    if v is Dictionary and v.get("version") == 1 and v.get("state") is Dictionary:
        return v["state"]
    return {}
