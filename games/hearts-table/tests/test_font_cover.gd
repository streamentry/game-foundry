extends SceneTree
## Every letter of the Latin, Cyrillic, Greek and Vietnamese translations is drawn by a
## bundled font (Figtree, then the Lato Bold subset), never by a device fallback. Device
## fallbacks drew Greek with broken spacing and detached accents (Pyramid Table and
## FreeCell Table, 2026-12-19), and iOS gives no automatic fallback at all. Azerbaijani ə
## was missing from the subset until 2026-12-19.
const I18n = preload("res://scripts/i18n.gd")
const Look = preload("res://scripts/kit/skin.gd")
const BUNDLED := ["en", "af", "az", "be", "bg", "ca", "cs", "da", "de", "el", "es", "es_MX", "et", "eu",
	"fi", "fil", "fr", "fr_CA", "gl", "hr", "hu", "id", "is", "it", "kk", "ky", "lt", "lv", "mk", "mn",
	"ms", "nb", "nl", "pl", "pt", "pt_BR", "rm", "ro", "ru", "sk", "sl", "sq", "sr", "sv", "sw", "tr",
	"uk", "vi", "zu"]
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var f_ui := Look.font("res://fonts/Figtree-Variable.ttf", 600)
	var f_title := Look.font("res://fonts/Fraunces-Variable.ttf", 650)
	TranslationServer.set_locale("el")
	I18n.attach_fallbacks([f_ui, f_title])
	var figtree := load("res://fonts/Figtree-Variable.ttf") as Font
	var lato := load(I18n.LATIN_EXT) as Font
	expect(f_ui.fallbacks.size() > 0 and f_ui.fallbacks[0] == lato, "the UI font falls back to the bundled Lato subset first")
	expect(f_title.fallbacks.size() > 0 and f_title.fallbacks[0] == lato, "titles fall back to the bundled Lato subset first")
	for code in BUNDLED:
		var path := "res://i18n/ui/%s.json" % code
		var table: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not (table is Dictionary):
			expect(false, "%s parses" % path)
			continue
		var missing := {}
		for v in (table as Dictionary).values():
			var text := str(v)
			for i in text.length():
				var c := text.unicode_at(i)
				if c <= 0x20 or c == 0x2009 or c == 0x202F or c == 0x200F or c == 0x200E:
					continue
				if c >= 0x2660 and c <= 0x2667:
					continue  # suit symbols (also in English): drawn as symbols, not letters
				if not (figtree.has_char(c) or lato.has_char(c)):
					missing[String.chr(c)] = true
		expect(missing.is_empty(), "%s: bundled fonts draw every letter (missing: %s)" % [code, "".join(missing.keys())])
	print("test_font_cover: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
