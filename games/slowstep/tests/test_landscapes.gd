extends SceneTree
## Landscape names and the collection line: every family has a unique readable name,
## names are deterministic, the Gallery lists landscapes in first-painted order from
## finished walks only, the collection sentence has the right shape and no hidden-rule
## word, and generation is unchanged (family follows the seed). A short scene check
## confirms the gallery entries, the view summary and the walk caption carry the names.

const Painting = preload("res://scripts/painting.gd")
const Gallery = preload("res://scripts/gallery.gd")
const Rules = preload("res://scripts/slowstep_rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Copy = preload("res://scripts/copy.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + what)


func _initialize() -> void:
    call_deferred("_run")


func _wipe() -> void:
    for path in [Progress.FILE_PATH, Progress.FILE_PATH + ".tmp", Progress.LEGACY_PATH]:
        if FileAccess.file_exists(path):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _frames(count: int) -> void:
    for i in range(count):
        await process_frame


func _run() -> void:
    _wipe()
    _name_checks()
    _generation_checks()
    _collection_checks()
    await _scene_checks()
    _wipe()
    print("Slowstep landscapes: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)


func _name_checks() -> void:
    var seen: Dictionary = {}
    for key in Painting.FAMILIES:
        var name: String = str(Painting.FAMILY_NAMES.get(key, ""))
        expect(not name.is_empty(), "family '%s' has a display name" % key)
        expect(not seen.has(name), "display name '%s' is unique" % name)
        seen[name] = true
    expect(Painting.FAMILY_NAMES.size() == Painting.FAMILIES.size(), "every name belongs to a family")
    for seed_value in [0, 1, 2, 3, 7, 999999, 123456]:
        expect(Painting.display_name(seed_value) == Painting.display_name(seed_value), "display name is deterministic for seed %d" % seed_value)
        expect(Painting.display_name(seed_value) == str(Painting.FAMILY_NAMES[Painting.family_name(seed_value)]),
            "display name matches the family for seed %d" % seed_value)
    for landscape_name in Painting.FAMILY_NAMES.values():
        expect(_hidden_word(str(landscape_name)) == "", "landscape name '%s' contains no hidden-rule word" % landscape_name)


## Generation is not touched: the family still follows the seed, and the piece count is the walk length.
func _generation_checks() -> void:
    var families: Array = Painting.FAMILIES
    for seed_value in [0, 1, 5, 6, 7, 42, 1000003]:
        expect(Painting.family_name(seed_value) == families[posmod(seed_value, families.size())],
            "family follows the seed for seed %d" % seed_value)
        var scene: Dictionary = Painting.landscape(seed_value, 20)
        expect(scene["family"] == Painting.family_name(seed_value), "landscape family matches family_name for seed %d" % seed_value)
        expect((scene["pieces"] as Array).size() == 20, "a 20-step walk has 20 pieces for seed %d" % seed_value)


## First hidden-rule word found in the text, or "" (substring match, case ignored).
func _hidden_word(text: String) -> String:
    for word in Copy.HIDDEN_RULE_WORDS:
        if text.to_lower().contains(str(word)):
            return str(word)
    return ""


func _record(seed_value: int, n: int) -> Dictionary:
    return Gallery.record_of(Rules.new_walk(seed_value, "normal", 20), n)


func _collection_checks() -> void:
    expect(Gallery.collection_line({"walks": []}) == "", "no finished walks gives no collection line")
    expect(Gallery.families_painted({"walks": []}).is_empty(), "no finished walks paints no families")
    # Seeds 1 and 7 are both River; 0 is Hills; 3 is Coast. Oldest record first.
    var data: Dictionary = {"walks": [_record(1, 1), _record(0, 2), _record(7, 3), _record(3, 4)]}
    expect(Gallery.families_painted(data) == ["river", "hills", "coast"], "families are unique and in first-painted order")
    var line: String = Gallery.collection_line(data)
    expect(line == "Landscapes painted: 3 of 6: River, Hills, Coast.", "collection line format: '%s'" % line)
    expect(_hidden_word(line) == "", "the collection line contains no hidden-rule word")
    var all_six: Dictionary = {"walks": []}
    for seed_value in range(6):
        all_six["walks"].append(_record(seed_value, seed_value + 1))
    expect(Gallery.collection_line(all_six).begins_with("Landscapes painted: 6 of 6: "), "all six landscapes are counted")
    var unfinished: Dictionary = {"walks": [], "current": _record(2, 9)}
    expect(Gallery.collection_line(unfinished) == "", "a walk still in progress is not listed")


## Gallery entries, the view summary and the walk caption carry the landscape name.
func _scene_checks() -> void:
    var vp := SubViewport.new()
    vp.size = Vector2i(414, 896)
    vp.gui_embed_subwindows = true
    root.add_child(vp)
    var app = load("res://scenes/main.tscn").instantiate()
    vp.add_child(app)
    await _frames(3)
    expect(not app.collection_label.visible, "the collection line is hidden before any walk is finished")
    app._on_length_pressed("short")
    app._on_step_pressed()
    expect(app.walk_caption.text == "Short walk, 20 steps. Landscape: %s." % Painting.display_name(int(app.state["seed"])),
        "the walk caption names the landscape during a walk")
    for i in range(19):
        app._clock_base_ms += 2000
        app._on_step_pressed()
    expect(Rules.is_done(app.state), "the Short walk finishes")
    app._show_page("gallery")
    await _frames(2)
    expect(app.collection_label.visible and app.collection_label.text == Gallery.collection_line(app.data),
        "the gallery shows the collection line once a walk is finished")
    var entry: Button = app.gallery_list.get_child(0)
    var n: int = int(app.data["walks"][app.data["walks"].size() - 1]["n"])
    var landscape_name: String = Painting.display_name(int(app.state["seed"]))
    expect(entry.text.begins_with("Walk %d · %s, Short, " % [n, landscape_name]),
        "the gallery entry names the landscape: '%s'" % entry.text)
    app._open_painting(n)
    expect(app.view_summary.text.begins_with("Walk %d · %s, 20 of 20 steps." % [n, landscape_name]),
        "the view summary names the landscape: '%s'" % app.view_summary.text)
    app.queue_free()
    vp.queue_free()
    await _frames(3)
