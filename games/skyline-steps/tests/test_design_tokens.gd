extends SceneTree
## Design tokens: each colour named in main.gd must appear in DESIGN.md's colour table
## with the same hex, and the text/background pairs the screens use must meet WCAG AA
## (4.5:1 for normal text).
const DESIGN_PATH: String = "res://DESIGN.md"
const MAIN_PATH: String = "res://scripts/main.gd"
const MIN_CONTRAST: float = 4.5
const TOKENS: Dictionary = {
    "PAPER": "FAF4E8",
    "SURFACE": "FFFDF7",
    "SURFACE_ALT": "EFE5CF",
    "PEER": "F5EDDB",
    "SELECTED": "FBD6A0",
    "INK": "1E2847",
    "INK_MUTED": "555C73",
    "ACCENT": "EE8E45",
    "ERROR": "A8322A",
    "SUCCESS": "2E6F4E",
}
const PAIRS: Array = [
    ["INK", "PAPER"],
    ["INK", "SURFACE"],
    ["INK", "SURFACE_ALT"],
    ["INK", "PEER"],
    ["INK", "SELECTED"],
    ["INK", "ACCENT"],
    ["ERROR", "SURFACE"],
    ["SUCCESS", "SURFACE"],
    ["INK_MUTED", "PAPER"],
]
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        print("FAIL: " + message)


func _initialize() -> void:
    var design := FileAccess.get_file_as_string(DESIGN_PATH)
    var main_src := FileAccess.get_file_as_string(MAIN_PATH)
    expect(not design.is_empty(), "could not read %s" % DESIGN_PATH)
    expect(not main_src.is_empty(), "could not read %s" % MAIN_PATH)
    var design_lower := design.to_lower()
    for name in TOKENS:
        var hex: String = TOKENS[name]
        expect(design_lower.contains(hex.to_lower()), "%s #%s is missing from DESIGN.md" % [name, hex])
        var found := _main_hex(main_src, name)
        expect(found != "", "main.gd has no const %s = Color(\"#hex\") line" % name)
        expect(found == hex, "main.gd %s is #%s, DESIGN.md says #%s" % [name, found, hex])
    for pair in PAIRS:
        var ratio := _contrast(_color(TOKENS[pair[0]]), _color(TOKENS[pair[1]]))
        expect(ratio >= MIN_CONTRAST, "%s on %s contrast %.2f is below %.1f" % [pair[0], pair[1], ratio, MIN_CONTRAST])
    print("design token checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)


## Hex (upper case, no #) from `const NAME = Color("#HEX")` in main.gd, or "".
static func _main_hex(source: String, name: String) -> String:
    var re := RegEx.new()
    re.compile("(?m)^const %s = Color\\(\"#([0-9A-Fa-f]{6})\"\\)" % name)
    var hit := re.search(source)
    if hit == null:
        return ""
    return hit.get_string(1).to_upper()


static func _color(hex: String) -> Color:
    return Color("#" + hex)


## WCAG 2.x relative luminance from sRGB channels.
static func _luminance(c: Color) -> float:
    return 0.2126 * _linear(c.r) + 0.7152 * _linear(c.g) + 0.0722 * _linear(c.b)


static func _linear(channel: float) -> float:
    if channel <= 0.03928:
        return channel / 12.92
    return pow((channel + 0.055) / 1.055, 2.4)


static func _contrast(a: Color, b: Color) -> float:
    var la := _luminance(a)
    var lb := _luminance(b)
    return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)
