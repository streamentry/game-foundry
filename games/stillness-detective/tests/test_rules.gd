extends SceneTree
## Rule checks for Stillness Detective: stillness, holds, the Standard and Gentle
## settings, stray input, monotonicity over scripted traces, notes, answers,
## determinism and invalid input.

const Content = preload("res://scripts/case_content.gd")
const Rules = preload("res://scripts/case_rules.gd")

## The teahouse case (case 1) is the one these rule traces are written against.
const CLUE_IDS: Array = ["floor_ring", "ticking", "draft", "latch_thread", "ledger"]
const OPTION_IDS: Array = ["latched_inside", "blue_thread", "steam_warped"]
const CORRECT_OPTION: String = "blue_thread"

const IDLE_FOCUS: Vector2 = Vector2(190.0, 200.0)
const CLOCK: Vector2 = Vector2(300.0, 110.0)
const STEAM: Vector2 = Vector2(110.0, 270.0)
const LATCH: Vector2 = Vector2(330.0, 240.0)
const SCROLL: Vector2 = Vector2(300.0, 326.0)
const TRACE_DT: float = 0.1

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	_check_stillness()
	_check_grasping_versus_letting_go()
	_check_settle_jitter()
	_check_dim()
	_check_watch_and_lean()
	_check_lift_grace()
	_check_stray_input()
	_check_standard_and_gentle()
	_check_traces()
	_check_pace_and_notes()
	_check_answers()
	_check_determinism()
	_check_invalid_input()
	_check_restore()
	print("Stillness Detective rules: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func make_input(touching: bool = false, focus: Vector2 = IDLE_FOCUS, eyes: bool = false) -> Dictionary:
	return {"touching": touching, "focus": focus, "eyes_closed": eyes}


## Repeats one sample count times.
func seg(count: int, sample: Dictionary) -> Array:
	var out: Array = []
	for i in range(count):
		out.append(sample)
	return out


## Alternates between two samples, starting with a.
func alternate(count: int, a: Dictionary, b: Dictionary) -> Array:
	var out: Array = []
	for i in range(count):
		out.append(a if i % 2 == 0 else b)
	return out


## On/off cycles of a touch or a focus.
func cycle_steps(on_count: int, off_count: int, cycles: int, on: Dictionary, off: Dictionary) -> Array:
	var out: Array = []
	for c in range(cycles):
		out.append_array(seg(on_count, on))
		out.append_array(seg(off_count, off))
	return out


func concat_parts(parts: Array) -> Array:
	var out: Array = []
	for part in parts:
		out.append_array(part)
	return out


## Steps a case through samples, each dt seconds long.
func play(state: Dictionary, dt: float, samples: Array) -> Dictionary:
	var current: Dictionary = state
	for sample in samples:
		current = Rules.step(current, dt, sample)["state"]
	return current


func run_steps(state: Dictionary, count: int, dt: float, sample: Dictionary) -> Dictionary:
	return play(state, dt, seg(count, sample))


## A touch at a point on one frame, then the finger is up. Sets the focus
## without a large move, the way the room does on a real press.
func tap_at(state: Dictionary, point: Vector2, eyes: bool = false) -> Dictionary:
	return Rules.step(state, 0.5, make_input(true, point, eyes))["state"]


func has_clue(state: Dictionary, id: String) -> bool:
	return Rules.revealed_clues(state).has(id)


func ratio(state: Dictionary, id: String) -> float:
	return Rules.progress_ratio(state, id)


## Plays the intended solution on Standard, in 0.5 s steps.
func full_case(seed_value: int) -> Dictionary:
	var s: Dictionary = Rules.new_case(seed_value)
	s = run_steps(s, 16, 0.5, make_input())
	s = tap_at(s, CLOCK)
	s = run_steps(s, 8, 0.5, make_input(false, CLOCK, true))
	s = run_steps(s, 10, 0.5, make_input(true, STEAM))
	s = Rules.step(s, 0.5, make_input(false, STEAM))["state"]
	s = run_steps(s, 6, 0.5, make_input(true, LATCH))
	s = run_steps(s, 7, 0.5, make_input(true, SCROLL))
	return s


func _check_stillness() -> void:
	var start: Dictionary = Rules.new_case(11)
	expect(Rules.revealed_clues(start).is_empty(), "a new case has no clues found")
	expect(not start["solved"], "a new case is unsolved")
	var eight: Dictionary = run_steps(start, 16, 0.5, make_input())
	expect(has_clue(eight, "floor_ring"), "eight seconds of stillness reveals the floor ring on Standard")
	expect(eight["open_note"] == "floor_ring", "the new clue opens as the one note")
	var seven: Dictionary = run_steps(start, 15, 0.5, make_input())
	expect(not has_clue(seven, "floor_ring"), "7.5 seconds is not enough for the settle clue on Standard")
	var four: Dictionary = run_steps(start, 8, 0.5, make_input())
	expect(absf(ratio(four, "floor_ring") - 0.5) < 0.001, "progress reads half way at four seconds")
	expect(Rules.active_clue(four) == "floor_ring", "the settle clue is the active one")
	var touched: Dictionary = Rules.step(four, 0.5, make_input(true))["state"]
	expect(ratio(touched, "floor_ring") == 0.0, "a touch resets settle progress on Standard")
	var nudged: Dictionary = Rules.step(four, 0.5, make_input(false, IDLE_FOCUS + Vector2(30.0, 0.0)))["state"]
	expect(ratio(nudged, "floor_ring") == 0.0, "a 30 px focus move resets settle progress on Standard")
	var toggled: Dictionary = Rules.step(four, 0.5, make_input(false, IDLE_FOCUS, true))["state"]
	expect(ratio(toggled, "floor_ring") == 0.0, "toggling eyes resets settle progress")


func _check_grasping_versus_letting_go() -> void:
	var start: Dictionary = Rules.new_case(11)
	var taps: Dictionary = play(start, 0.5, alternate(60, make_input(true), make_input(false)))
	expect(Rules.revealed_clues(taps).is_empty(), "rapid taps for 30 seconds reveal nothing on Standard")
	expect(ratio(taps, "floor_ring") == 0.0, "tapping keeps settle at zero on Standard")
	var gripped: Dictionary = run_steps(start, 40, 0.5, make_input(true))
	expect(Rules.revealed_clues(gripped).is_empty(),
		"holding a finger down on empty wall for 20 seconds reveals nothing")
	var jitter: Dictionary = play(start, 0.5, alternate(16, make_input(), make_input(false, IDLE_FOCUS + Vector2(12.0, 0.0))))
	expect(not has_clue(jitter, "floor_ring"), "a 12 px wobble never reveals the settle clue on Standard")
	var rested: Dictionary = run_steps(start, 16, 0.5, make_input())
	expect(has_clue(rested, "floor_ring") and not has_clue(taps, "floor_ring"),
		"letting go beats grasping on the same clue")


## Small tremor (4 px) is fine on both settings. A 12 px wobble is movement on
## Standard but sits inside the Gentle radius.
func _check_settle_jitter() -> void:
	var small: Array = alternate(16, make_input(false, IDLE_FOCUS),
		make_input(false, IDLE_FOCUS + Vector2(4.0, 0.0)))
	var wobble: Array = alternate(16, make_input(false, IDLE_FOCUS),
		make_input(false, IDLE_FOCUS + Vector2(12.0, 0.0)))
	expect(has_clue(play(Rules.new_case(11, "standard"), 0.5, small), "floor_ring"),
		"a 4 px tremor does not stop the settle clue on Standard")
	expect(has_clue(play(Rules.new_case(11, "gentle"), 0.5, small), "floor_ring"),
		"a 4 px tremor does not stop the settle clue on Gentle")
	expect(not has_clue(play(Rules.new_case(11, "standard"), 0.5, wobble), "floor_ring"),
		"a 12 px wobble stops the settle clue on Standard")
	expect(has_clue(play(Rules.new_case(11, "gentle"), 0.5, wobble), "floor_ring"),
		"a 12 px wobble inside the Gentle radius reveals the settle clue")


func _check_dim() -> void:
	var start: Dictionary = Rules.new_case(11)
	var far_eyes: Dictionary = run_steps(start, 20, 0.5, make_input(false, IDLE_FOCUS, true))
	expect(not has_clue(far_eyes, "ticking"), "eyes closed far from the clock reveals nothing")
	var open_at_clock: Dictionary = run_steps(start, 20, 0.5, make_input(false, CLOCK, false))
	expect(not has_clue(open_at_clock, "ticking"), "eyes open at the clock does not reveal the clue")
	var fidget: Dictionary = start
	for i in range(60):
		var focus: Vector2 = CLOCK if i % 2 == 0 else CLOCK + Vector2(0.0, 120.0)
		fidget = Rules.step(fidget, 0.5, make_input(false, focus, true))["state"]
	expect(not has_clue(fidget, "ticking"), "moving the focus around the clock never reveals it")
	var near: Dictionary = tap_at(start, CLOCK)
	near = run_steps(near, 7, 0.5, make_input(false, CLOCK, true))
	expect(not has_clue(near, "ticking"), "3.5 seconds at the clock is not yet enough on Standard")
	near = Rules.step(near, 0.5, make_input(false, CLOCK, true))["state"]
	expect(has_clue(near, "ticking"), "four seconds with eyes closed at the clock reveals ticking")
	var gentle_near: Dictionary = tap_at(Rules.new_case(11, "gentle"), CLOCK)
	gentle_near = run_steps(gentle_near, 6, 0.5, make_input(false, CLOCK, true))
	expect(not has_clue(gentle_near, "ticking"), "3 seconds at the clock is not yet enough on Gentle")
	gentle_near = Rules.step(gentle_near, 0.5, make_input(false, CLOCK, true))["state"]
	expect(has_clue(gentle_near, "ticking"), "3.5 seconds at the clock reveals ticking on Gentle")
	expect(Rules.focus_strength(Rules.new_case(11), CLOCK, "clock") == 1.0, "focus strength is full at the clock")
	expect(Rules.focus_strength(Rules.new_case(11), IDLE_FOCUS, "clock") == 0.0, "focus strength is zero far away")
	var half: float = Rules.focus_strength(Rules.new_case(11), CLOCK + Vector2(35.0, 0.0), "clock")
	expect(half > 0.5 and half < 1.0, "focus strength falls off between centre and edge")
	expect(Rules.focus_strength(Rules.new_case(11), CLOCK, "nowhere") == 0.0, "unknown target has no strength")


func _check_watch_and_lean() -> void:
	var start: Dictionary = Rules.new_case(11)
	var watched: Dictionary = run_steps(start, 10, 0.5, make_input(true, STEAM))
	expect(has_clue(watched, "draft"), "five seconds on the steam reveals the draft on Standard")
	var lifted: Dictionary = run_steps(start, 9, 0.5, make_input(true, STEAM))
	lifted = Rules.step(lifted, 0.5, make_input(false, STEAM))["state"]
	expect(not has_clue(lifted, "draft") and ratio(lifted, "draft") == 0.0,
		"a half-second lift starts the steam hold over on Standard")
	var elsewhere: Dictionary = run_steps(start, 20, 0.5, make_input(true, IDLE_FOCUS))
	expect(not has_clue(elsewhere, "draft"), "holding away from the steam reveals nothing")
	var stabbed: Dictionary = play(start, 0.5, alternate(40, make_input(true, STEAM), make_input(false, STEAM)))
	expect(not has_clue(stabbed, "draft"), "rapid taps on the steam do not reveal the draft")
	var leaned: Dictionary = run_steps(start, 6, 0.5, make_input(true, LATCH))
	expect(has_clue(leaned, "latch_thread"), "three seconds on the latch reveals the thread")
	expect(not has_clue(leaned, "ledger"), "leaning on the latch does not reveal the ledger")
	var short: Dictionary = run_steps(start, 5, 0.5, make_input(true, LATCH))
	expect(not has_clue(short, "latch_thread"), "2.5 seconds on the latch is not enough")
	var scroll: Dictionary = run_steps(start, 6, 0.5, make_input(true, SCROLL))
	expect(has_clue(scroll, "ledger") and not has_clue(scroll, "latch_thread"),
		"leaning on the scroll reveals only the ledger")


## A brief lift keeps WATCH/LEAN progress on Gentle; a longer one resets it.
## Standard keeps progress only for a lift under 0.25 s.
func _check_lift_grace() -> void:
	var std_held: Dictionary = run_steps(Rules.new_case(11, "standard"), 6, 0.5, make_input(true, STEAM))
	var gen_held: Dictionary = run_steps(Rules.new_case(11, "gentle"), 6, 0.5, make_input(true, STEAM))
	expect(absf(ratio(std_held, "draft") - 0.6) < 0.001, "3 s on the steam is 60% of Standard's 5 s")
	expect(absf(ratio(gen_held, "draft") - 0.75) < 0.001, "3 s on the steam is 75% of Gentle's 4 s")
	var std_brief: Dictionary = Rules.step(std_held, 0.2, make_input(false, STEAM))["state"]
	expect(absf(ratio(std_brief, "draft") - 0.6) < 0.001, "a 0.2 s lift keeps Standard progress")
	var std_long: Dictionary = Rules.step(std_held, 0.5, make_input(false, STEAM))["state"]
	expect(ratio(std_long, "draft") == 0.0, "a 0.5 s lift resets Standard progress")
	var gen_lift: Dictionary = Rules.step(gen_held, 0.5, make_input(false, STEAM))["state"]
	expect(absf(ratio(gen_lift, "draft") - 0.75) < 0.001, "a 0.5 s lift keeps Gentle progress")
	var gen_long: Dictionary = Rules.step(gen_held, 1.0, make_input(false, STEAM))["state"]
	expect(ratio(gen_long, "draft") == 0.0, "a 1 s lift resets Gentle progress")
	var resumed: Dictionary = play(gen_held, 0.5, concat_parts([seg(1, make_input(false, STEAM)), seg(1, make_input(true, STEAM))]))
	expect(absf(ratio(resumed, "draft") - 0.875) < 0.001,
		"a brief Gentle lift then a touch keeps the hold going (3.5 of 4 s)")


## One stray halves Gentle progress; Standard zeroes it. Two strays close
## together drain Gentle to zero. A large move counts as a stray.
func _check_stray_input() -> void:
	var gen_settle: Dictionary = run_steps(Rules.new_case(11, "gentle"), 5, 0.5, make_input())
	var before: float = ratio(gen_settle, "floor_ring")
	expect(absf(before - 2.5 / 6.4) < 0.001, "2.5 s of Gentle settle is 2.5 of 6.4 seconds")
	var tapped: Dictionary = Rules.step(gen_settle, 0.5, make_input(true))["state"]
	expect(absf(ratio(tapped, "floor_ring") - before * 0.5) < 0.001, "a single tap halves Gentle settle progress")
	var lift: Dictionary = Rules.step(tapped, 0.5, make_input(false))["state"]
	var again: Dictionary = Rules.step(lift, 0.5, make_input(true))["state"]
	expect(ratio(again, "floor_ring") == 0.0, "two taps within 1.5 s drain Gentle progress to zero")
	var std_settle: Dictionary = run_steps(Rules.new_case(11, "standard"), 5, 0.5, make_input())
	var std_tapped: Dictionary = Rules.step(std_settle, 0.5, make_input(true))["state"]
	expect(ratio(std_tapped, "floor_ring") == 0.0, "a single tap zeroes Standard settle progress")
	var moved: Dictionary = Rules.step(gen_settle, 0.5, make_input(false, IDLE_FOCUS + Vector2(40.0, 0.0)))["state"]
	expect(absf(ratio(moved, "floor_ring") - before * 0.5) < 0.001,
		"a 40 px move halves Gentle settle progress")
	var std_moved: Dictionary = Rules.step(std_settle, 0.5, make_input(false, IDLE_FOCUS + Vector2(40.0, 0.0)))["state"]
	expect(ratio(std_moved, "floor_ring") == 0.0, "a 40 px move zeroes Standard settle progress")


func _check_standard_and_gentle() -> void:
	var std: Dictionary = Rules.new_case(11, "standard")
	var gen: Dictionary = Rules.new_case(11, "gentle")
	expect(absf(Rules.required_seconds(std, "floor_ring") - 8.0) < 0.001, "Standard settle needs 8 seconds")
	expect(absf(Rules.required_seconds(gen, "floor_ring") - 6.4) < 0.001, "Gentle settle needs 6.4 seconds")
	for id in CLUE_IDS:
		expect(Rules.required_seconds(gen, String(id)) <= Rules.required_seconds(std, String(id)),
			"Gentle never needs longer than Standard for %s" % String(id))
	expect(float(Rules.PACE_RULES["gentle"]["jitter"]) > float(Rules.PACE_RULES["standard"]["jitter"]),
		"Gentle tolerates more movement than Standard")
	expect(float(Rules.PACE_RULES["gentle"]["lift_grace"]) > float(Rules.PACE_RULES["standard"]["lift_grace"]),
		"Gentle allows a longer lift than Standard")
	expect(Rules.normalize_pace("slow") == "gentle", "legacy slow reads as gentle")
	expect(Rules.normalize_pace("normal") == "standard", "legacy normal reads as standard")
	expect(Rules.normalize_pace("fast") == "", "an unknown pace name is not accepted")
	expect(Rules.new_case(11, "slow")["pace"] == "gentle", "a case built with legacy slow is gentle")
	expect(Rules.set_pace(std, "gentle")["state"]["pace"] == "gentle", "set_pace switches to gentle")
	expect(Rules.set_pace(gen, "slow")["state"]["pace"] == "gentle", "set_pace accepts the legacy name")
	expect(not Rules.set_pace(gen, "fast")["ok"], "unknown pace is rejected")


## Every scripted trace: anything Standard reveals, Gentle reveals too, and no
## later. Each trace is named so a failure says which situation broke.
func traces() -> Dictionary:
	var idle: Dictionary = make_input()
	var on_steam: Dictionary = make_input(true, STEAM)
	var off_steam: Dictionary = make_input(false, STEAM)
	var out: Dictionary = {}
	out["still"] = seg(200, idle)
	out["tremor_4px"] = alternate(200, make_input(false, IDLE_FOCUS),
		make_input(false, IDLE_FOCUS + Vector2(4.0, 0.0)))
	out["tremor_18px"] = alternate(200, make_input(false, IDLE_FOCUS),
		make_input(false, IDLE_FOCUS + Vector2(18.0, 0.0)))
	out["brief_lifts_steam"] = cycle_steps(20, 2, 4, on_steam, off_steam)
	out["lift_0_5s_steam"] = concat_parts([seg(20, on_steam), seg(5, off_steam), seg(25, on_steam)])
	out["one_stray_tap_settle"] = concat_parts([seg(40, idle), seg(1, make_input(true)), seg(120, idle)])
	var moved_steam: Dictionary = make_input(true, STEAM + Vector2(40.0, 0.0))
	out["one_large_move_steam"] = concat_parts([seg(30, on_steam), seg(1, moved_steam), seg(80, moved_steam)])
	out["restless_taps_steam"] = cycle_steps(5, 5, 30, on_steam, off_steam)
	out["restless_taps_dim_clock"] = cycle_steps(5, 5, 30,
		make_input(true, CLOCK, true), make_input(false, CLOCK, true))
	out["restless_moves_steam"] = alternate(300, on_steam, moved_steam)
	out["wrong_location"] = seg(200, make_input(true))
	out["eyes_at_clock_after_tap"] = concat_parts([seg(1, make_input(true, CLOCK)),
		seg(60, make_input(false, CLOCK, true))])
	return out


func reveal_times(pace: String, samples: Array) -> Dictionary:
	var state: Dictionary = Rules.new_case(11, pace)
	var times: Dictionary = {}
	var elapsed: float = 0.0
	for sample in samples:
		elapsed += TRACE_DT
		state = Rules.step(state, TRACE_DT, sample)["state"]
		for id in Rules.revealed_clues(state):
			if not times.has(id):
				times[id] = elapsed
	return times


func _found(by: Dictionary, trace_name: String, id: String) -> bool:
	return by.has(trace_name) and (by[trace_name] as Dictionary).has(id)


func _earlier(std_by: Dictionary, gen_by: Dictionary, trace_name: String, id: String) -> bool:
	return _found(std_by, trace_name, id) and _found(gen_by, trace_name, id) \
		and float(gen_by[trace_name][id]) < float(std_by[trace_name][id])


func _check_traces() -> void:
	var scripted: Dictionary = traces()
	expect(scripted.size() >= 6, "at least six scripted traces")
	var std_by: Dictionary = {}
	var gen_by: Dictionary = {}
	for trace_name in scripted.keys():
		var std: Dictionary = reveal_times("standard", scripted[trace_name])
		var gen: Dictionary = reveal_times("gentle", scripted[trace_name])
		std_by[trace_name] = std
		gen_by[trace_name] = gen
		for id in std.keys():
			expect(gen.has(id), "%s: %s is revealed on Standard but not on Gentle" % [trace_name, id])
			if gen.has(id):
				expect(float(gen[id]) <= float(std[id]) + 0.0001,
					"%s: Gentle reveals %s later than Standard" % [trace_name, id])

	expect(_earlier(std_by, gen_by, "still", "floor_ring"), "still: Gentle reveals the settle clue earlier")
	expect(_found(std_by, "tremor_4px", "floor_ring") and _found(gen_by, "tremor_4px", "floor_ring"),
		"a small tremor reveals the settle clue on both settings")
	expect(_found(gen_by, "tremor_18px", "floor_ring") and not _found(std_by, "tremor_18px", "floor_ring"),
		"a tremor inside the Gentle radius reveals the settle clue on Gentle only")
	expect(_earlier(std_by, gen_by, "brief_lifts_steam", "draft"),
		"brief lifts keep progress on both, and Gentle reveals the draft earlier")
	expect(_found(gen_by, "lift_0_5s_steam", "draft") and not _found(std_by, "lift_0_5s_steam", "draft"),
		"a 0.5 s lift between holds keeps Gentle progress but resets Standard")
	expect(_earlier(std_by, gen_by, "one_stray_tap_settle", "floor_ring"),
		"one stray tap halves on Gentle, so Gentle reveals the settle clue earlier")
	expect(_earlier(std_by, gen_by, "one_large_move_steam", "draft"),
		"one large move halves on Gentle, so Gentle reveals the draft earlier")
	expect(_earlier(std_by, gen_by, "eyes_at_clock_after_tap", "ticking"),
		"Gentle reveals the ticking clue earlier after a single touch")
	expect(std_by["restless_taps_steam"].is_empty() and gen_by["restless_taps_steam"].is_empty(),
		"restless tapping on the steam reveals nothing on either setting")
	expect(not _found(std_by, "restless_taps_dim_clock", "ticking") and not _found(gen_by, "restless_taps_dim_clock", "ticking"),
		"restless tapping at the clock reveals nothing on either setting")
	expect(std_by["restless_moves_steam"].is_empty() and gen_by["restless_moves_steam"].is_empty(),
		"restless moving on the steam reveals nothing on either setting")
	expect(std_by["wrong_location"].is_empty() and gen_by["wrong_location"].is_empty(),
		"holding at the wrong place reveals nothing on either setting")


func _check_pace_and_notes() -> void:
	var gentle_settle: Dictionary = run_steps(Rules.new_case(11, "gentle"), 13, 0.5, make_input())
	expect(has_clue(gentle_settle, "floor_ring"), "6.5 seconds reveals the settle clue on Gentle")
	var gentle_short: Dictionary = run_steps(Rules.new_case(11, "gentle"), 12, 0.5, make_input())
	expect(not has_clue(gentle_short, "floor_ring"), "6 seconds is not enough on Gentle")
	var two: Dictionary = run_steps(Rules.new_case(11), 16, 0.5, make_input())
	two = tap_at(two, CLOCK)
	two = run_steps(two, 8, 0.5, make_input(false, CLOCK, true))
	expect(Rules.revealed_clues(two).size() == 2, "two clues are in the notebook")
	expect(two["open_note"] == "ticking", "only the latest clue is held open as a note")
	var closed: Dictionary = Rules.close_note(two)
	expect(closed["ok"] and closed["state"]["open_note"] == "", "closing a note clears it")
	expect(Rules.revealed_clues(closed["state"]).size() == 2, "closing a note keeps the clue")
	expect(not Rules.close_note(closed["state"])["ok"], "no note to close is rejected")


func _check_answers() -> void:
	var partial: Dictionary = run_steps(Rules.new_case(11), 16, 0.5, make_input())
	var early: Dictionary = Rules.answer(partial, 0)
	expect(not early["ok"] and early["state"] == partial, "answering before five clues is rejected")

	var full: Dictionary = full_case(11)
	expect(Rules.is_complete(full), "the intended route finds all five clues")
	expect(Rules.revealed_clues(full).size() == CLUE_IDS.size(), "all five are notebook entries")
	var options: Array = full["options"]
	var wrong: int = options.find("latched_inside")
	var wrong_result: Dictionary = Rules.answer(full, wrong)
	expect(wrong_result["ok"] and not wrong_result["correct"], "a wrong answer is answered, not rejected")
	expect(not wrong_result["state"]["solved"], "a wrong answer does not solve the case")
	expect(wrong_result["state"] == full, "a wrong answer costs nothing and changes no state")
	expect(not Rules.answer(full, 9)["ok"], "an option beyond the list is rejected")
	expect(not Rules.answer(full, -1)["ok"], "a negative option is rejected")
	var right: int = options.find(CORRECT_OPTION)
	var solved_result: Dictionary = Rules.answer(full, right)
	expect(solved_result["ok"] and solved_result["correct"], "the blue thread answer is correct")
	expect(solved_result["state"]["solved"], "a correct answer solves the case")
	expect(not Rules.answer(solved_result["state"], right)["ok"], "a solved case takes no more answers")


func _check_determinism() -> void:
	expect(full_case(99) == full_case(99), "the same seed and script give the same case")
	expect(Rules.new_case(5) == Rules.new_case(5), "new_case is deterministic for a seed")
	var orders: Dictionary = {}
	for seed_value in range(1, 13):
		orders[str(Rules.new_case(seed_value)["options"])] = true
	expect(orders.size() >= 2, "different seeds shuffle the answer options")
	var options: Array = Rules.new_case(7)["options"]
	expect(options.size() == OPTION_IDS.size() and options.has(CORRECT_OPTION),
		"shuffled options keep every answer")


func _check_invalid_input() -> void:
	var start: Dictionary = Rules.new_case(11)
	var before: Dictionary = start.duplicate(true)
	var missing: Dictionary = {"touching": false, "eyes_closed": false}
	var result: Dictionary = Rules.step(start, 0.5, missing)
	expect(not result["ok"] and start == before, "input missing a focus is rejected unchanged")
	expect(not Rules.step(start, 0.5, make_input(false, Vector2(NAN, 0.0)))["ok"],
		"a NaN focus is rejected")
	expect(not Rules.step(start, 0.5, {"touching": 1, "focus": IDLE_FOCUS,
		"eyes_closed": false})["ok"], "a non-bool touching is rejected")
	expect(not Rules.step(start, -0.5, make_input())["ok"], "negative dt is rejected")
	expect(not Rules.step(start, 1.5, make_input())["ok"], "dt above one second is rejected")
	expect(not Rules.step(start, NAN, make_input())["ok"], "NaN dt is rejected")
	expect(start == before, "rejected steps never mutate the state")
	var sample: Dictionary = make_input(true, STEAM)
	var sample_before: Dictionary = sample.duplicate(true)
	var moved: Dictionary = Rules.step(start, 0.5, sample)["state"]
	expect(sample == sample_before, "step never mutates the input")
	expect(start == before and moved != start, "an accepted step returns a new state")
	var zero: Dictionary = Rules.step(start, 0.0, make_input())
	expect(zero["ok"] and zero["state"] == start, "zero dt is accepted and changes nothing")
	expect(not Rules.step({"progress": {}}, 0.5, make_input())["ok"], "a broken state is rejected")
	var bad_pace: Dictionary = start.duplicate(true)
	bad_pace["pace"] = "fast"
	expect(not Rules.step(bad_pace, 0.5, make_input())["ok"], "a state with an unknown pace is rejected")


func _check_restore() -> void:
	var all_ids: Array = CLUE_IDS.duplicate()
	var solved: Dictionary = Rules.restore_case(3, "standard", "teahouse", all_ids, true)
	expect(solved["solved"] and Rules.is_complete(solved), "a full solved case restores as solved")
	var partial: Dictionary = Rules.restore_case(3, "standard", "teahouse", ["floor_ring"], true)
	expect(not partial["solved"], "solved without all clues restores as unsolved")
	var junk: Dictionary = Rules.restore_case(3, "gentle", "teahouse", ["nope", "floor_ring"], false)
	expect(Rules.revealed_clues(junk) == ["floor_ring"] and String(junk["pace"]) == "gentle",
		"unknown clue ids are ignored when restoring")
