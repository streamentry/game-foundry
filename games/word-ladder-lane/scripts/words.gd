extends RefCounted
## Look-ups over the shipped word list (word_list.gd): is this a word, do most people know it, and
## which words are one letter away. Built once, on first use.
const WordList = preload("res://scripts/word_list.gd")

static var _known := {}   # word -> true for known words, false for further words
static var _near := {}    # word -> Array of words one letter away


static func _load() -> void:
	if not _known.is_empty():
		return
	for word in WordList.MORE.split(" ", false):
		_known[word] = false
	for word in WordList.KNOWN.split(" ", false):
		_known[word] = true
	var slots := {}   # "0OLD" -> every word that fits ?OLD
	for word: String in _known:
		for i in 4:
			var slot := str(i) + word.substr(0, i) + word.substr(i + 1)
			if not slots.has(slot):
				slots[slot] = []
			slots[slot].append(word)
		_near[word] = []
	for group: Array in slots.values():
		for word in group:
			for other in group:
				if other != word:
					_near[word].append(other)


static func is_word(word: String) -> bool:
	_load()
	return _known.has(word)


static func is_known(word: String) -> bool:
	_load()
	return _known.get(word, false)


## Every accepted word one letter away. Read only.
static func neighbours(word: String) -> Array:
	_load()
	return _near.get(word, [])
