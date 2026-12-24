extends RefCounted
## Screen-reader description of the board (X3): what is on it, the aim, and the last shot.


## Joins sentences with single spaces: contents, aim, then the last shot (or "Not fired yet.").
static func describe(level: Dictionary, angle: float, result: Dictionary) -> String:
	var sentences := PackedStringArray()
	sentences.append(_contents(level))
	sentences.append(_t("Aim %d degrees.") % roundi(angle))
	sentences.append(_last_shot(result))
	return " ".join(sentences)


static func _contents(level: Dictionary) -> String:
	var targets: int = level.get("targets", []).size()
	var mirrors: int = level.get("mirrors", []).size()
	var targets_part: String
	if targets == 1:
		targets_part = _t("1 lantern")
	else:
		targets_part = _t("%d lanterns") % targets
	var mirrors_part: String
	if mirrors == 0:
		mirrors_part = _t("no mirrors")
	elif mirrors == 1:
		mirrors_part = _t("1 mirror")
	else:
		mirrors_part = _t("%d mirrors") % mirrors
	return _t("%s, %s.") % [targets_part, mirrors_part]


static func _last_shot(result: Dictionary) -> String:
	if result.is_empty():
		return _t("Not fired yet.")
	if bool(result.get("won", false)):
		return _t("Solved: every lantern is lit.")
	var cleared: int = int(result.get("cleared", 0))
	var total: int = int(result.get("total", 0))
	var reflections: int = int(result.get("reflections", 0))
	var shot := _t("Last shot cleared %d of %d.") % [cleared, total]
	return shot + " " + _reflections(reflections)


static func _reflections(count: int) -> String:
	if count == 0:
		return _t("No reflections.")
	if count == 1:
		return _t("1 reflection.")
	return _t("%d reflections.") % count


static func _t(text: String) -> String:
	return str(TranslationServer.translate(text))
