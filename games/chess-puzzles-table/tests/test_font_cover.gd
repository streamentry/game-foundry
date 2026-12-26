extends SceneTree
## Every letter of the Latin, Cyrillic, Greek and Vietnamese translations is drawn by a bundled font
## (Manrope for the page, Literata for titles), never by a device fallback. Device fallbacks drew
## Greek with broken spacing and detached accents, and iOS gives no automatic fallback at all.
## Tables not shipped yet are reported as pending, not failed.
const I18n = preload("res://scripts/i18n.gd")
const Look = preload("res://scripts/kit/skin.gd")
const BUNDLED := ["en", "bg", "ca", "cs", "da", "de", "el", "es", "fi", "fil", "fr", "hr", "hu", "id", "it", "ms", "nb",
	"nl", "pl", "pt", "pt_BR", "ro", "ru", "sk", "sv", "tr", "uk", "vi"]
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var ui := load("res://fonts/Manrope-Variable.ttf") as Font
	var title := load("res://fonts/Literata-Variable.ttf") as Font
	var f_ui := Look.font("res://fonts/Manrope-Variable.ttf", 500)
	var f_title := Look.font("res://fonts/Literata-Variable.ttf", 700)
	TranslationServer.set_locale("el")
	I18n.attach_fallbacks([f_ui, f_title])
	expect(ui != null and title != null, "the bundled fonts load")
	expect(f_ui.fallbacks.size() > 0, "the page font has fallbacks for every script it does not draw")
	var pending := 0
	for code in BUNDLED:
		var path := "res://i18n/ui/%s.json" % code
		if not FileAccess.file_exists(path):
			pending += 1
			continue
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
					continue  # suit symbols: drawn as symbols, not letters
				if not (ui.has_char(c) or title.has_char(c)):
					missing[String.chr(c)] = true
		expect(missing.is_empty(), "%s: bundled fonts draw every letter (missing: %s)" % [code, "".join(missing.keys())])
	if pending > 0:
		print("test_font_cover: %d of %d Latin-script tables pending (not shipped yet)" % [pending, BUNDLED.size()])
	print("test_font_cover: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
