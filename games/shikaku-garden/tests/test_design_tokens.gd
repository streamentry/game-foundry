extends SceneTree
## Design evidence: DESIGN.md against the code. Every colour that scripts/main.gd
## sets (named constants and COLORS) is in the DESIGN.md colour table, the first 14
## token rows are the colours main.gd uses by name, the bed_1..8 row equals COLORS in
## order, the text pairs meet 4.5:1, every typography row is at least 16 px, and
## README.md states the shipped garden count (100), not the store listing's minimum.

const MAIN_PATH := "res://scripts/main.gd"
const DESIGN_PATH := "res://DESIGN.md"
const README_PATH := "res://README.md"
const TEXT_FLOOR := 16
const TEXT_RATIO := 4.5
const NAMED_ROWS := 14
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    var watchdog := create_timer(60.0)
    watchdog.timeout.connect(func() -> void:
        push_error("design tokens test watchdog")
        quit(1))
    call_deferred("_run")


func _read(path: String) -> String:
    return FileAccess.get_file_as_string(path)


## const NAME = Color("#RRGGBB") in main.gd -> {NAME: "RRGGBB"}
func _main_named_colors(source: String) -> Dictionary:
    var named := {}
    var pattern := RegEx.create_from_string("const\\s+([A-Z_]+)\\s*=\\s*Color\\(\"#([0-9A-Fa-f]{6})\"\\)")
    for m in pattern.search_all(source):
        named[m.get_string(1)] = m.get_string(2).to_upper()
    return named


## The hex values inside `const COLORS: Array = [ ... ]` in main.gd, in order.
func _main_palette(source: String) -> Array:
    var hexes: Array = []
    var start := source.find("const COLORS")
    if start < 0:
        return hexes
    var block := source.substr(start, source.find("]", start) - start)
    for m in RegEx.create_from_string("Color\\(\"#([0-9A-Fa-f]{6})\"\\)").search_all(block):
        hexes.append(m.get_string(1).to_upper())
    return hexes


## Rows of the DESIGN.md colour table: [{token, hexes}] in table order.
func _design_rows(doc: String) -> Array:
    var rows: Array = []
    var start := doc.find("## 2. Color tokens")
    var end := doc.find("**Contrast", start)
    if start < 0 or end < 0:
        return rows
    var row_pattern := RegEx.create_from_string("^\\|\\s*`([a-z0-9_.]+)`\\s*\\|(.*)$")
    var hex_pattern := RegEx.create_from_string("`#([0-9A-Fa-f]{6})`")
    for line in doc.substr(start, end - start).split("\n"):
        var m := row_pattern.search(line.strip_edges())
        if m == null:
            continue
        var hexes: Array = []
        for h in hex_pattern.search_all(m.get_string(2)):
            hexes.append(h.get_string(1).to_upper())
        rows.append({"token": m.get_string(1), "hexes": hexes})
    return rows


func _row_hexes(rows: Array, token: String) -> Array:
    for row in rows:
        if row["token"] == token:
            return row["hexes"]
    return []


func _token_hex(rows: Array, token: String) -> String:
    var hexes := _row_hexes(rows, token)
    return hexes[0] if hexes.size() > 0 else ""


static func _linear(v: float) -> float:
    return v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4)


static func _luminance(hex: String) -> float:
    var c := Color("#" + hex)
    return 0.2126 * _linear(c.r) + 0.7152 * _linear(c.g) + 0.0722 * _linear(c.b)


static func _ratio(a: String, b: String) -> float:
    var la := _luminance(a)
    var lb := _luminance(b)
    return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


## Typography table rows of DESIGN.md: role -> every point size in its size cell
## (parenthesised grid sizes such as 4x4 are skipped).
func _type_sizes(doc: String) -> Dictionary:
    var sizes := {}
    var start := doc.find("## 3. Typography scale")
    var end := doc.find("## 4.", start)
    if start < 0 or end < 0:
        return sizes
    var number := RegEx.create_from_string("\\d+")
    for line in doc.substr(start, end - start).split("\n"):
        var cells := line.strip_edges().split("|")
        if cells.size() < 4:
            continue
        var role := cells[1].strip_edges()
        if role.is_empty() or role == "Role" or role.begins_with("---"):
            continue
        var found: Array = []
        var size_cell := RegEx.create_from_string("\\([^)]*\\)").sub(cells[2], "", true)
        for m in number.search_all(size_cell):
            found.append(m.get_string().to_int())
        sizes[role] = found
    return sizes


func _run() -> void:
    var main_src := _read(MAIN_PATH)
    var design := _read(DESIGN_PATH)
    var readme := _read(README_PATH)
    expect(not main_src.is_empty(), "main.gd is readable")
    expect(not design.is_empty(), "DESIGN.md is readable")
    expect(not readme.is_empty(), "README.md is readable")

    # (a) colour tokens
    var named := _main_named_colors(main_src)
    var palette := _main_palette(main_src)
    expect(named.size() == 13, "main.gd declares 13 named colours (%d)" % named.size())
    expect(palette.size() == 8, "COLORS holds 8 bed fills (%d)" % palette.size())
    var rows := _design_rows(design)
    expect(rows.size() >= NAMED_ROWS + 2, "DESIGN.md colour table has its token rows (%d)" % rows.size())
    var doc_hexes := {}
    for row in rows:
        for hex in row["hexes"]:
            doc_hexes[hex] = true
    var named_hexes := {}
    for key in named:
        named_hexes[named[key]] = true
    for key in named:
        expect(doc_hexes.has(named[key]), "main.gd %s %s is in DESIGN.md" % [key, named[key]])
    for hex in palette:
        expect(doc_hexes.has(hex), "COLORS fill %s is in DESIGN.md" % hex)
    for i in range(mini(NAMED_ROWS, rows.size())):
        var row: Dictionary = rows[i]
        var hex := _token_hex(rows, row["token"])
        expect(named_hexes.has(hex), "token %s (%s) is used by main.gd" % [row["token"], hex])
    var beds := _row_hexes(rows, "bed_1..8")
    expect(beds == palette, "bed_1..8 row equals COLORS in order")
    var glow := _row_hexes(rows, "glow")
    expect(glow.size() == 1 and glow[0] == named.get("GLOW", ""), "glow row equals main.gd GLOW")

    # (a) text contrast, computed from the documented tokens
    var pairs := [["ink", "bg"], ["ink", "surface"], ["ink_muted", "bg"], ["ink_muted", "surface_alt"],
            ["accent_ink", "accent"], ["accent_ink", "accent_hover"], ["error", "surface"], ["success", "surface"]]
    for pair in pairs:
        var text_hex := _token_hex(rows, pair[0])
        var back_hex := _token_hex(rows, pair[1])
        expect(not text_hex.is_empty() and not back_hex.is_empty(), "%s and %s are documented" % [pair[0], pair[1]])
        if text_hex.is_empty() or back_hex.is_empty():
            continue
        var ratio := _ratio(text_hex, back_hex)
        expect(ratio >= TEXT_RATIO, "%s on %s is %.2f:1" % [pair[0], pair[1], ratio])
    for hex in beds:
        var bed_ratio := _ratio(_token_hex(rows, "ink"), hex)
        expect(bed_ratio >= TEXT_RATIO, "ink on bed %s is %.2f:1" % [hex, bed_ratio])

    # (b) typography: no player text row below 16 px
    var sizes := _type_sizes(design)
    for role in ["Kicker", "Title", "Heading", "Body", "Button", "Caption", "Cell digit"]:
        expect(sizes.has(role), "typography table lists %s" % role)
        for px in sizes.get(role, []):
            expect(px >= TEXT_FLOOR, "%s is %d px, at least %d" % [role, px, TEXT_FLOOR])

    # (c) README garden count
    expect(readme.contains("100"), "README states the 100-garden count")
    expect(not readme.contains("sixty original"), "README no longer says sixty original boards")

    print("design tokens checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
