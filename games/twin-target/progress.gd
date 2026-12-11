extends RefCounted

const MILESTONES := [1, 6, 12, 24]
const MILESTONE_LINES := {
	1: "First hand complete. Both answers found.",
	6: "Six hands complete. A quarter of the deck.",
	12: "Twelve hands complete. Halfway round the deck.",
	24: "Every hand complete. The whole deck, both ways.",
}

static func _is_done(value: Variant) -> bool:
	return typeof(value) == TYPE_BOOL and value


# Returns [hand_id, target_index] for a well-formed "p:<int>:<0|1>" key, else [].
static func _parse_practice(key: Variant) -> Array:
	if typeof(key) != TYPE_STRING:
		return []
	var parts: PackedStringArray = String(key).split(":")
	if parts.size() != 3 or parts[0] != "p":
		return []
	# Hand ids come from JSON as floats, so live saves hold "p:1.0:0"; accept
	# either "1" or "1.0" but nothing fractional.
	var hand_text: String = parts[1]
	if hand_text.ends_with(".0"):
		hand_text = hand_text.left(hand_text.length() - 2)
	if not hand_text.is_valid_int() or str(hand_text.to_int()) != hand_text:
		return []
	if parts[2] != "0" and parts[2] != "1":
		return []
	return [hand_text.to_int(), parts[2].to_int()]


static func practice_targets(completed: Dictionary) -> int:
	var count := 0
	for key in completed:
		if _is_done(completed[key]) and not _parse_practice(key).is_empty():
			count += 1
	return count


static func complete_hands(completed: Dictionary) -> int:
	var bits := {}
	for key in completed:
		if not _is_done(completed[key]):
			continue
		var parsed := _parse_practice(key)
		if parsed.is_empty():
			continue
		var hand_id: int = parsed[0]
		bits[hand_id] = int(bits.get(hand_id, 0)) | (1 << int(parsed[1]))
	var done := 0
	for hand_id in bits:
		if int(bits[hand_id]) == 3:
			done += 1
	return done


# Returns the sentence for the highest complete-hand milestone crossed by this step.
static func milestone_line(before: int, after: int) -> String:
	for i in range(MILESTONES.size() - 1, -1, -1):
		var m: int = MILESTONES[i]
		if before < m and m <= after:
			return MILESTONE_LINES[m]
	return ""


static func journey_text(completed: Dictionary, total_hands: int) -> String:
	return "%d of %d targets" % [practice_targets(completed), total_hands * 2]
