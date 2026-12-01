extends SceneTree
## Non-text contrast on the harbor board (WCAG 1.4.11): every mark that carries
## information reaches 3:1 against the water behind it. Water is checked as the plain
## sea token and as the sea with the darkest grain the texture can add. Wave arcs
## (2 px, 16 % alpha, decorative) are not counted. The warm wood fill sits inside the
## walnut edge, so the edge is the tested mark; shadows and grain carry no information.
const Board = preload("res://scripts/harbor_board.gd")
const Look = preload("res://scripts/kit/skin.gd")
const MIN_RATIO: float = 3.0

var checks: int = 0
var failures: int = 0


func _initialize() -> void:
    var watchdog := create_timer(30.0)
    watchdog.timeout.connect(func() -> void:
        push_error("board contrast watchdog")
        quit(1))
    _run()


## Source-over compositing of an RGBA colour onto an opaque background.
func _over(fg: Color, bg: Color) -> Color:
    return Color(fg.r * fg.a + bg.r * (1.0 - fg.a), fg.g * fg.a + bg.g * (1.0 - fg.a),
        fg.b * fg.a + bg.b * (1.0 - fg.a), 1.0)


func _waters() -> Dictionary:
    var grain := Color(Board.GRAIN_TINT.r, Board.GRAIN_TINT.g, Board.GRAIN_TINT.b,
        Board.GRAIN_STRENGTH * Board.GRAIN_MODULATE)
    var grained: Color = _over(grain, Board.SEA)
    return {
        "sea": Board.SEA,
        "sea+darkest grain": grained,
    }


## A translucent mark is composited over each water variant before measuring.
func _check(label: String, mark: Color) -> void:
    for water_name in _waters():
        var water: Color = _waters()[water_name]
        var ratio: float = Look.contrast(_over(mark, water), water)
        checks += 1
        print("%-34s on %-18s %.2f:1" % [label, water_name, ratio])
        if ratio < MIN_RATIO:
            failures += 1
            push_error("FAIL: %s is %.2f:1 on %s (need %.1f:1)" % [label, ratio, water_name, MIN_RATIO])


func _run() -> void:
    _check("island outline (INK_EDGE)", Board.INK_EDGE)
    _check("letter badge (INK_EDGE)", Board.INK_EDGE)
    _check("selected dark ring (INK_EDGE)", Board.INK_EDGE)
    _check("selected light ring (BRASS_LIGHT)", Board.BRASS_LIGHT)
    _check("over-full ring (ERROR_LIGHT)", Board.ERROR_LIGHT)
    _check("plank edge (WALNUT)", Board.WALNUT)
    _check("hint line (HINT)", Board.HINT)
    _check("island disc (SAND)", Board.SAND)
    _check("finished island rim (DONE_RIM)", Board.DONE_RIM)
    _check("guide line (GUIDE)", Board.GUIDE)
    print("board contrast checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
