extends RefCounted
## Breadth-first search helpers shared by the room tests. Not a test itself.
##
## Goal-seeking presses: a move counts as goal-seeking when it takes the figure one
## square closer to the exit on the room's plain map (walls only, every koan rule
## ignored), plus OPEN CHEST. SIT, PUT DOWN, CLOSE CHEST and time (tick) are the
## koan verbs and are left out of the goal-seeking search.

const Rules = preload("res://scripts/rules.gd")
const RoomData = preload("res://scripts/room_data.gd")

const MOVES: Array = ["up", "down", "left", "right"]
const GOAL_VERBS: Array = ["up", "down", "left", "right", "open_chest"]
const ALL_VERBS: Array = ["up", "down", "left", "right", "put_down", "sit", "open_chest", "close_chest", "tick"]
const MOVES_ONLY: Array = ["up", "down", "left", "right"]


## Plain-map distance from every open cell to the exit, ignoring all koan rules.
static func plain_distance(index: int) -> Dictionary:
	var def: Dictionary = RoomData.definition(index)
	var walls: Array = def["walls"]
	var exit_cell: Vector2i = def["exit"]
	var dist: Dictionary = {exit_cell: 0}
	var queue: Array = [exit_cell]
	var head: int = 0
	while head < queue.size():
		var cell: Vector2i = queue[head]
		head += 1
		for delta in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
			var next: Vector2i = cell + delta
			if next.x < 0 or next.y < 0 or next.x >= RoomData.SIZE or next.y >= RoomData.SIZE:
				continue
			if walls.has(next) or dist.has(next):
				continue
			dist[next] = int(dist[cell]) + 1
			queue.append(next)
	return dist


static func is_goal_move(dist: Dictionary, pos: Vector2i, delta: Vector2i) -> bool:
	var target: Vector2i = pos + delta
	if not dist.has(pos) or not dist.has(target):
		return false
	return int(dist[target]) < int(dist[pos])


static func delta_of(verb: String) -> Vector2i:
	return Rules.DIRECTIONS[verb]


static func key(state: Dictionary) -> String:
	var bucket: int = mini(int(floorf(float(state["still"]))), 7)
	return "%s|%s|%s|%s|%s|%s|%s|%s|%s|%d|%s|%s|%s|%s|%s|%s|%d" % [
		state["pos"], state["held"], state["staff"], state["key"], state["guardian"],
		state["gate_open"], state["revealed"], state["mirror_off"], state["rotating"],
		int(state["rot"]) % 4, state["chest_open"], state["key_seen"], state["left_chest"],
		state["left_start"], state["returned"], state["echo_loud"], bucket,
	]


static func _apply(state: Dictionary, verb: String) -> Dictionary:
	if verb == "tick":
		return {"ok": true, "state": Rules.step(state, 1.0), "reason": ""}
	return Rules.act(state, verb)


## Breadth-first search from `start` over `verbs`, where `goal_only` restricts
## moves to goal-seeking presses. Returns the shortest solving verb list (empty if
## none), the number of distinct states seen and the cells the figure reached.
static func search(start: Dictionary, goal_only: bool, verbs: Array) -> Dictionary:
	var dist: Dictionary = plain_distance(int(start["room"]))
	var seen: Dictionary = {key(start): true}
	var cells: Dictionary = {start["pos"]: true}
	var nodes: Array = [{"state": start, "parent": -1, "verb": ""}]
	var head: int = 0
	while head < nodes.size():
		var node: Dictionary = nodes[head]
		var current: Dictionary = node["state"]
		var here: Vector2i = current["pos"]
		for verb in verbs:
			var name: String = str(verb)
			if goal_only and not _goal_allowed(dist, here, name):
				continue
			var result: Dictionary = _apply(current, name)
			if name != "tick" and not bool(result["ok"]):
				continue
			var next: Dictionary = result["state"]
			var k: String = key(next)
			if seen.has(k):
				continue
			seen[k] = true
			cells[next["pos"]] = true
			nodes.append({"state": next, "parent": head, "verb": name})
			if Rules.is_solved(next):
				return {"path": _path(nodes, nodes.size() - 1), "states": seen.size(), "cells": cells.size()}
		head += 1
	return {"path": [], "states": seen.size(), "cells": cells.size()}


static func _goal_allowed(dist: Dictionary, here: Vector2i, verb: String) -> bool:
	if not GOAL_VERBS.has(verb):
		return false
	if verb == "open_chest":
		return true
	return is_goal_move(dist, here, delta_of(verb))


static func _path(nodes: Array, index: int) -> Array:
	var out: Array = []
	var cursor: int = index
	while cursor > 0:
		out.push_front(str(nodes[cursor]["verb"]))
		cursor = int(nodes[cursor]["parent"])
	return out


## Same room with every koan requirement already satisfied, so a test can check the
## layout alone is navigable by goal-seeking presses.
static func cleared(index: int) -> Dictionary:
	var s: Dictionary = Rules.new_room(index)
	s["gate_open"] = true
	s["revealed"] = true
	s["mirror_off"] = true
	s["rotating"] = false
	s["returned"] = true
	s["key_seen"] = true
	s["left_chest"] = true
	s["chest_open"] = false
	s["guardian"] = Rules.NONE
	s["staff"] = Rules.NONE
	s["mirror_walls"] = []
	s["echoes"] = []
	s["echo_loud"] = false
	var kinds: Array = []
	for kind in s["kinds"]:
		if kind != "key":
			kinds.append(kind)
	s["kinds"] = kinds
	s["key"] = Rules.NONE
	return s


## True when the goal-only search from `start` finds a non-goal (walk-away) move.
static func path_has_away_move(index: int, start: Dictionary, path: Array) -> bool:
	var dist: Dictionary = plain_distance(index)
	var cursor: Dictionary = start
	for verb in path:
		var name: String = str(verb)
		if MOVES.has(name) and not is_goal_move(dist, cursor["pos"], delta_of(name)):
			return true
		cursor = _apply(cursor, name)["state"]
	return false
