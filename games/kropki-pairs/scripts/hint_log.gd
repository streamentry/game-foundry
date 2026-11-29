extends RefCounted
## Hint bookkeeping shared by every game (QA checklist G8).
##
## A hint is two presses on the same board:
##   1. "nudge"  - point at a wrong mark, or highlight the row, region or word
##                 where the next step is. Nothing on the board changes.
##   2. "reveal" - if the board has not changed since the nudge, fill in that one
##                 step through the game's normal (undoable) move path.
## Hints are free and unlimited. Reveals are counted per level on this device
## and shown on the solve message, never scored or penalised.

const PATH := "user://hints.json"

static var _counts := {}
static var _loaded := false
## The last nudge: level key, board fingerprint and the hint dictionary.
static var _pending := {}


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	_counts = {}
	if not FileAccess.file_exists(PATH):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(PATH)) != OK:
		return
	var data: Variant = json.data
	if typeof(data) != TYPE_DICTIONARY:
		return
	for key in data:
		var value: Variant = data[key]
		if typeof(value) in [TYPE_INT, TYPE_FLOAT] and float(value) >= 0.0:
			_counts[str(key)] = int(value)


static func _save() -> void:
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	if file == null:
		push_warning("Hint count could not be saved: %s" % FileAccess.get_open_error())
		return
	file.store_string(JSON.stringify(_counts))


## Reveals used on this level.
static func used(level_key: String) -> int:
	_load()
	return int(_counts.get(level_key, 0))


static func add(level_key: String) -> int:
	_load()
	_counts[level_key] = used(level_key) + 1
	_save()
	return _counts[level_key]


## Text for the solve message, e.g. "Solved with 2 hints." or "" with none.
static func solved_note(level_key: String) -> String:
	var n := used(level_key)
	if n == 0:
		return ""
	return _t("Solved with 1 hint.") if n == 1 else _t("Solved with %d hints.") % n


## Decide what one press of the Hint button does.
## `hint` is the game's pure next_hint() result:
##   {"kind": "mistake"|"reveal"|"none", "cells": [...], "area": [...], "text": ...,
##    "reveal_text": ...}
## `fingerprint` is any value that changes whenever the board changes
## (for example str(entries)). Returns "mistake", "nudge", "reveal" or "none".
static func step(level_key: String, fingerprint: String, hint: Dictionary) -> String:
	var kind := str(hint.get("kind", "none"))
	if kind != "reveal":
		_pending = {}
		return kind
	if _pending.get("level") == level_key and _pending.get("board") == fingerprint:
		_pending = {}
		add(level_key)
		return "reveal"
	_pending = {"level": level_key, "board": fingerprint}
	return "nudge"


## Forget a pending nudge (call on level change or restart).
static func reset_pending() -> void:
	_pending = {}


## Test helper: clear saved counts.
static func clear_all() -> void:
	_counts = {}
	_loaded = true
	_pending = {}
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))


## Translated through the game's string table (QA Z4); English when no table matches.
static func _t(text: String) -> String:
	return str(TranslationServer.translate(text))
