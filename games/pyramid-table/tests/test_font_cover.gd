extends SceneTree
## Every letter of the Latin, Cyrillic, Greek and Vietnamese translations is drawn by a
## bundled font (Nunito, then the Lato Greek subset), never by a device fallback. The
## device fallback drew Greek with broken spacing and accents (seen 2026-12-19).
const FontChain = preload("res://scripts/font_chain.gd")
const Look = preload("res://scripts/kit/skin.gd")
const BUNDLED := ["en", "bg", "ca", "cs", "da", "de", "el", "es", "fi", "fil", "fr", "hr", "hu", "id", "it",
	"ms", "nb", "nl", "pl", "pt_BR", "pt_PT", "ro", "ru", "sk", "sv", "tr", "uk", "vi"]
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var f_ui := Look.font("res://fonts/Nunito-Variable.ttf", 600)
	var f_bold := Look.font("res://fonts/Nunito-Variable.ttf", 800)
	var f_title := Look.font("res://fonts/Fraunces-Variable.ttf", 700)
	var f_num := Look.font("res://fonts/Fraunces-Variable.ttf", 800)
	FontChain.apply(f_title, f_num, f_ui, f_bold)
	var nunito := load("res://fonts/Nunito-Variable.ttf") as Font
	var greek := load(FontChain.GREEK_REGULAR) as Font
	var greek_bold := load(FontChain.GREEK_BOLD) as Font
	expect(f_ui.fallbacks.size() > 0 and f_ui.fallbacks[0] == greek, "the UI font falls back to the Greek subset first")
	expect(f_title.fallbacks.size() > 1 and f_title.fallbacks[0] == f_bold and f_title.fallbacks[1] == greek_bold,
		"titles fall back to Nunito, then the Greek subset")
	for code in BUNDLED:
		var path := "res://i18n/src/%s.json" % code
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
				if not (nunito.has_char(c) or greek.has_char(c)):
					missing[String.chr(c)] = true
		expect(missing.is_empty(), "%s: bundled fonts draw every letter (missing: %s)" % [code, "".join(missing.keys())])
	print("test_font_cover: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
