extends RefCounted

const CONTENT_PATH = "res://content/puzzles.json"

static func load_puzzles() -> Array:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(CONTENT_PATH))
	if not parsed is Dictionary or parsed.get("schema") != 1:
		return []
	var items = parsed.get("puzzles", [])
	return items if items is Array else []

static func daily_index(unix_seconds: int, count: int) -> int:
	if count <= 0:
		return -1
	return posmod(floori(float(unix_seconds) / 86400.0), count)

static func ordered_options(puzzle: Dictionary) -> Array:
	var result: Array = []
	var source: Array = puzzle["options"]
	var shift := posmod(int(puzzle["id"]), source.size())
	for i in range(source.size()):
		result.append(source[(i + shift) % source.size()])
	return result

static func is_correct(puzzle: Dictionary, choice: String) -> bool:
	return choice == puzzle["answer"]

static func challenge(puzzle: Dictionary) -> String:
	var lines := PackedStringArray(["Phraseframe · Can you read this picture?", "", str(puzzle["clue"]), "", "What familiar phrase is hidden here?", ""])
	var options := ordered_options(puzzle)
	for i in range(options.size()):
		lines.append("%s. %s" % [char(65 + i), options[i]])
	lines.append("")
	lines.append("Reply with your guess — no app needed.")
	return "\n".join(lines)
