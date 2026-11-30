extends RefCounted
## Accepted generator attempts for Ripples generated mornings (MM-007).
## Written by tests/tool_search.gd. Entry i is for scenario index i + 3.
## Each entry: a (attempt number), villager, kind (the scene's intended family, which is
## also its intention kind), tick (the earliest placement of that kind that untangles the
## square, before the blow-up tick).

const ENTRIES: Array = [
	{"a": 4, "villager": "sela", "kind": "patience", "tick": 0},  # 3
	{"a": 0, "villager": "ume", "kind": "hold_insult", "tick": 0},  # 4
	{"a": 3, "villager": "doru", "kind": "offer_help", "tick": 0},  # 5
	{"a": 1, "villager": "pell", "kind": "hold_door", "tick": 0},  # 6
	{"a": 0, "villager": "tobin", "kind": "patience", "tick": 0},  # 7
	{"a": 3, "villager": "rada", "kind": "hold_insult", "tick": 0},  # 8
	{"a": 3, "villager": "doru", "kind": "offer_help", "tick": 0},  # 9
	{"a": 1, "villager": "bram", "kind": "hold_door", "tick": 0},  # 10
	{"a": 17, "villager": "rada", "kind": "patience", "tick": 0},  # 11
	{"a": 5, "villager": "hesk", "kind": "hold_insult", "tick": 0},  # 12
	{"a": 0, "villager": "eli", "kind": "offer_help", "tick": 0},  # 13
	{"a": 1, "villager": "ilse", "kind": "hold_door", "tick": 0},  # 14
	{"a": 4, "villager": "wren", "kind": "patience", "tick": 0},  # 15
	{"a": 0, "villager": "nell", "kind": "hold_insult", "tick": 0},  # 16
	{"a": 0, "villager": "fenna", "kind": "offer_help", "tick": 0},  # 17
	{"a": 1, "villager": "ume", "kind": "hold_door", "tick": 0},  # 18
	{"a": 15, "villager": "sela", "kind": "patience", "tick": 0},  # 19
	{"a": 3, "villager": "kasia", "kind": "hold_insult", "tick": 0},  # 20
	{"a": 0, "villager": "ume", "kind": "offer_help", "tick": 0},  # 21
	{"a": 0, "villager": "nell", "kind": "hold_door", "tick": 0},  # 22
	{"a": 0, "villager": "sela", "kind": "patience", "tick": 0},  # 23
	{"a": 2, "villager": "mara", "kind": "hold_insult", "tick": 0},  # 24
	{"a": 2, "villager": "anka", "kind": "offer_help", "tick": 0},  # 25
	{"a": 1, "villager": "gilda", "kind": "hold_door", "tick": 0},  # 26
	{"a": 18, "villager": "kasia", "kind": "patience", "tick": 0},  # 27
	{"a": 4, "villager": "yara", "kind": "hold_insult", "tick": 0},  # 28
	{"a": 4, "villager": "bram", "kind": "offer_help", "tick": 0},  # 29
	{"a": 0, "villager": "vera", "kind": "hold_door", "tick": 0},  # 30
	{"a": 3, "villager": "mara", "kind": "patience", "tick": 0},  # 31
	{"a": 2, "villager": "corin", "kind": "hold_insult", "tick": 0},  # 32
	{"a": 2, "villager": "rada", "kind": "offer_help", "tick": 0},  # 33
	{"a": 14, "villager": "sela", "kind": "hold_door", "tick": 0},  # 34
	{"a": 99, "villager": "oda", "kind": "patience", "tick": 0},  # 35
	{"a": 11, "villager": "hesk", "kind": "hold_insult", "tick": 0},  # 36
	{"a": 7, "villager": "mara", "kind": "offer_help", "tick": 0},  # 37
	{"a": 1, "villager": "corin", "kind": "hold_door", "tick": 0},  # 38
	{"a": 249, "villager": "tobin", "kind": "patience", "tick": 0},  # 39
	{"a": 3, "villager": "vera", "kind": "hold_insult", "tick": 0},  # 40
	{"a": 36, "villager": "wren", "kind": "offer_help", "tick": 0},  # 41
	{"a": 5, "villager": "mara", "kind": "hold_door", "tick": 0},  # 42
	{"a": 1, "villager": "quin", "kind": "patience", "tick": 0},  # 43
	{"a": 3, "villager": "pell", "kind": "hold_insult", "tick": 0},  # 44
	{"a": 12, "villager": "hesk", "kind": "offer_help", "tick": 0},  # 45
	{"a": 8, "villager": "sela", "kind": "hold_door", "tick": 0},  # 46
	{"a": 126, "villager": "gilda", "kind": "patience", "tick": 0},  # 47
	{"a": 25, "villager": "ilse", "kind": "hold_insult", "tick": 0},  # 48
	{"a": 3, "villager": "wren", "kind": "offer_help", "tick": 0},  # 49
	{"a": 6, "villager": "pell", "kind": "hold_door", "tick": 0},  # 50
	{"a": 20, "villager": "ilse", "kind": "patience", "tick": 0},  # 51
	{"a": 14, "villager": "ilse", "kind": "hold_insult", "tick": 0},  # 52
	{"a": 2, "villager": "quin", "kind": "offer_help", "tick": 0},  # 53
	{"a": 15, "villager": "hesk", "kind": "hold_door", "tick": 0},  # 54
	{"a": 10, "villager": "kasia", "kind": "patience", "tick": 0},  # 55
	{"a": 1, "villager": "gilda", "kind": "hold_insult", "tick": 0},  # 56
	{"a": 2, "villager": "fenna", "kind": "offer_help", "tick": 0},  # 57
	{"a": 4, "villager": "ume", "kind": "hold_door", "tick": 0},  # 58
	{"a": 93, "villager": "yara", "kind": "patience", "tick": 0},  # 59
	{"a": 0, "villager": "lio", "kind": "hold_insult", "tick": 0},  # 60
	{"a": 10, "villager": "wren", "kind": "offer_help", "tick": 6},  # 61
	{"a": 7, "villager": "ilse", "kind": "hold_door", "tick": 0},  # 62
]


static func entry_for(index: int) -> Dictionary:
	var at: int = index - 3
	if at < 0 or at >= ENTRIES.size():
		return {}
	return ENTRIES[at]
