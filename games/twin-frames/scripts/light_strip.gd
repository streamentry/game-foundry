extends Control
## The lifetime light log as eight squares, one per light tier. Reached tiers are
## filled with their tier colour and numbered; unreached tiers are outlined only.
## Visual only: it reads the flags it is given and never changes records.

const Palette = preload("res://scripts/palette.gd")

const TIER_COUNT: int = 8
const SQUARE_PX: float = 32.0
const PITCH_PX: float = 36.0
const STRIP_HEIGHT: float = 40.0
const NUMBER_PX: int = 16
const EDGE_WIDTH: int = 2
const RADIUS: int = 8

## Index 0 is unused; index t is true when tier t has been reached.
var reached: Array = []


func _init() -> void:
    custom_minimum_size = Vector2(TIER_COUNT * PITCH_PX, STRIP_HEIGHT)
    mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_reached(flags: Array) -> void:
    reached = flags.duplicate()
    queue_redraw()


func _draw() -> void:
    var font: Font = ThemeDB.fallback_font
    for tier in range(1, TIER_COUNT + 1):
        var origin := Vector2((tier - 1) * PITCH_PX, (STRIP_HEIGHT - SQUARE_PX) * 0.5)
        var rect := Rect2(origin, Vector2(SQUARE_PX, SQUARE_PX))
        var is_reached: bool = tier < reached.size() and bool(reached[tier])
        var fill: Color = Palette.tier_fill(tier) if is_reached else Color(0, 0, 0, 0)
        var ink: Color = Palette.tier_ink(tier) if is_reached else Palette.INK_MUTED
        draw_style_box(Palette.box(fill, Palette.PANEL_EDGE, EDGE_WIDTH, RADIUS), rect)
        if font != null:
            var baseline := Vector2(origin.x, origin.y + SQUARE_PX * 0.5 + NUMBER_PX * 0.35)
            draw_string(font, baseline, str(tier), HORIZONTAL_ALIGNMENT_CENTER, SQUARE_PX, NUMBER_PX, ink)
