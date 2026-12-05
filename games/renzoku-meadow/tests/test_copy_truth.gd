extends SceneTree
## Player-facing copy says "bar", never "dot". Every string literal passed to tr(...) or
## _t(...) in the listed scripts, and every key in the string table, must avoid the whole
## word "dot" or "dots" (any case). Code identifiers such as level["dots"] are not copy and
## are not scanned.
const SCRIPTS := ["main.gd", "rules.gd", "conflict.gd", "hints.gd", "neighbours_text.gd"]
const TABLE := "res://i18n/strings.csv"
const SCRIPT_DIR := "res://scripts/"
var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + what)


func _is_bad(text: String, pattern: RegEx) -> bool:
    return pattern.search(text) != null


func _initialize() -> void:
    var pattern := RegEx.create_from_string("(?i)\\bdots?\\b")
    var literal := RegEx.create_from_string("(?:\\btr|\\b_t)\\(\\s*\"((?:[^\"\\\\]|\\\\.)*)\"")
    expect(pattern != null and literal != null, "copy patterns compile")

    for name in SCRIPTS:
        var path: String = SCRIPT_DIR + name
        expect(FileAccess.file_exists(path), "%s exists" % path)
        var source: String = FileAccess.get_file_as_string(path)
        expect(not source.is_empty(), "%s is readable" % path)
        for found in literal.search_all(source):
            var text: String = found.get_string(1)
            expect(not _is_bad(text, pattern), "%s: copy literal avoids 'dot' wording: '%s'" % [path, text])

    var file := FileAccess.open(TABLE, FileAccess.READ)
    expect(file != null, "string table %s opens" % TABLE)
    if file != null:
        var header: PackedStringArray = file.get_csv_line()
        expect(header.size() >= 1 and header[0] == "keys", "string table header starts with 'keys'")
        while not file.eof_reached():
            var row: PackedStringArray = file.get_csv_line()
            if row.size() == 0 or row[0].strip_edges().is_empty():
                continue
            expect(not _is_bad(row[0], pattern), "string table key avoids 'dot' wording: '%s'" % row[0])

    print("test_copy_truth: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
