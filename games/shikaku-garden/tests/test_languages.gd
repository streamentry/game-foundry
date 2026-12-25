extends SceneTree
## Every shipped language on the real screens (AGENTS.md "Localization"):
##   1. the table is whole: every key translated, same placeholders in the same order;
##   2. every literal text the scripts translate is in the table;
##   3. the player's own way of switching works, keeps the board, Undo and corner, and survives a
##      restart; today's board stays open too;
##   4. journey, solved garden, garden map, big gardens and their help show no English, stay on
##      the screen and keep 44 pt buttons at 375x667 and 414x896, Larger text off and on;
##   5. a font draws every letter; Chinese always comes from the bundled fonts;
##   6. a right-to-left language keeps rows and columns where the hints say they are.
## Optional share of the languages, to run several at once: -- <share 0..n-1> <n>.
const Display = preload("res://scripts/display.gd")
const I18n = preload("res://scripts/i18n.gd")
const Factory = preload("res://scripts/level_factory.gd")
const SIZES: Array = [Vector2i(375, 667), Vector2i(414, 896)]
const MIN_PT: float = 44.0
const LEAST_LANGUAGES: int = 31
const SETTINGS: String = "user://settings.json"
## Words that are really the same in some languages.
const SAME_OK: Array = ["Vibration", "Restart", "Open"]
const NAMES: Array = [["big_gardens.gd", "LEVEL_NAMES"], ["chapters.gd", "NAMES"], ["milestones.gd", "NAMES"]]
var checks: int = 0
var failures: int = 0
var english: Dictionary = {}
var marks := RegEx.create_from_string("%0?\\d*[ds]")
var reported: Dictionary = {}


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        if not reported.has(message):
            reported[message] = true
            push_error("FAIL: " + message)


func _initialize() -> void:
    create_timer(580.0).timeout.connect(func() -> void:
        push_error("FAIL: languages watchdog")
        quit(1))
    call_deferred("_run")


func _settle(frames: int = 3) -> void:
    for i in range(frames):
        await process_frame


func _marks(text: String) -> Array:
    return marks.search_all(text).map(func(m: RegExMatch) -> String: return m.get_string())


func _check_tables() -> Array:
    english = JSON.parse_string(FileAccess.get_file_as_string("res://i18n/ui/en.json"))
    expect(english.size() > 130, "en.json lists the texts (%d)" % english.size())
    var found: Array = []
    for path in ProjectSettings.get_setting("internationalization/locale/translations", PackedStringArray()):
        var table := load(path) as Translation
        expect(table != null, "%s loads" % path)
        if table == null:
            continue
        found.append(table.locale)
        expect(I18n.is_known(table.locale), "%s is offered by the picker" % table.locale)
        for key in english:
            var value: String = str(table.get_message(key))
            expect(value != "", "%s translates \"%s\"" % [table.locale, key])
            expect(_marks(value) == _marks(key), "%s keeps the placeholders of \"%s\"" % [table.locale, key])
            expect(table.locale == "en" or value != key or key in SAME_OK, "%s does not leave \"%s\" in English" % [table.locale, key])
    expect(found.size() >= LEAST_LANGUAGES, "more than 30 languages ship (%d)" % found.size())
    for entry in I18n.LANGS:
        expect(entry[0] in found, "%s in the picker has a table" % entry[0])
    return found


## Literal texts handed to tr() and its helpers, and to the label and button makers.
func _check_sources() -> void:
    var call_rx := RegEx.create_from_string("(?<![A-Za-z0-9_.])(?:tr|_t|_label|_button|TranslationServer\\.translate)\\(\"((?:[^\"\\\\]|\\\\.)*)\"")
    for file in DirAccess.get_files_at("res://scripts"):
        if not file.ends_with(".gd"):
            continue
        for m in call_rx.search_all(FileAccess.get_file_as_string("res://scripts/" + file)):
            var key: String = m.get_string(1).c_unescape()
            if key.length() > 1 and not key.begins_with("%d"):
                expect(english.has(key), "%s: \"%s\" is in the table" % [file, key])


    for entry in NAMES:
        var names: Variant = load("res://scripts/" + entry[0]).get_script_constant_map()[entry[1]]
        for key in (names.values() if names is Dictionary else names):
            expect(english.has(key), "%s: the name \"%s\" is in the table" % [entry[0], key])


func _check_view(scene: Node, where: String, translated: Dictionary) -> void:
    var width: float = root.get_visible_rect().size.x
    var foreign: bool = not TranslationServer.get_locale().begins_with("en")
    for node in scene.find_children("*", "Control", true, false):
        var control := node as Control
        if not control.is_visible_in_tree() or not (control is Label or control is BaseButton) \
                or (scene.map_overlay.visible and scene.journey_view.is_ancestor_of(control)):
            continue
        var rect: Rect2 = control.get_global_rect()
        var text: String = control.atr(str(control.get("text")))
        var tag: String = "%s: \"%s\"" % [where, text.left(36)]
        expect(rect.position.x >= -1.0 and rect.end.x <= width + 1.0, "%s stays on the screen (%d..%d of %d)" % [tag, int(rect.position.x), int(rect.end.x), int(width)])
        if control is BaseButton and control.focus_mode != Control.FOCUS_NONE:
            expect(rect.size.x + 0.5 >= MIN_PT and rect.size.y + 0.5 >= MIN_PT, "%s is 44 pt (%dx%d)" % [tag, int(rect.size.x), int(rect.size.y)])
        if text.strip_edges() == "":
            continue
        # A word split in the middle: the widest word needs more room than its box has.
        _check_words(control, text, tag)
        if foreign:
            var bare: String = text.trim_prefix("•  ")
            expect(not english.has(bare) or translated[bare] == bare, "%s is translated" % tag)
        _check_font(control, text, tag)
    for scroll in scene.find_children("*", "ScrollContainer", true, false):
        expect(not (scroll as ScrollContainer).get_h_scroll_bar().visible, "%s: no sideways scrolling" % where)


func _check_words(control: Control, text: String, tag: String) -> void:
    var locale: String = TranslationServer.get_locale().left(2)
    if locale in ["ja", "zh", "th"]:
        return  # these scripts break between letters by rule
    var room: float = control.size.x
    if control is Button:
        var box: StyleBox = control.get_theme_stylebox("normal")
        room -= box.get_margin(SIDE_LEFT) + box.get_margin(SIDE_RIGHT)
        if control is CheckButton:
            return  # its switch shares the row; the wide row is checked on the screen edge
    var font: Font = control.get_theme_font("font")
    var font_size: int = control.get_theme_font_size("font_size")
    for word in text.replace("\n", " ").split(" ", false):
        var wide: float = font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
        expect(wide <= room + 1.0, "%s: the word \"%s\" is not split (%d of %d)" % [tag, word, int(wide), int(room)])


func _check_font(control: Control, text: String, tag: String) -> void:
    var font: Font = control.get_theme_font("font")
    for i in range(text.length()):
        var letter: int = text.unicode_at(i)
        if letter <= 0x20 or (letter >= 0x200B and letter <= 0x200F) or font.has_char(letter):
            continue
        var han: bool = (letter >= 0x3000 and letter <= 0x303F) or (letter >= 0x3400 and letter <= 0x9FFF) or (letter >= 0xFF00 and letter <= 0xFFEF)
        if han and TranslationServer.get_locale().begins_with("zh") and control.can_auto_translate():
            var own: Font = load(I18n.BUNDLED_CJK[I18n.cjk_key(TranslationServer.get_locale())])
            expect(own.has_char(letter), "%s: the bundled font draws U+%04X" % [tag, letter])
            continue
        if OS.get_name() != "macOS":
            continue  # other scripts use the device's fonts, which a bare CI machine lacks
        expect(font.fallbacks.any(func(f: Font) -> bool: return f.has_char(letter)), "%s: a font draws U+%04X" % [tag, letter])


func _check_language(scene: Node, code: String) -> bool:
    var table := TranslationServer.get_translation_object(code)
    var translated: Dictionary = {}
    for key in english:
        translated[key] = str(table.get_message(key))
    scene.set_language(code)
    await _settle()
    if TranslationServer.get_locale() != code and OS.get_name() != "macOS":
        expect(not code.begins_with("zh"), "%s always has its bundled font" % code)
        return false
    expect(TranslationServer.get_locale() == code, "%s: the picker switches to it (got %s)" % [code, TranslationServer.get_locale()])
    for large in [false, true]:
        Display.set_large_text(large)
        for size in SIZES:
            root.size = size
            var where: String = "%s %d%s" % [code, size.x, " large" if large else ""]
            await _settle()
            _check_view(scene, where + " journey", translated)
            scene._hint()
            await _settle()
            _check_view(scene, where + " hint", translated)
            scene._toggle_daily()
            await _settle()
            _check_view(scene, where + " today", translated)
            scene._toggle_daily()
            await _settle()
            scene._open_map()
            await _settle()
            _check_view(scene, where + " map", translated)
            scene._close_map()
            scene._open_big()
            while scene.big_gardens.puzzle.is_empty():
                await process_frame
            scene.big_gardens.choices.visible = true
            scene.big_gardens.hint()
            await _settle()
            _check_view(scene, where + " big gardens", translated)
            scene.big_gardens._open_help()
            await _settle()
            _check_view(scene, where + " big gardens help", translated)
            scene.big_gardens.help.close()
            scene.big_gardens.close()
            if code in ["en", "ar", "ja", "ta"]:
                scene._open_languages()
                await _settle()
                _check_view(scene, where + " list", translated)
                scene.language_list.close()
    Display.set_large_text(false)
    return true


func _open_scene() -> Node:
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    await _settle(4)
    return scene


func _press_language(scene: Node, code: String) -> void:
    scene.language_button.pressed.emit()
    await _settle()
    expect(scene.language_list.visible and not scene.journey_view.visible, "the list opens over the game")
    scene.language_list.buttons[code].pressed.emit()
    await _settle(4)


func _check_switching() -> void:
    root.size = SIZES[1]
    var scene: Node = await _open_scene()
    var bed: Array = Factory.solution(0)[0]
    scene._tap_cell(bed[0], bed[1])
    scene._tap_cell(bed[0] + bed[2] - 1, bed[1] + bed[3] - 1)
    scene._tap_cell(3, 3)
    var beds: Array = scene.state["rectangles"].duplicate(true)
    expect(beds.size() == 1, "one bed is laid")
    await _press_language(scene, "de")
    expect(TranslationServer.get_locale() == "de" and not scene.language_list.visible, "one tap switches to German")
    expect(scene.state["rectangles"] == beds and scene.starting_cell == 15, "the board and the waiting corner stay")
    expect(root.gui_get_focus_owner() == scene.language_button, "focus returns to the language button")
    scene._undo()
    scene._undo()
    expect(scene.state["rectangles"] == beds or scene.state["rectangles"].is_empty(), "Undo still goes back step by step")
    scene._undo()
    expect(scene.state["rectangles"].is_empty(), "all the way to the empty garden")
    scene._toggle_daily()
    await _press_language(scene, "fr")
    expect(scene._in_daily() and not scene.journey_state.is_empty(), "today's board stays open")
    scene._toggle_daily()
    expect(int(scene.state["level"]) == 0, "and the journey keeps its place")
    scene.motion.reduced_motion = false
    scene._set_reduced_motion(true)
    scene.queue_free()
    await _settle()
    TranslationServer.set_locale(TranslationServer.standardize_locale(OS.get_locale()))
    scene = await _open_scene()
    expect(TranslationServer.get_locale() == "fr" and scene.language == "fr", "the choice survives a restart")
    expect(scene.motion.reduced_motion, "beside the other settings")
    await _press_language(scene, "")
    expect(scene.language == "" and TranslationServer.get_locale() == I18n.device_locale(), "Device language follows the device")
    # A garden left open in Big gardens keeps its Undo steps too.
    scene._open_big()
    while scene.big_gardens.puzzle.is_empty():
        await process_frame
    while scene.big_gardens.rects.is_empty():
        scene.big_gardens.hint()
    var laid: Array = scene.big_gardens.rects.duplicate(true)
    scene.big_gardens.close()
    await _press_language(scene, "es")
    scene._open_big()
    while scene.big_gardens.puzzle.is_empty():
        await process_frame
    expect(scene.big_gardens.rects == laid and scene.big_gardens.history.size() == 1, "the big garden and its Undo step stay")
    scene.big_gardens.undo()
    expect(scene.big_gardens.rects.is_empty(), "and Undo works there")
    scene.big_gardens.close()
    # Every full screen follows a resize, and none that was thrown away is still called.
    var live: int = 0
    for link in root.size_changed.get_connections():
        var target: Callable = link["callable"]
        if str(target.get_method()).contains("lambda") or target.get_bound_arguments_count() > 0:
            live += 1
            for bound in target.get_bound_arguments():
                expect(is_instance_valid(bound), "a resize calls no freed screen")
    expect(live >= 4, "journey, map, big gardens and lists all follow a resize (%d)" % live)
    # Right to left: the page turns round, the garden does not.
    scene.set_language("ar")
    await _settle(4)
    if TranslationServer.get_locale() == "ar":
        expect(scene.is_layout_rtl(), "Arabic pages run right to left")
        expect(scene.cell_buttons[0].global_position.x < scene.cell_buttons[1].global_position.x, "column 1 stays on the left")
        expect(I18n.size_text(8, 10).begins_with("\u200e"), "sizes read width first")
    scene.queue_free()
    await _settle()
    for bad in ["{\"language\":null,\"reduced_motion\":\"yes\"}", "{\"language\":\"xx\"}", "[1]", "{"]:
        var file := FileAccess.open(SETTINGS, FileAccess.WRITE)
        file.store_string(bad)
        file.close()
        TranslationServer.set_locale(TranslationServer.standardize_locale(OS.get_locale()))
        scene = await _open_scene()
        expect(scene.language == "" and not scene.motion.reduced_motion, "broken settings %s start as a new player's" % bad)
        scene.queue_free()
        await _settle()


func _run() -> void:
    Display.clear_saved()
    # Saves of an earlier run would change what these steps find.
    var folder := DirAccess.open("user://")
    for file in folder.get_files():
        if file.ends_with(".json"):
            folder.remove(file)
    var codes: Array = _check_tables()
    codes.sort()
    var share: PackedStringArray = OS.get_cmdline_user_args()
    if share.size() == 2:
        codes = range(int(share[0]), codes.size(), int(share[1])).map(func(i: int) -> String: return codes[i])
    if share.size() != 2 or share[0] == "0":
        _check_sources()
        await _check_switching()
    for pair in [["de_AT", "de"], ["pt_PT", "pt"], ["pt_BR", "pt_BR"], ["es_AR", "es_MX"], ["es_ES", "es"], ["fr_CA", "fr_CA"],
            ["zh_CN", "zh_Hans"], ["zh_TW", "zh_Hant"], ["zh_Hans_HK", "zh_Hans"], ["zh_Hant_HK", "zh_Hant"], ["tl_PH", "en"], ["fil_PH", "en"], ["nn_NO", "nb"], ["iw_IL", "he"], ["xx_YY", "en"]]:
        expect(I18n.best_match(pair[0]) == pair[1], "device language %s opens %s (got %s)" % [pair[0], pair[1], I18n.best_match(pair[0])])
    var scene: Node = await _open_scene()
    scene._set_reduced_motion(true)
    var english_only: PackedStringArray = []
    for code in codes:
        if not await _check_language(scene, code):
            english_only.append(code)
    if not english_only.is_empty():
        print("languages: no font on this machine, shown in English: ", ", ".join(english_only))
    scene.queue_free()
    await _settle()
    DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))
    print("languages=%d checks=%d failures=%d" % [codes.size(), checks, failures])
    quit(1 if failures > 0 else 0)
