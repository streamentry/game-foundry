extends SceneTree
## Every letter the Latin, Latin Extended (Vietnamese), Cyrillic and Greek text uses is drawn by a bundled
## font (Manrope for UI, Source Serif 4 for titles and numbers), not by a device fallback. Every filled
## translation table is checked too, so a language is covered as soon as its text is added; Chinese
## must draw from the bundled Noto Sans SC/TC subsets (iOS gives Godot no readable Chinese font).
const I18N = preload("res://scripts/i18n.gd")
const Look = preload("res://scripts/kit/skin.gd")
const SAMPLES := {
	"latin": "The quick brown fox jumps over the lazy dog ÀÉÎÕÜ àéîõüç ß ñ ø å æ",
	"vietnamese": "Tiếng Việt: ạ ả ấ ầ ẩ ẫ ậ ắ ằ ẳ ẵ ặ ẹ ẻ ẽ ế ề ể ễ ệ ỉ ị ọ ỏ ố ồ ổ ỗ ộ ớ ờ ở ỡ ợ ụ ủ ứ ừ ử ữ ự ỳ ỷ ỹ ỵ đ Đ ơ ư",
	"cyrillic": "Абвгдежзийклмнопрстуфхцчшщъыьэюя АБВГДЕЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯ ёЁ ґєіїЇЄҐ ђћџј",
	"greek": "Αα Ββ Γγ Δδ Εε Ζζ Ηη Θθ Ιι Κκ Λλ Μμ Νν Ξξ Οο Ππ Ρρ Σσς Ττ Υυ Φφ Χχ Ψψ Ωω άέήίόύώ ϊϋΐΰ",
}
const SYSTEM_SCRIPT := ["ar", "he", "fa", "ur", "hi", "bn", "th", "ja", "ko"]
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


## Characters of `text` that no font in the chain draws (spaces and format marks are skipped).
func _missing(text: String, fonts: Array) -> String:
	var out := {}
	for i in text.length():
		var c := text.unicode_at(i)
		if c <= 0x20 or c == 0x2009 or c == 0x202F or c == 0x200F or c == 0x200E or c == 0x2026 or c == 0xB7 or c == 0x2014:
			continue
		var drawn := false
		for f in fonts:
			if (f as Font).has_char(c):
				drawn = true
				break
		if not drawn:
			out[String.chr(c)] = true
	return "".join(out.keys())


func _initialize() -> void:
	var manrope := load("res://fonts/Manrope-Variable.ttf") as Font
	var serif := load("res://fonts/SourceSerif4-Variable.ttf") as Font

	# The bundled fonts alone must draw every sample letter.
	for name in SAMPLES:
		var bare := _missing(SAMPLES[name], [manrope, serif])
		expect(bare == "", "%s: Manrope and Source Serif 4 draw every letter (missing: %s)" % [name, bare])

	# Every filled translation table: its letters are drawn by the chain.
	var covered := 0
	for code in I18N.LANGS:
		if code == "en":
			continue
		var path := "res://i18n/src/%s.json" % code
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not (data is Dictionary) or (data as Dictionary).is_empty():
			continue
		var text := ""
		for v in (data as Dictionary).values():
			text += str(v) + " "
		if code in SYSTEM_SCRIPT:
			continue  # Arabic, Hebrew, Persian, Urdu, Devanagari, Bengali, Thai, Japanese and Korean use the device's fonts
		var chain: Array = [manrope, serif]
		if I18N.BUNDLED_CJK.has(code):
			var cjk := load(I18N.BUNDLED_CJK[code]) as Font
			expect(cjk != null, "%s: the bundled Chinese font loads" % code)
			if cjk != null:
				chain.append(cjk)
		var missing := _missing(text, chain)
		expect(missing == "", "%s: bundled fonts draw every letter (missing: %s)" % [code, missing])
		covered += 1
	expect(covered >= 28, "bundled fonts cover at least 28 translated languages (%d)" % covered)
	# The language picker's Chinese names draw from the bundled fonts too.
	for code in I18N.BUNDLED_CJK:
		var name_missing := _missing(I18N.NAMES[code], [manrope, serif, load(I18N.BUNDLED_CJK[code])])
		expect(name_missing == "", "%s: its own name draws (missing: %s)" % [code, name_missing])
	print("test_font_cover: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
