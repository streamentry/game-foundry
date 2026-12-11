extends SceneTree
## Every character the game can show must exist in Godot's built-in fallback
## font. Symbols outside it only render through system fallback, which we
## do not allow (no SystemFont, no platform-dependent glyphs).
const Main = preload("res://scripts/main.gd")
const Palette = preload("res://scripts/palette.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Records = preload("res://scripts/records.gd")

var checks: int = 0
var failures: int = 0
var seen: Dictionary = {}
var sources: Dictionary = {}


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    # Constant strings and templates the game can show.
    for name in Palette.TIER_NAMES:
        _add("tier name", str(name))
    for glyph in Palette.TIER_GLYPHS:
        _add("tier glyph", str(glyph))
    for line in Main.HELP_LINES:
        _add("how to play", str(line))
    for text in [Main.TITLE, Main.MSG_START, Main.MSG_MOVED, Main.MSG_EXPOSED, Main.MSG_NO_PAIR,
            Main.MSG_NO_MOVE, Main.MSG_NEW_GAME, Main.MSG_UNDO, Main.MSG_UNDO_EMPTY, Main.MSG_OVER,
            Main.OVER_HELP, Main.CONFIRM_TEXT, "Up", "Left", "Down", "Right", "Undo", "Restart",
            "How to play", "Close", "New game", "Reduce motion", "Settings", "Text size",
            "How to play", "No moves left", "FRAME A", "FRAME B", "Start new game", "Cancel",
            "100%", "125%", "150%"]:
        _add("ui text", text)
    for text in [Main.MSG_NO_SUGGESTION, Main.MSG_SUGGEST_AGAIN, Main.MSG_SUGGEST_HINT, Main.MSG_FIRST_EVER % "Eclipse",
            Main.MSG_LIGHT_LOG, Main.LABEL_RULES, Main.LABEL_SUGGEST, Main.LABEL_SOUND, Main.LABEL_VIBRATION,
            Main.SPOKEN_RULES, Main.SPOKEN_SUGGEST, Main.SOUND_HINT, Main.VIBRATION_HINT]:
        _add("moment and light log text", text)
    var light_sample: Dictionary = Records.note_state(Records.empty(), {"a": [1, 8], "b": [], "score": 0})
    _add("light log summary", Records.summary_line(light_sample))
    _add("light log counts", Records.counts_line(light_sample))
    _add("score template", Main.SCORE_TEMPLATE % [1234, 5678])
    _add("moves template", Main.MOVES_TEMPLATE % [12, 3])
    _add("game over template", Main.OVER_TEMPLATE % [42, 42])

    # Every Label and Button text in a freshly built scene, with every overlay
    # visible, plus a board in which pairs and every tier are on screen.
    var packed: PackedScene = load("res://scenes/main.tscn")
    var scene: Control = packed.instantiate()
    root.add_child(scene)
    await process_frame
    var sample: Dictionary = Rules.new_game(20261129)
    sample["a"] = [1, 2, 3, 4, 5, 6, 7, 8, 1, 2, 3, 4, 5, 6, 7, 0]
    sample["b"] = [1, 0, 3, 0, 5, 0, 7, 0, 1, 2, 3, 4, 5, 6, 7, 0]
    scene.set("state", sample)
    scene.call("_refresh")
    for layer in ["help_layer", "over_layer"]:
        (scene.get(layer) as Control).visible = true
    scene.call("_refresh")
    await process_frame
    _collect(scene, "scene")
    if scene.get("confirm") != null:
        var dialog: ConfirmationDialog = scene.get("confirm")
        _add("confirm text", dialog.dialog_text)
        _add("confirm ok", dialog.ok_button_text)
    scene.queue_free()

    # The fallback font must cover every character in every source string.
    var font: Font = ThemeDB.fallback_font
    expect(font != null, "the engine fallback font is available")
    var missing: Array = []
    for cp in seen.keys():
        if cp < 32:
            continue
        if font != null and not font.has_char(cp):
            missing.append("U+%04X '%s' in %s" % [cp, char(cp), sources[cp]])
    for item in missing:
        push_error("FAIL: not in fallback font: " + item)
    expect(missing.is_empty(), "every displayable character is in the fallback font")

    # Scripts must not depend on system fonts.
    for path in _script_paths("res://scripts"):
        var text: String = FileAccess.get_file_as_string(path)
        expect(not text.contains("SystemFont"), "%s does not use SystemFont" % path)

    var glyphs: String = ""
    var keys: Array = seen.keys()
    keys.sort()
    for cp in keys:
        if cp >= 32:
            glyphs += char(cp)
    print("Glyph set checked (%d distinct): %s" % [keys.size(), glyphs])
    print("Glyphs: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)


func _collect(node: Node, where: String) -> void:
    if node is Label:
        _add("%s label" % where, (node as Label).text)
    elif node is BaseButton:
        _add("%s button" % where, (node as BaseButton).text)
    elif node is RichTextLabel:
        _add("%s rich text" % where, (node as RichTextLabel).text)
    for child in node.get_children():
        _collect(child, where)


func _add(source: String, text: String) -> void:
    for cp in _codepoints(text):
        if not seen.has(cp):
            seen[cp] = source
            sources[cp] = source


func _codepoints(text: String) -> Array:
    var out: Array = []
    for i in range(text.length()):
        out.append(text.unicode_at(i))
    return out


func _script_paths(folder: String) -> Array:
    var out: Array = []
    for file in DirAccess.get_files_at(folder):
        if file.ends_with(".gd"):
            out.append(folder.path_join(file))
    return out
