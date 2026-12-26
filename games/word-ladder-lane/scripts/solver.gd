extends RefCounted
## Shortest routes from wherever the player stands. Words already on the ladder cannot be used again,
## so they are walls for the search. One search from GOAL touches the whole list once.
const Words = preload("res://scripts/words.gd")
const Rules = preload("res://scripts/rules.gd")
const UNREACHABLE := 1 << 20


## Steps to GOAL for every word that can still reach it, words nearest to GOAL first.
static func _steps_left(level: Dictionary, path: Array) -> Dictionary:
	var now := Rules.current(level, path)
	var walls := {level["start"]: true}
	for word in path:
		walls[word] = true
	walls.erase(now)
	var goal := str(level["goal"])
	var left := {goal: 0}
	var queue: Array = [goal]
	var head := 0
	while head < queue.size():
		var word: String = queue[head]
		head += 1
		for other: String in Words.neighbours(word):
			if not left.has(other) and not walls.has(other):
				left[other] = left[word] + 1
				queue.append(other)
	return left


static func distance(level: Dictionary, path: Array) -> int:
	return int(_steps_left(level, path).get(Rules.current(level, path), UNREACHABLE))


## The next word of a shortest route, or "" when there is none. Among equally short routes it takes
## the one with the fewest words that some players may not know.
static func next_word(level: Dictionary, path: Array) -> String:
	var left := _steps_left(level, path)
	var now := Rules.current(level, path)
	if not left.has(now) or left[now] == 0:
		return ""
	var rare := {}   # further words from here to GOAL, both included; filled nearest first
	for word: String in left:
		if left[word] >= left[now]:
			break
		var best := UNREACHABLE if left[word] > 0 else 0
		for other: String in Words.neighbours(word):
			if left.get(other, UNREACHABLE) == left[word] - 1:
				best = mini(best, rare[other])
		rare[word] = best + int(not Words.is_known(word))
	var choice := ""
	for other: String in Words.neighbours(now):
		if left.get(other, UNREACHABLE) == left[now] - 1 and (choice == "" or rare[other] < rare[choice]):
			choice = other
	return choice
