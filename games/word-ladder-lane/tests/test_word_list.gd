extends SceneTree
## The word list a ladder may use: well formed, sorted into known and further words, free of
## offensive words, and the same words the hand-written lists in tools/ hold.
const Words = preload("res://scripts/words.gd")
const WordList = preload("res://scripts/word_list.gd")
const Factory = preload("res://scripts/level_factory.gd")
const LISTS := {"res://tools/words_everyday.txt": true, "res://tools/words_common.txt": true, "res://tools/words_more.txt": false}
var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _read(path: String) -> PackedStringArray:
	var out: PackedStringArray = []
	expect(FileAccess.file_exists(path), path + " exists")
	for line in FileAccess.get_file_as_string(path).split("\n"):
		if not line.begins_with("#"):
			out.append_array(line.split(" ", false))
	return out


func _initialize() -> void:
	var total := 0
	for path in LISTS:
		for word in _read(path):
			total += 1
			expect(Words.is_word(word) and Words.is_known(word) == LISTS[path], "%s from %s ships on the right list" % [word, path])
	var shipped := (WordList.KNOWN + WordList.MORE).split(" ", false)
	expect(shipped.size() == total, "the game ships the lists and nothing else (%d, %d)" % [shipped.size(), total])
	var seen := {}
	for word in shipped:
		expect(word.length() == 4 and word == word.to_upper() and RegEx.create_from_string("^[A-Z]{4}$").search(word) != null, "%s is four capital letters" % word)
		expect(not seen.has(word), "%s is listed once" % word)
		seen[word] = true
	expect(total >= 2000, "the list is large enough for free play (%d)" % total)
	var blocked := _read("res://tools/words_blocked.txt")
	expect(blocked.size() >= 40, "the block list is not empty")
	for word in blocked:
		expect(not Words.is_word(word), "%s never ships" % word)
	for word in ["THIS", "FROM", "SOME", "WENT", "COLT", "BLOG", "TACO", "CARS", "GREY", "GRAY", "VERY", "YEAH"]:
		expect(Words.is_word(word), "%s is accepted" % word)
	for word in ["", "ABC", "ABCDE", "BOFE", "word", "XXXX", "B TE"]:
		expect(not Words.is_word(word), "\"%s\" is refused" % word)
	for word in ["TALE", "ONTO"]:
		var near: Array = Words.neighbours(word)
		var slow: Array = []
		for other in shipped:
			var changes := 0
			for i in 4:
				changes += int(other[i] != word[i])
			if changes == 1:
				slow.append(other)
		near = near.duplicate()
		near.sort()
		slow.sort()
		expect(near == slow, "%s has exactly the neighbours a plain count finds" % word)
	for index in Factory.COUNT:
		for word in [Factory.make(index)["start"], Factory.make(index)["goal"]]:
			expect(Words.is_known(word), "ladder %d: %s is a known word" % [index + 1, word])
	print("word list checks=%d failures=%d words=%d" % [checks, failures, total])
	quit(1 if failures else 0)
