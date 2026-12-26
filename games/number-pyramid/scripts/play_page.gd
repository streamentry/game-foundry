extends RefCounted
## Builds the journey's play screen and hands its controls to the game (main.gd).

const Look=preload("res://scripts/look.gd")
const QuarryView=preload("res://scripts/quarry_view.gd")

static func _row(gap:int=8)->HBoxContainer:
    var row:=HBoxContainer.new()
    row.add_theme_constant_override("separation",gap)
    return row

## The quarry: sky, name and tips on top, the pyramid standing on the ledge at the bottom.
static func stage(g:Control,page:VBoxContainer)->void:
    var ground:=PanelContainer.new()
    ground.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
    ground.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    page.add_child(ground)
    var view:=QuarryView.new()
    view.mouse_filter=Control.MOUSE_FILTER_IGNORE
    ground.add_child(view)
    var scene:=MarginContainer.new()
    for kv in [["margin_left",16],["margin_right",16],["margin_top",14],["margin_bottom",48]]:
        scene.add_theme_constant_override(kv[0],kv[1])
    ground.add_child(scene)
    var top:=VBoxContainer.new()
    top.add_theme_constant_override("separation",6)
    scene.add_child(top)
    var head:=_row()
    top.add_child(head)
    g.heading=Look.title("",26)
    g.heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    g.heading.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
    head.add_child(g.heading)
    g.chapter_label=Look.label("")
    top.add_child(g.chapter_label)
    g.map_button=Look.round_button("",preload("res://assets/art/tool-map.svg"),"Quarry map",g._open_map)
    head.add_child(g.map_button)
    g.help_button=Look.round_button("?",null,"Help",g._open_help.bind("journey"))
    head.add_child(g.help_button)
    g.menu_button=Look.round_button("",preload("res://assets/art/tool-menu.svg"),"Menu",g._open_menu)
    head.add_child(g.menu_button)
    g.plaque_label=Look.label("",18)
    g.plaque_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
    g.plaque=Look.plaque(g.plaque_label)
    g.plaque.visible=false
    top.add_child(g.plaque)
    g.coach_box=_row()
    top.add_child(g.coach_box)
    g.coach_label=Look.label("")
    g.coach_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    g.coach_label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
    g.coach_box.add_child(g.coach_label)
    g.coach_skip=Look.button("Skip tips",g._skip_coach)
    g.coach_skip.size_flags_horizontal=Control.SIZE_SHRINK_END
    g.coach_skip.custom_minimum_size=Vector2(112,48)
    g.coach_box.add_child(g.coach_skip)
    var gap:=Control.new()
    gap.custom_minimum_size=Vector2(0,10)
    top.add_child(gap)
    var centered:=CenterContainer.new()
    top.add_child(centered)
    g.holder=VBoxContainer.new()
    g.holder.add_theme_constant_override("separation",0)
    g.holder.layout_direction=Control.LAYOUT_DIRECTION_LTR   # numbers run left to right in every language
    centered.add_child(g.holder)

## The cream sheet in front of the scene: one line, the keys and the tools.
static func sheet(g:Control,page:VBoxContainer)->void:
    var paper:=PanelContainer.new()
    var shape:=StyleBoxFlat.new()
    shape.bg_color=Look.SHEET
    shape.corner_radius_top_left=26
    shape.corner_radius_top_right=26
    shape.shadow_color=Color(0.2,0.15,0.05,0.18)
    shape.shadow_size=10
    paper.add_theme_stylebox_override("panel",shape)
    paper.size_flags_vertical=Control.SIZE_EXPAND_FILL
    page.add_child(paper)
    var margin:=MarginContainer.new()
    for kv in [["margin_left",16],["margin_right",16],["margin_top",14],["margin_bottom",16]]:
        margin.add_theme_constant_override(kv[0],kv[1])
    paper.add_child(margin)
    var column:=VBoxContainer.new()
    column.add_theme_constant_override("separation",12)
    margin.add_child(column)
    g.feedback=Look.label("")
    g.feedback.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
    column.add_child(g.feedback)
    g.keypad=GridContainer.new()
    g.keypad.columns=5
    g.keypad.layout_direction=Control.LAYOUT_DIRECTION_LTR
    g.keypad.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    g.keypad.add_theme_constant_override("h_separation",7)
    g.keypad.add_theme_constant_override("v_separation",7)
    for value in range(1,10):
        var key:=Look.button(str(value),g._enter.bind(value),"primary")
        key.custom_minimum_size.y=58
        key.add_theme_font_override("font",Look.TITLE_FONT)
        key.add_theme_font_size_override("font_size",24)
        g.keypad.add_child(key)
    g.keypad.add_child(Look.button("Erase",g._enter.bind(0)))
    column.add_child(g.keypad)
    g.onward_button=Look.button("Next",g._onward,"primary")
    g.onward_button.custom_minimum_size.y=64
    g.onward_button.add_theme_font_override("font",Look.BOLD)
    g.onward_button.add_theme_font_size_override("font_size",20)
    g.onward_button.clip_text=true
    g.onward_button.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
    g.onward_button.visible=false
    column.add_child(g.onward_button)
    g.see_map_button=Look.button("See it in the quarry",g._open_map)
    g.see_map_button.visible=false
    column.add_child(g.see_map_button)
    var actions:=HFlowContainer.new()   # one row at normal text; wraps at Larger text (QA Z4)
    actions.add_theme_constant_override("h_separation",8)
    actions.add_theme_constant_override("v_separation",8)
    g.undo_button=Look.button("Undo",g._undo)
    g.hint_button=Look.button("Hint",g._hint)
    g.hint_button.accessibility_description=Look.t("First press shows where to look. Press again to fill in one bottom stone.")
    for item in [g.undo_button,g.hint_button,Look.button("Restart",g._restart)]:
        item.custom_minimum_size.x=78.0   # equal widths, so they read as one row
        actions.add_child(item)
    column.add_child(actions)
