extends SceneTree
## Slowstep rules checks: cadence scoring, prompts, timestamps, app switches,
## replay and deterministic painting.

const Rules = preload("res://scripts/slowstep_rules.gd")
const Painting = preload("res://scripts/painting.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + what)


func _repeat(value: float, count: int) -> Array:
    var out: Array = []
    for i in range(count):
        out.append(value)
    return out


## Turns a list of gaps into absolute step times, starting at 0.0.
func _times(intervals: Array) -> Array:
    var times: Array = [0.0]
    for gap in intervals:
        times.append(float(times[times.size() - 1]) + float(gap))
    return times


func _run(seed_value: int, pace: String, intervals: Array, target: int = 100) -> Dictionary:
    var state: Dictionary = Rules.new_walk(seed_value, pace, target)
    for t in _times(intervals):
        var result: Dictionary = Rules.add_step(state, float(t))
        if result["ok"]:
            state = result["state"]
    return state


func _dump(value: Variant) -> String:
    return var_to_str(value)


func _initialize() -> void:
    _check_steady_cadence()
    _check_rushed_and_erratic()
    _check_grasping_versus_letting_go()
    _check_prompts()
    _check_timestamps()
    _check_app_switch()
    _check_replay_and_determinism()
    _check_painting()
    print("Slowstep rules: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)


func _check_steady_cadence() -> void:
    var steady: Dictionary = _run(7, "normal", _repeat(2.0, 39), 40)
    expect(Rules.smudge_count(steady) == 0, "steady slow taps produce zero smudges")
    expect(Rules.clean_count(steady) == 40, "steady slow taps paint 40 clean strokes")
    expect(Rules.is_done(steady), "steady walk finishes at its target")
    var jitter: Array = []
    for i in range(39):
        jitter.append(1.9 if i % 2 == 0 else 2.1)
    expect(Rules.smudge_count(_run(7, "normal", jitter)) == 0, "small even jitter inside the band stays clean")
    expect(Rules.clean_count(_run(7, "normal", _repeat(1.2, 1))) == 2, "band lower edge 1.2 s is accepted")
    expect(Rules.progress(_run(7, "normal", _repeat(2.0, 19), 40)) == 0.5, "progress is steps over target")


func _check_rushed_and_erratic() -> void:
    var rushed: Dictionary = _run(7, "normal", _repeat(0.6, 39), 40)
    expect(Rules.smudge_count(rushed) == 39, "rushed taps smudge every step after the first")
    expect(Rules.clean_count(rushed) == 1, "rushed taps leave only the first stroke clean")
    var erratic: Array = []
    for i in range(39):
        erratic.append(1.3 if i % 2 == 0 else 2.4)
    var jagged: Dictionary = _run(7, "normal", erratic, 40)
    expect(Rules.smudge_count(jagged) == 38, "alternating in-band intervals smudge as erratic")
    expect(Rules.smudge_count(_run(7, "normal", _repeat(4.0, 39), 40)) == 0, "slow overshoot is loose, not smudged")
    expect(Rules.clean_count(_run(7, "normal", _repeat(4.0, 39), 40)) == 1, "overshoot past the band is not clean")
    expect(Rules.clean_count(_run(7, "slow", _repeat(2.8, 39), 40)) == 40, "2.8 s is clean on Slow pace")
    expect(Rules.clean_count(_run(7, "normal", _repeat(2.8, 39), 40)) == 1, "2.8 s is loose on Normal pace")


## Counter-intuitive rule: after one rushed slip, hurrying to catch up is worse
## than settling straight back into the slow rhythm.
func _check_grasping_versus_letting_go() -> void:
    var grasp: Array = _repeat(2.0, 9) + [0.5] + _repeat(0.6, 12) + _repeat(2.0, 17)
    var letgo: Array = _repeat(2.0, 9) + [0.5] + _repeat(2.0, 29)
    var grasping: Dictionary = _run(11, "normal", grasp)
    var letting: Dictionary = _run(11, "normal", letgo)
    expect(Rules.clean_count(grasping) == 26, "grasping after a slip paints 26 clean strokes")
    expect(Rules.clean_count(letting) == 38, "letting go after a slip paints 38 clean strokes")
    expect(Rules.clean_count(letting) > Rules.clean_count(grasping), "letting go beats grasping for clean strokes")
    expect(Rules.smudge_count(letting) < Rules.smudge_count(grasping), "letting go smudges less than grasping")


func _check_prompts() -> void:
    var four: Dictionary = _run(9, "normal", _repeat(2.0, 3))
    expect(Rules.current_prompt(four) == "", "no prompt before five clean steps")
    var five: Dictionary = _run(9, "normal", _repeat(2.0, 4))
    var text: String = Rules.current_prompt(five)
    expect(text != "" and Rules.PROMPTS.has(text), "fifth clean step shows one authored prompt")
    expect(int(five["prompts_shown"]) == 1, "one prompt counted after five clean steps")
    var stacked: Dictionary = Rules.add_step(five, 10.0)["state"]
    stacked = Rules.add_step(stacked, 12.0)["state"]
    expect(Rules.current_prompt(stacked) == text and int(stacked["prompts_shown"]) == 1,
        "a second prompt never replaces an active one")
    expect(Rules.current_prompt(Rules.tick(five, 13.9)) == text, "prompt stays until its time is up")
    expect(Rules.current_prompt(Rules.tick(five, 14.0)) == "", "tick clears a prompt at its end time")
    expect(Rules.current_prompt(Rules.tick(five, 1.0)) == text, "tick with an earlier time changes nothing")
    var after_gap: Dictionary = Rules.add_step(stacked, 14.0)["state"]
    expect(Rules.current_prompt(after_gap) == "", "expired prompt is not shown by the next step")
    var next_round: Dictionary = Rules.add_step(Rules.add_step(after_gap, 16.0)["state"], 18.0)["state"]
    expect(int(next_round["prompts_shown"]) == 2, "a new prompt appears after five more clean steps")
    expect(int(_run(9, "normal", _repeat(2.0, 39), 40)["prompts_shown"]) >= 6, "a 40-step walk shows several prompts")
    var lengths_ok: bool = true
    for line in Rules.PROMPTS:
        lengths_ok = lengths_ok and str(line).length() > 0 and str(line).length() <= 60
    expect(lengths_ok, "every prompt is non-empty and short")


func _check_timestamps() -> void:
    var walk: Dictionary = _run(3, "normal", _repeat(2.0, 2), 10)
    var before: String = _dump(walk)
    var equal: Dictionary = Rules.add_step(walk, 4.0)
    expect(not equal["ok"] and _dump(equal["state"]) == before, "equal timestamp is refused without mutation")
    var earlier: Dictionary = Rules.add_step(walk, 1.0)
    expect(not earlier["ok"] and _dump(earlier["state"]) == before, "earlier timestamp is refused without mutation")
    var negative: Dictionary = Rules.add_step(Rules.new_walk(3, "normal"), -1.0)
    expect(not negative["ok"], "negative timestamp is refused")
    var nan_result: Dictionary = Rules.add_step(walk, NAN)
    expect(not nan_result["ok"] and _dump(nan_result["state"]) == before, "NaN timestamp is refused without mutation")
    expect(not equal["clean"] and str(equal["reason"]) != "", "refused step reports a reason")
    var short: Dictionary = _run(3, "normal", _repeat(2.0, 2), 3)
    expect(Rules.is_done(short), "three-step walk is done")
    var late: Dictionary = Rules.add_step(short, 10.0)
    expect(not late["ok"] and _dump(late["state"]) == _dump(short), "no steps accepted after the walk ends")
    expect(Rules.new_walk(1, "fast")["pace"] == "normal", "unknown pace falls back to normal")
    expect(Rules.new_walk(1, "normal", 0)["target"] == 1, "target below minimum is clamped")
    expect(Rules.new_walk(1, "normal", 9999)["target"] == 200, "target above maximum is clamped")
    var fresh: Dictionary = Rules.new_walk(5, "normal")
    expect(Rules.current_prompt(fresh) == "" and Rules.strokes(fresh).is_empty() and not Rules.is_done(fresh),
        "a new walk has no prompt, no strokes and is not done")


func _check_app_switch() -> void:
    var walking: Dictionary = _run(4, "normal", _repeat(2.0, 4))
    var switched: Dictionary = Rules.app_switched(walking, 9.0)
    expect(Rules.smudge_count(switched) == 1, "leaving the app smudges the painting")
    expect(int(switched["steps"]) == int(walking["steps"]), "leaving the app is not a step")
    var before: String = _dump(walking)
    expect(_dump(Rules.app_switched(walking, 8.0)) == before, "app switch with a stale time changes nothing")
    var resumed: Dictionary = Rules.add_step(switched, 9.1)
    expect(resumed["ok"] and resumed["outcome"] == "clean", "the first step after returning starts a fresh cadence")
    var finished: Dictionary = _run(4, "normal", _repeat(2.0, 2), 3)
    expect(_dump(Rules.app_switched(finished, 99.0)) == _dump(finished), "app switch after the walk ends changes nothing")


func _check_replay_and_determinism() -> void:
    var live: Dictionary = Rules.new_walk(9, "slow", 100)
    for t in [0.0, 2.5, 5.0]:
        live = Rules.add_step(live, t)["state"]
    live = Rules.app_switched(live, 6.0)
    live = Rules.add_step(live, 8.5)["state"]
    var replayed: Dictionary = Rules.replay(9, "slow", 100, live["events"])
    expect(_dump(replayed) == _dump(live), "replaying the event log rebuilds the same walk")
    expect(Rules.replay(1, "normal", 40, [{"k": "s", "t": 2.0}, {"k": "s", "t": 1.0}]).is_empty(),
        "replay rejects non-increasing timestamps")
    expect(Rules.replay(1, "normal", 40, [{"k": "x", "t": 1.0}]).is_empty(), "replay rejects unknown event kinds")
    var first: String = _dump(_run(7, "normal", _repeat(2.0, 9) + [0.5] + _repeat(0.6, 5)))
    var second: String = _dump(_run(7, "normal", _repeat(2.0, 9) + [0.5] + _repeat(0.6, 5)))
    expect(first == second, "same seed and script give the same walk")
    expect(_dump(_run(8, "normal", _repeat(2.0, 9))) != _dump(_run(9, "normal", _repeat(2.0, 9))),
        "different seeds give different walks")


func _check_painting() -> void:
    expect(_dump(Painting.landscape(3)) == _dump(Painting.landscape(3)), "landscape is identical for the same seed")
    expect(_dump(Painting.landscape(3)) != _dump(Painting.landscape(4)), "landscape differs between seeds")
    expect(_dump(Painting.stroke_at(5, 10, 40)) == _dump(Painting.stroke_at(5, 10, 40)), "brush mark is repeatable")
    expect(_dump(Painting.stroke_at(5, 10, 40)) != _dump(Painting.stroke_at(5, 11, 40)), "brush marks differ by step")
    expect(_dump(Painting.smudge_at(5, 10, 40)) == _dump(Painting.smudge_at(5, 10, 40)), "smudge mark is repeatable")
    var inside: bool = true
    var busy: Dictionary = _run(42, "normal", _repeat(0.6, 39), 40)
    for stroke in Rules.strokes(busy):
        inside = inside and stroke["x"] >= 0.0 and stroke["x"] <= 1.0 and stroke["y"] >= 0.0 and stroke["y"] <= 1.0
    for mark in Rules.smudges(busy):
        inside = inside and mark["x"] >= 0.0 and mark["x"] <= 1.0 and mark["y"] >= 0.0 and mark["y"] <= 1.0
    expect(inside, "every brush and smudge mark lies on the board")
    expect(Rules.strokes(busy).size() == 40 and Rules.smudges(busy).size() == 39,
        "stroke and smudge lists match the accepted steps")
    expect(Rules.strokes(_run(42, "normal", _repeat(2.0, 39), 40)).size() == 40,
        "every accepted step adds exactly one stroke")
