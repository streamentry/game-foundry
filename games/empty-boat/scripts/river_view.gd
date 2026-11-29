extends Control
## Draws the ink-on-paper night river from the rules state and turns pointer
## position into steer targets. It holds no game logic of its own.

const Rules = preload("res://scripts/river_rules.gd")

signal pointer_target(world_x: float)
signal pointer_released

const INK: Color = Color("#111722")
const RIPPLE: Color = Color("#2b3446")
const BANK: Color = Color("#d9cfb8")
const HULL: Color = Color("#f2ead8")
const OUTLINE: Color = Color("#0b0e14")
const AI_HULL: Color = Color("#7d7b74")
const WARN: Color = Color("#e0604e")
const TEXT: Color = Color("#f2ead8")
const WATER_LEVEL: float = 0.8
const BANK_WIDTH: float = 10.0
const RIPPLE_GAP: float = 36.0

var state: Dictionary = {}
var dragging: bool = false


func show_state(next: Dictionary) -> void:
    state = next
    queue_redraw()


func _gui_input(event: InputEvent) -> void:
    if event is InputEventMouseButton:
        var button := event as InputEventMouseButton
        if button.button_index != MOUSE_BUTTON_LEFT:
            return
        dragging = button.pressed
        if dragging:
            _emit_target(button.position.x)
        else:
            pointer_released.emit()
    elif event is InputEventMouseMotion and dragging:
        _emit_target((event as InputEventMouseMotion).position.x)


func _emit_target(local_x: float) -> void:
    var fraction: float = clampf(local_x / maxf(size.x, 1.0), 0.0, 1.0)
    pointer_target.emit(fraction * Rules.RIVER_WIDTH)


func _draw() -> void:
    draw_rect(Rect2(Vector2.ZERO, size), INK)
    if state.is_empty():
        return
    var unit: float = size.x / Rules.RIVER_WIDTH
    var base_y: float = size.y * WATER_LEVEL
    var dist: float = float(state["dist"])
    _draw_banks(unit, dist)
    _draw_mouth(unit, base_y, dist)
    for boat in state["boats"]:
        _draw_ai_boat(boat, unit, base_y, dist)
    _draw_player(unit, base_y)


func _draw_banks(unit: float, dist: float) -> void:
    draw_rect(Rect2(0.0, 0.0, BANK_WIDTH, size.y), BANK)
    draw_rect(Rect2(size.x - BANK_WIDTH, 0.0, BANK_WIDTH, size.y), BANK)
    var y: float = fmod(dist * unit, RIPPLE_GAP) - RIPPLE_GAP
    var row: int = 0
    while y < size.y:
        var inset: float = 24.0 if row % 2 == 0 else 48.0
        draw_line(Vector2(BANK_WIDTH + inset, y), Vector2(BANK_WIDTH + inset + 28.0, y), RIPPLE, 2.0)
        var right: float = size.x - BANK_WIDTH - inset
        draw_line(Vector2(right - 28.0, y), Vector2(right, y), RIPPLE, 2.0)
        y += RIPPLE_GAP
        row += 1


func _draw_mouth(unit: float, base_y: float, dist: float) -> void:
    var y: float = base_y - (Rules.LENGTH - dist) * unit
    if y < -20.0 or y > size.y:
        return
    draw_line(Vector2(BANK_WIDTH, y), Vector2(size.x - BANK_WIDTH, y), WARN, 3.0)
    draw_string(ThemeDB.fallback_font, Vector2(BANK_WIDTH + 8.0, y - 8.0),
        "River mouth", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 18, TEXT)


func _draw_ai_boat(boat: Dictionary, unit: float, base_y: float, dist: float) -> void:
    var rel: float = float(boat["y"]) - dist
    if rel < -8.0 or rel * unit > base_y:
        return
    var radius: float = float(boat["r"]) * unit
    var center := Vector2(Rules.ai_x(boat, float(state["elapsed"])) * unit, base_y - rel * unit)
    var rect := Rect2(center - Vector2(radius, radius * 1.4), Vector2(radius * 2.0, radius * 2.8))
    draw_rect(rect, AI_HULL)
    draw_rect(rect, OUTLINE, false, 2.0)
    draw_line(Vector2(rect.position.x, rect.end.y), Vector2(rect.end.x, rect.position.y), OUTLINE, 2.0)


func _draw_player(unit: float, base_y: float) -> void:
    var radius: float = Rules.hitbox_radius(state) * unit
    var center := Vector2(float(state["x"]) * unit, base_y)
    draw_arc(center, radius, 0.0, TAU, 40, TEXT, 1.5)
    if float(state["bumped"]) > 0.0:
        draw_arc(center, radius + 6.0, 0.0, TAU, 40, WARN, 3.0)
    var hull := PackedVector2Array([
        center + Vector2(0.0, -radius),
        center + Vector2(-radius * 0.8, radius * 0.7),
        center + Vector2(radius * 0.8, radius * 0.7),
    ])
    draw_colored_polygon(hull, HULL)
    var outline := hull.duplicate()
    outline.append(hull[0])
    draw_polyline(outline, OUTLINE, 2.0)
    _draw_cargo_tags(center, radius)


func _draw_cargo_tags(center: Vector2, radius: float) -> void:
    var count: int = Rules.carried_count(state)
    for i in range(count):
        var x: float = center.x - float(count) * 4.0 + float(i) * 8.0
        draw_rect(Rect2(x, center.y + radius * 0.1, 6.0, 6.0), OUTLINE)
