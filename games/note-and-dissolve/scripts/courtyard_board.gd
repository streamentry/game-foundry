extends Control
## Custom-drawn courtyard. Reads the rules state and emits player intents only.
## Hold a gold thought to grab it; swipe across a red thought to strike it, or tap
## a red thought to select it and press "Push away" (same result as a swipe).
## Every touch or mouse event inside the board is consumed, so the page never
## scrolls from a gesture that starts here.

signal strike_requested(id: int)
signal grab_requested(id: int)
signal hint_requested(text: String)
signal selection_changed(id: int)

const Rules = preload("res://scripts/note_rules.gd")
const Catalog = preload("res://scripts/note_catalog.gd")
const Palette = preload("res://scripts/palette.gd")
const Copy = preload("res://scripts/copy.gd")

const HOLD_SECONDS: float = 0.6
const HOLD_CANCEL_DISTANCE: float = 24.0
const SWIPE_DISTANCE: float = 28.0
const HIT_RADIUS: float = 34.0
const BASE_THOUGHT_RADIUS: float = 18.0
const SHRINK_PER_GENERATION: float = 0.78
## Decorative motion only (never read by the rules): a small wobble of each thought and a
## burst ring where a thought splits, strikes or is named. Off when reduce_motion is on.
const WOBBLE_PX: float = 1.5
const WOBBLE_SPEED: float = 2.2
const BURST_SECONDS: float = 0.45
const BURST_MAX_RADIUS: float = 42.0

var state: Dictionary = {}
var reduce_motion: bool = false
## Red thought chosen by a tap; "Push away" strikes it.
var selected_id: int = -1
## Touch and mouse events that reached the courtyard (tests check touches arrive here).
var events_received: int = 0
var _pressing: bool = false
var _fired: bool = false
var _touch_id: int = -1
var _touch_group: String = ""
var _touch_start: Vector2 = Vector2.ZERO
var _press_time: float = 0.0
var _anim_time: float = 0.0
var _bursts: Array = []


func set_state(next: Dictionary) -> void:
    state = next
    if selected_id >= 0 and not _has_id(selected_id):
        select_none()
    _update_name()
    queue_redraw()


func select_none() -> void:
    if selected_id != -1:
        selected_id = -1
        selection_changed.emit(-1)
    queue_redraw()


## Fraction of the hold that is complete (0 when no hold is running).
func hold_progress() -> float:
    if not _holding():
        return 0.0
    return clampf(_press_time / HOLD_SECONDS, 0.0, 1.0)


func screen_point(id: int) -> Vector2:
    var thoughts: Array = state.get("thoughts", [])
    for thought in thoughts:
        if int(thought["id"]) == id:
            return _to_screen(thought)
    return Vector2(-1.0, -1.0)


func thought_at(point: Vector2) -> int:
    var best_id: int = -1
    var best_distance: float = HIT_RADIUS
    var thoughts: Array = state.get("thoughts", [])
    for thought in thoughts:
        var distance: float = _to_screen(thought).distance_to(point)
        if distance <= best_distance:
            best_distance = distance
            best_id = int(thought["id"])
    return best_id


func _scale_factor() -> float:
    return (minf(size.x, size.y) * 0.5 - 8.0) / Rules.EDGE_RADIUS


func _to_screen(thought: Dictionary) -> Vector2:
    var radius: float = float(thought["radius"]) * _scale_factor()
    var angle: float = float(thought["angle"])
    return size * 0.5 + Vector2(cos(angle), sin(angle)) * radius


func _holding() -> bool:
    return _pressing and not _fired and _touch_id >= 0 and _touch_group == Catalog.GROUP_CRAVING


# --- Input -------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
    if event is InputEventScreenTouch or event is InputEventScreenDrag \
            or event is InputEventMouseButton or event is InputEventMouseMotion:
        events_received += 1
    var touch := event as InputEventScreenTouch
    if touch != null:
        accept_event()
        if touch.pressed:
            _press(touch.position)
        else:
            _release()
        return
    var drag := event as InputEventScreenDrag
    if drag != null:
        accept_event()
        _move(drag.position)
        return
    var button := event as InputEventMouseButton
    if button != null and button.button_index == MOUSE_BUTTON_LEFT:
        accept_event()
        if button.pressed:
            _press(button.position)
        else:
            _release()
        return
    var motion := event as InputEventMouseMotion
    if motion != null and _pressing:
        accept_event()
        _move(motion.position)


func _press(point: Vector2) -> void:
    if _pressing:
        return
    _pressing = true
    _fired = false
    _press_time = 0.0
    _touch_start = point
    _touch_id = thought_at(point)
    _touch_group = _group_of_id(_touch_id)
    queue_redraw()


func _move(point: Vector2) -> void:
    if not _pressing or _fired or _touch_id < 0:
        return
    var moved: float = point.distance_to(_touch_start)
    if _touch_group == Catalog.GROUP_AVERSION and moved >= SWIPE_DISTANCE:
        _fired = true
        strike_requested.emit(_touch_id)
    elif _touch_group == Catalog.GROUP_CRAVING and moved > HOLD_CANCEL_DISTANCE:
        _fired = true
        _touch_id = -1
        hint_requested.emit(Copy.MSG_CANCELLED)
        queue_redraw()


func _release() -> void:
    if not _pressing:
        return
    var id: int = _touch_id
    var group: String = _touch_group
    var fired: bool = _fired
    _pressing = false
    _fired = false
    _touch_id = -1
    _press_time = 0.0
    queue_redraw()
    if fired:
        return
    if id < 0:
        select_none()
        return
    if group == Catalog.GROUP_CRAVING:
        hint_requested.emit(Copy.MSG_HOLD_SHORT)
    elif group == Catalog.GROUP_AVERSION:
        selected_id = id
        selection_changed.emit(id)
        queue_redraw()
        hint_requested.emit(Copy.MSG_SELECTED)
    elif group == Catalog.GROUP_NEUTRAL:
        hint_requested.emit(Copy.MSG_NEUTRAL % Catalog.text_of(_label_of(id)))


func _process(delta: float) -> void:
    _animate(delta)
    if not _holding():
        return
    if not _has_id(_touch_id):
        _touch_id = -1
        _pressing = false
        queue_redraw()
        return
    _press_time += delta
    queue_redraw()
    if _press_time >= HOLD_SECONDS:
        _fired = true
        grab_requested.emit(_touch_id)


## Advances decorative motion only. With reduce_motion on nothing is animated.
func _animate(delta: float) -> void:
    if reduce_motion:
        if not _bursts.is_empty():
            _bursts.clear()
            queue_redraw()
        return
    _anim_time += delta
    var alive: Array = []
    for burst in _bursts:
        var b: Dictionary = burst
        b["age"] = float(b["age"]) + delta
        if float(b["age"]) < BURST_SECONDS:
            alive.append(b)
    _bursts = alive
    queue_redraw()


## Starts a decorative burst at a screen position (no effect when reduce_motion is on).
func add_burst(at: Vector2) -> void:
    if reduce_motion or at.x < 0.0:
        return
    _bursts.append({"at": at, "age": 0.0})
    queue_redraw()


func burst_count() -> int:
    return _bursts.size()


func _has_id(id: int) -> bool:
    return _label_of(id) != ""


func _group_of_id(id: int) -> String:
    if id < 0:
        return ""
    return Catalog.group_of(_label_of(id))


func _label_of(id: int) -> String:
    var thoughts: Array = state.get("thoughts", [])
    for thought in thoughts:
        if int(thought["id"]) == id:
            return String(thought["label"])
    return ""


func _update_name() -> void:
    var on_screen: int = 0
    var inside: int = 0
    var gold: int = 0
    var red: int = 0
    if not state.is_empty():
        var counts: Dictionary = Rules.group_counts(state)
        on_screen = Rules.on_screen_count(state)
        inside = Rules.ring_thoughts(state).size()
        gold = int(counts.get(Catalog.GROUP_CRAVING, 0))
        red = int(counts.get(Catalog.GROUP_AVERSION, 0))
    accessibility_name = "Courtyard: %d thoughts on screen, %d inside the ring, %d gold, %d red. Hold a gold thought to grab it. Swipe across a red thought, or select it and press Push away, to strike it." % [on_screen, inside, gold, red]


# --- Drawing -----------------------------------------------------------------

func _draw() -> void:
    var centre: Vector2 = size * 0.5
    var k: float = _scale_factor()
    var ring: float = float(state.get("ring", 96.0))
    draw_circle(centre, Rules.EDGE_RADIUS * k + 4.0, Palette.GROUND)
    draw_arc(centre, Rules.EDGE_RADIUS * k + 4.0, 0.0, TAU, 96, Palette.RING_LINE, 1.5)
    draw_circle(centre, ring * k, Palette.RING_BAND)
    draw_arc(centre, ring * k, 0.0, TAU, 96, Palette.RING_LINE, 3.0)
    draw_circle(centre, Rules.CENTRE_RADIUS * k, Palette.CENTRE)
    if state.is_empty():
        return
    var thoughts: Array = state["thoughts"]
    for thought in thoughts:
        _draw_thought(thought)
    _draw_bursts()
    _draw_hold_progress()
    _draw_held(centre)


func _draw_bursts() -> void:
    for burst in _bursts:
        var b: Dictionary = burst
        var t: float = clampf(float(b["age"]) / BURST_SECONDS, 0.0, 1.0)
        draw_arc(b["at"], lerpf(10.0, BURST_MAX_RADIUS, t), 0.0, TAU, 32,
            Color(Palette.INK, 1.0 - t), 3.0)


func _draw_thought(thought: Dictionary) -> void:
    var label: String = String(thought["label"])
    var at: Vector2 = _to_screen(thought) + _wobble(int(thought["id"]))
    var radius: float = BASE_THOUGHT_RADIUS * pow(SHRINK_PER_GENERATION, float(thought["gen"]))
    if int(thought["id"]) == selected_id:
        draw_arc(at, radius + 7.0, 0.0, TAU, 32, Palette.INK, 3.0)
    var fill: Color = _fill_for(Catalog.group_of(label))
    var shape: String = Catalog.shape_of(label)
    if shape == "circle":
        draw_circle(at, radius, fill)
        draw_arc(at, radius, 0.0, TAU, 32, Palette.OUTLINE, 2.0)
        return
    var points: PackedVector2Array = _polygon_for(shape, at, radius)
    draw_colored_polygon(points, fill)
    var outline: PackedVector2Array = points.duplicate()
    outline.append(points[0])
    draw_polyline(outline, Palette.OUTLINE, 2.0)


## Visual wobble offset for one thought; zero when reduce_motion is on.
func _wobble(id: int) -> Vector2:
    if reduce_motion:
        return Vector2.ZERO
    var phase: float = float(id) * 0.7
    return Vector2(sin(_anim_time * WOBBLE_SPEED + phase), cos(_anim_time * WOBBLE_SPEED * 0.9 + phase)) * WOBBLE_PX


func _polygon_for(shape: String, at: Vector2, r: float) -> PackedVector2Array:
    var points := PackedVector2Array()
    if shape == "diamond":
        points = PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0),
            at + Vector2(0, r), at + Vector2(-r, 0)])
    elif shape == "star":
        for i in range(10):
            var angle: float = -PI * 0.5 + float(i) * TAU / 10.0
            var reach: float = r if i % 2 == 0 else r * 0.45
            points.append(at + Vector2(cos(angle), sin(angle)) * reach)
    elif shape == "jagged arrow":
        points = PackedVector2Array([at + Vector2(0, -r), at + Vector2(0.9 * r, 0.6 * r),
            at + Vector2(0.4 * r, 0.4 * r), at + Vector2(0, 0.8 * r),
            at + Vector2(-0.4 * r, 0.4 * r), at + Vector2(-0.9 * r, 0.6 * r)])
    else:
        points = PackedVector2Array([at + Vector2(-r, -r), at + Vector2(r, -r),
            at + Vector2(r, r), at + Vector2(-r, r)])
    return points


func _fill_for(group: String) -> Color:
    if group == Catalog.GROUP_CRAVING:
        return Palette.GOLD
    if group == Catalog.GROUP_AVERSION:
        return Palette.RED
    return Palette.SLATE


func _draw_hold_progress() -> void:
    if not _holding():
        return
    for thought in state["thoughts"]:
        if int(thought["id"]) == _touch_id:
            var progress: float = hold_progress()
            draw_arc(_to_screen(thought), 27.0, -PI * 0.5, -PI * 0.5 + TAU * progress,
                40, Palette.INK, 3.0)
            return


## Status in the bottom-left corner, outside the circle: clutter, thoughts to come,
## the fading held number and any hold in progress. Bottom-right holds the action button.
func _draw_held(_centre: Vector2) -> void:
    if state.is_empty():
        return
    var lines: Array = [
        "Clutter %d/%d" % [int(state["clutter"]), Rules.CLUTTER_LIMIT],
        "%d to come" % Rules.remaining_to_arrive(state),
    ]
    var held: float = float(state.get("held", 0.0))
    if held >= 1.0:
        # The fade is not drawn: the held number is always fully visible (reduce motion is the default look).
        lines.append("+%d held" % int(held))
    if hold_progress() > 0.0:
        lines.append("Holding %d%%" % roundi(hold_progress() * 100.0))
    var font: Font = ThemeDB.fallback_font
    var line_h: float = font.get_height(22)
    for i in range(lines.size()):
        var y: float = size.y - 10.0 - (lines.size() - 1 - i) * line_h
        draw_string(font, Vector2(8.0, y), String(lines[i]), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 22, Palette.INK)
