extends SceneTree
## A device without any of the named Chinese, Japanese or Korean fonts must not crash the game.
## Godot then answers with the project's own font; as its own fallback, that font never ends.

const I18n = preload("res://scripts/i18n.gd")
const FONT: String = "res://theme/system_sans.tres"

var failures: int = 0


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", what)


func _initialize() -> void:
	var own: Font = load(FONT)
	_check(I18n.device_family(["No Such Font"], own) == null, "a missing family gives no fallback")
	if OS.get_name() == "macOS":
		_check(I18n.device_family(["No Such Font", "Hiragino Sans"], own) != null, "an installed family is found")
	for code in ["en", "ja", "ko", "zh_Hans", "zh_Hant", "ar"]:
		TranslationServer.set_locale(code)
		I18n.attach_fallbacks([own], true)
		for fallback in own.fallbacks:
			_check(fallback.get_rids()[0] != own.get_rids()[0], code + ": the font is not its own fallback")
		_check(own.get_string_size("Shikaku").x > 0.0, code + ": text still has a width")
	print("FONT FALLBACK: ", "OK" if failures == 0 else "%d failures" % failures)
	quit(1 if failures > 0 else 0)
