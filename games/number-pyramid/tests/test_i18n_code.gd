extends SceneTree
## The language table and the device-language mapping: 37 languages, no doubles, and the
## region-aware matches the game relies on. Font fallbacks are smoke-tested only.
const I18n = preload("res://scripts/i18n.gd")

var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var matches := {
		"en_US": "en", "pt_BR": "pt_BR", "pt_PT": "pt", "zh_TW": "zh_Hant",
		"zh_CN": "zh_Hans", "zh_HK": "zh_Hant", "es_AR": "es_MX", "es_ES": "es",
		"fr_CA": "fr_CA", "no_NO": "nb", "in_ID": "id", "iw_IL": "he", "xx_XX": "en",
	}
	for os_locale in matches:
		var got: String = I18n.best_match(os_locale)
		expect(got == matches[os_locale], "best_match(%s) is %s, got %s" % [os_locale, matches[os_locale], got])

	expect(I18n.LANGS.size() == 37, "37 languages (got %d)" % I18n.LANGS.size())
	var seen := {}
	for entry in I18n.LANGS:
		var code: String = entry[0]
		expect(not seen.has(code), "no doubled language %s" % code)
		seen[code] = true
		expect(String(entry[1]) != "", "%s has a name in its own language" % code)
	expect(seen.has("bg") and not seen.has("bn"), "Bulgarian is in and Bengali is out")
	expect(I18n.cjk_key("zh_HK") == "zh_Hant" and I18n.cjk_key("zh_Hans") == "zh", "Chinese script key")
	expect(I18n.name_of("de") == "Deutsch", "name_of returns the native name")

	# Fallback smoke test: the title face gets the body family ahead of the device fonts.
	var body: Font = load("res://theme/body.tres")
	var bold: Font = load("res://theme/bold.tres")
	var title: Font = load("res://fonts/Arvo-Bold.ttf")
	I18n.apply("de")
	I18n.attach_fallbacks([body, bold, title])
	expect(title.fallbacks.size() > 0 and title.fallbacks[0] == load("res://theme/bold.tres"), "title falls back to the body family first")
	I18n.apply("zh_Hans")
	expect(I18n.attach_fallbacks([body, bold, title]) is bool, "Chinese attach returns a bool")
	I18n.apply("en")

	print("i18n code checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
