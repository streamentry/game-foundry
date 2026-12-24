extends Control
## Ships. On the chart: every straight run of one to three ship squares is one painted ship;
## a bent or longer run is drawn as separate wooden tiles, so it never looks like a real ship.
## A run with a given square is also tiles until its length is certain, because the given may be
## part of a longer ship and the drawing must not say otherwise.
## In the tray: the three ships to find, each ticked once a ship of that length is on the chart.
## A tick says "placed", not "in the right place".

const Rules = preload("res://scripts/rules.gd")
const SHIPS := {
    1: preload("res://assets/art/ship1.png"),
    2: preload("res://assets/art/ship2.png"),
    3: preload("res://assets/art/ship3.png"),
}
const PIECE = preload("res://assets/art/piece.png")
const FLEET := [3, 2, 1]
const INK := Color("#17304A")
const CREAM := Color("#FBEFD6")
const BRASS := Color("#F0C267")

var tray: bool = false
var ships: Array = []
var origin := Vector2.ZERO
var cell: float = 48.0
var columns: int = 5
var placed: Dictionary = {}


func _ready() -> void:
    resized.connect(queue_redraw)


## Runs of joined ship squares: {"cells": sorted Array, "ship": true when it is a real shape}.
static func runs(entries: Array, givens: Array = [], solved: bool = false) -> Array:
    var out: Array = []
    for component in Rules._components(entries):
        var members: Array = component.duplicate()
        members.sort()
        var shape: bool = members.size() <= 3 and Rules._straight(members)
        var has_given: bool = members.any(func(index: int) -> bool: return givens.has(index))
        out.append({"cells": members, "ship": shape and (solved or not has_given or _closed(members, entries))})
    return out


## True when a straight run cannot grow: it is three long, or water or the edge is at every open end.
static func _closed(members: Array, entries: Array) -> bool:
    if members.size() >= 3:
        return true
    for index in members:
        for next in Rules.neighbors(index):
            if members.has(next) or int(entries[next]) == 2:
                continue
            var step: int = absi(int(next) - int(index))
            if members.size() == 1 or step == int(members[1]) - int(members[0]):
                return false
    return true


func show_fleet(entries: Array, givens: Array, solved: bool, across: int, at: Vector2, side: float) -> void:
    ships = runs(entries, givens, solved)
    columns = across
    origin = at
    cell = side
    queue_redraw()


func show_tray(entries: Array, givens: Array = [], solved: bool = false) -> void:
    placed = {}
    for run in runs(entries, givens, solved):
        if run["ship"]:
            placed[run["cells"].size()] = true
    var words: Array[String] = []
    for length in FLEET:
        words.append(_t("%d-square ship: placed" if placed.has(length) else "%d-square ship: not placed") % length)
    accessibility_name = _t("Fleet to find")
    accessibility_description = ". ".join(words) + "."
    queue_redraw()


func _draw() -> void:
    if tray:
        _draw_tray()
        return
    for run in ships:
        if run["ship"]:
            _draw_ship(run["cells"])
        else:
            for index in run["cells"]:
                var corner: Vector2 = origin + Vector2(int(index) % columns, int(index) / columns) * cell
                draw_texture_rect(PIECE, Rect2(corner + Vector2.ONE * cell * 0.1, Vector2.ONE * cell * 0.8), false)


func _draw_ship(members: Array) -> void:
    var first: int = members[0]
    var last: int = members[members.size() - 1]
    var down: bool = members.size() > 1 and last - first >= columns
    var a: Vector2 = origin + Vector2(first % columns, first / columns) * cell
    var b: Vector2 = origin + Vector2(last % columns + 1, last / columns + 1) * cell
    var center: Vector2 = (a + b) * 0.5
    _paint(members.size(), center, cell, PI * 0.5 if down else 0.0, 1.0)


## One ship, `length` squares long, with a soft shadow on the paper.
func _paint(length: int, center: Vector2, side: float, turn: float, strength: float) -> void:
    var picture: Texture2D = SHIPS[length]
    var long: float = side * (float(length) - 0.12)
    var wide: float = minf(long * float(picture.get_height()) / float(picture.get_width()), side * 0.9)
    long = wide * float(picture.get_width()) / float(picture.get_height())
    var box := Rect2(Vector2(-long, -wide) * 0.5, Vector2(long, wide))
    draw_set_transform(center + Vector2(2, 4), turn)
    draw_texture_rect(picture, box, false, Color(0.06, 0.03, 0.0, 0.35 * strength))
    draw_set_transform(center, turn)
    draw_texture_rect(picture, box, false, Color(1, 1, 1, strength))
    draw_set_transform(Vector2.ZERO)


func _draw_tray() -> void:
    var side: float = minf(size.y - 8.0, (size.x - 60.0) / 6.0)
    var gap: float = side * 0.55
    var x: float = (size.x - side * 6.0 - gap * 2.0) * 0.5
    for length in FLEET:
        var center := Vector2(x + side * float(length) * 0.5, size.y * 0.5)
        var done: bool = placed.has(length)
        _paint(length, center, side, 0.0, 0.45 if done else 1.0)
        if done:
            draw_circle(center, 14.0, INK)
            draw_arc(center, 14.0, 0.0, TAU, 32, BRASS, 2.0, true)
            draw_polyline(PackedVector2Array([center + Vector2(-6, 0), center + Vector2(-1.5, 5), center + Vector2(7, -6)]), CREAM, 3.0, true)
        x += side * float(length) + gap


static func _t(text: String) -> String:
    return str(TranslationServer.translate(text))
