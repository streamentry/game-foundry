extends RefCounted
## Compact constructors for guest dialogue data. Used only by guests_night*.gd.
## A listening reply always adds one to openness; a witty reply takes one (or two) away.

static func guest(display_name: String, role: String, group: String, start: int, threshold: int,
		nodes: Dictionary, openers: Dictionary = {}, extra_nodes: Dictionary = {}) -> Dictionary:
	var all_nodes: Dictionary = nodes.duplicate()
	all_nodes.merge(extra_nodes)
	var out: Dictionary = {"name": display_name, "role": role, "group": group,
		"start": start, "threshold": threshold, "nodes": all_nodes}
	if not openers.is_empty():
		out["openers"] = openers
	return out


static func talk(says: String, options: Array) -> Dictionary:
	return {"says": says, "options": options}


static func end(says: String, outcome: String, ledger: String) -> Dictionary:
	return {"says": says, "ending": outcome, "ledger": ledger}


static func listen(option_id: String, next_node: String, text: String) -> Dictionary:
	return {"id": option_id, "kind": "listen", "shift": 1, "next": next_node, "text": text}


static func witty(option_id: String, next_node: String, text: String, shift: int = -1) -> Dictionary:
	return {"id": option_id, "kind": "react", "shift": shift, "next": next_node, "text": text}
