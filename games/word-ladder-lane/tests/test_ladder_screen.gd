extends SceneTree
## The ladder climbs from START at the foot to GOAL at the top, the cards and tools fit the first
## screen, the tree and hill start under the title, and a win always leads somewhere.
const Factory = preload("res://scripts/level_factory.gd")

var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	call_deferred("_run")


func _solve(app: Node) -> void:
	for step in Factory.reference_solution(int(app.state["level"])):
		app._choose(int(step))


func _clean() -> void:
	for file in DirAccess.get_files_at("user://"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + file))


func _run() -> void:
	_clean()
	for size in [Vector2i(414, 896), Vector2i(414, 815), Vector2i(504, 896), Vector2i(672, 896)]:  # 815: what a notch and home bar leave
		root.size = size
		root.content_scale_size = size
		var app = load("res://scenes/main.tscn").instantiate()
		root.add_child(app)
		app._set_reduced_motion(true, false)
		for index in [0, 60, 100, 127, 180, 199]:
			app.Progress.set_level(app.state, index)
			app.state["unlocked"] = 1 if index == 0 else Factory.COUNT
			app._load_level()
			for i in 4:
				await process_frame
			var above: float = app.goal_tiles[0].global_position.y
			for r in range(app.ladder_rows.size() - 1, -1, -1):
				var y: float = app.ladder_rows[r][0].global_position.y
				expect(y > above, "ladder %d: rung %d is below the one after it" % [index + 1, r])
				above = y
			expect(app.hint_button.get_global_rect().end.y <= size.y, "%s, ladder %d: cards and tools fit the first screen (%d)" % [str(size), index + 1, int(app.hint_button.get_global_rect().end.y)])
			var title_end: float = app.chapter_label.get_global_rect().end.y
			expect(absf(app.lane.global_position.y + app.lane.hill_top() - title_end) < 1.0, "ladder %d: the tree and hill start under the title" % (index + 1))
			expect(app.board_box.global_position.y >= title_end + 25.0, "ladder %d: some hill shows above the ladder" % (index + 1))
			_solve(app)
			for i in 3:
				await process_frame
			expect(app.onward_button.visible and not app.choices.visible and app.lane.evening, "ladder %d: a win shows the way on and the evening" % (index + 1))
			expect(app.onward_button.get_global_rect().end.y <= size.y, "%s, ladder %d: the way on is on the first screen" % [str(size), index + 1])
			app._undo()
			expect(app.choices.visible and not app.onward_button.visible and not app.lane.evening, "ladder %d: Undo brings the cards and the day back" % (index + 1))
			app._restart()
		if size == Vector2i(414, 896):
			app.Progress.set_level(app.state, Factory.COUNT - 1)
			app._load_level()
			_solve(app)
			expect(app.onward_button.text == "Today's board", "the last ladder leads to today's board (%s)" % app.onward_button.text)
			app._onward()
			expect(app._in_daily(), "today's board opens")
			_solve(app)
			expect(app.onward_button.text == "Back to my boards", "today's board leads back")
			app._onward()
			expect(not app._in_daily(), "back on the journey")
			app.Progress.set_level(app.state, 60)
			app._load_level()
			app.choices.get_child(0).grab_focus()
			app._choose(int(Factory.reference_solution(60)[0]))
			var owner_now: Control = root.gui_get_focus_owner()
			expect(owner_now != null and owner_now.get_parent() == app.choices and not owner_now.disabled, "focus stays on a playable card after a move")
			# Ladder 104 can be filled without reaching the goal: say so, and offer Undo.
			app._restart()
			app.Progress.set_level(app.state, 103)
			app._load_level()
			var tries := 0
			while app.state["entries"].has(0) and tries < 200:
				tries += 1
				var options: Array = app.Rules.options(app.level, app.state["entries"])
				var last_step: bool = app.state["entries"].count(0) == 1
				var pick := -1
				for option in options:
					if not last_step or str(app.level["words"][int(option) - 1]) != str(app.level["goal"]):
						pick = int(option)
						if randf() < 0.5:
							break
				if pick < 0:
					app._restart()
					continue
				for card in app.choices.get_children():
					if not card.disabled:
						card.grab_focus()
						break
				app._choose(pick)
			if not app.state["entries"].has(0) and not app.Rules.complete(app.level, app.state["entries"]):
				expect(app.guidance.text.contains("Undo your last choice"), "a full ladder that misses the goal says what to do")
				expect(app.undo_button.has_focus(), "focus moves to Undo when no card is left")
			else:
				expect(false, "test setup: a full wrong ladder was built")
			app.Progress.set_level(app.state, 60)
			app._load_level()
			app._restart()
			app.hint_button.grab_focus()
			app._choose(int(Factory.reference_solution(60)[0]))
			expect(app.hint_button.has_focus(), "a step filled in by Hint leaves focus on Hint")
			app._restart()
			_solve(app)
			expect(app.onward_button.has_focus(), "focus moves to the way on after a win")
		app.queue_free()
		await process_frame
		_clean()
	print("ladder screen checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
