extends SceneTree
## Slowstep walk checks: lengths and seeds, the cadence twist on ten seeds at every
## length, Slow never stricter than Normal, prompt spacing, heavy walks and landscapes.

const Rules = preload("res://scripts/slowstep_rules.gd")
const Painting = preload("res://scripts/painting.gd")

const SEED_COUNT: int = 10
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


## Walks a seeded state: the first step at t = 0, then one step per gap.
func _walk(seed_value: int, pace: String, target: int, gaps: Array) -> Dictionary:
    var state: Dictionary = Rules.add_step(Rules.new_walk(seed_value, pace, target), 0.0)["state"]
    var t: float = 0.0
    for gap in gaps:
        t += float(gap)
        var result: Dictionary = Rules.add_step(state, t)
        if result["ok"]:
            state = result["state"]
    return state


## Steady, even steps inside the band: small alternating jitter, well under the erratic tolerance.
func _steady_gaps(count: int) -> Array:
    var gaps: Array = []
    for i in range(count):
        gaps.append(2.0 + (0.1 if i % 2 == 0 else -0.1))
    return gaps


## A slip at step 10 (a 0.5 s gap), then either hurrying on or settling back into the old rhythm.
func _slip_gaps(target: int, hurry: bool) -> Array:
    var gaps: Array = _steady_gaps(target - 1)
    gaps[8] = 0.5
    for i in range(9, target - 1):
        gaps[i] = 0.6 if hurry else 2.0
    return gaps


func _initialize() -> void:
    _check_lengths_and_seeds()
    _check_steady_and_rushed()
    _check_twist_every_seed_and_length()
    _check_slow_never_stricter()
    _check_prompts_never_overlap()
    _check_heavy_walks()
    _check_landscapes()
    print("Slowstep walks: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)


func _check_lengths_and_seeds() -> void:
    expect(Rules.target_for("short") == 20, "short walk is 20 steps")
    expect(Rules.target_for("medium") == 40, "medium walk is 40 steps")
    expect(Rules.target_for("long") == 80, "long walk is 80 steps")
    expect(Rules.target_for("unknown") == 40, "unknown length falls back to medium")
    expect(Rules.length_for_target(80) == "long" and Rules.length_for_target(7) == Rules.DEFAULT_LENGTH,
        "target maps back to a length name")
    var seeds: Dictionary = {}
    for n in range(1, 201):
        seeds[Rules.seed_for_walk(n)] = true
    expect(seeds.size() == 200, "walk numbers 1..200 each get a distinct seed")


func _check_steady_and_rushed() -> void:
    for n in range(1, SEED_COUNT + 1):
        for key in Rules.LENGTH_ORDER:
            var target: int = Rules.target_for(key)
            var seed_value: int = Rules.seed_for_walk(n)
            var steady: Dictionary = _walk(seed_value, "normal", target, _steady_gaps(target - 1))
            expect(Rules.smudge_count(steady) == 0, "walk %d %s: steady slow steps make 0 smudges" % [n, key])
            expect(Rules.clean_count(steady) == target, "walk %d %s: every steady step paints clean" % [n, key])
            var rushed: Dictionary = _walk(seed_value, "normal", target, _repeat(0.6, target - 1))
            expect(Rules.smudge_count(rushed) == target - 1 and Rules.is_heavy(rushed),
                "walk %d %s: rushed steps smudge every step after the first" % [n, key])


## The counter-intuitive rule, checked per seed and per length: after one slip,
## hurrying to catch up smudges more than settling straight back into rhythm.
func _check_twist_every_seed_and_length() -> void:
    for n in range(1, SEED_COUNT + 1):
        for key in Rules.LENGTH_ORDER:
            var target: int = Rules.target_for(key)
            var seed_value: int = Rules.seed_for_walk(n)
            for pace in Rules.PACES:
                var hurry: Dictionary = _walk(seed_value, pace, target, _slip_gaps(target, true))
                var settle: Dictionary = _walk(seed_value, pace, target, _slip_gaps(target, false))
                expect(Rules.smudge_count(settle) <= 2,
                    "walk %d %s %s: settling back after a slip smudges at most twice (%d)" % [n, key, pace, Rules.smudge_count(settle)])
                expect(Rules.smudge_count(hurry) > Rules.smudge_count(settle),
                    "walk %d %s %s: hurrying after a slip smudges more (%d > %d)" % [n, key, pace, Rules.smudge_count(hurry), Rules.smudge_count(settle)])
                expect(Rules.smudge_count(hurry) >= target / 3,
                    "walk %d %s %s: hurrying leaves many smudges (%d)" % [n, key, pace, Rules.smudge_count(hurry)])


func _check_slow_never_stricter() -> void:
    var traces: Array = [
        _steady_gaps(60),
        _repeat(0.6, 60),
        _repeat(4.0, 60),
        _repeat(2.8, 60),
        [1.3, 2.4, 1.3, 2.4, 1.3, 2.4],
        [1.2, 1.2, 2.5, 2.5, 3.6, 3.6, 3.7, 0.9],
    ]
    for seed_value in [3, 17, 42]:
        var random_trace: Array = []
        for i in range(60):
            random_trace.append(0.3 + 4.0 * Painting.unit(seed_value, i, 7))
        traces.append(random_trace)
    expect(traces.size() >= 6, "at least six interval traces are checked")
    for trace in traces:
        var previous: float = -1.0
        for gap in trace:
            var normal: String = Rules.classify("normal", float(gap), previous)
            var slow: String = Rules.classify("slow", float(gap), previous)
            expect(Rules.outcome_rank(slow) <= Rules.outcome_rank(normal),
                "Slow is never stricter than Normal for gap %.2f after %.2f (%s vs %s)" % [float(gap), previous, slow, normal])
            previous = float(gap)


func _check_prompts_never_overlap() -> void:
    var state: Dictionary = Rules.new_walk(Rules.seed_for_walk(5), "normal", 80)
    var t: float = 0.0
    state = Rules.add_step(state, t)["state"]
    var gaps: Array = _steady_gaps(40)
    gaps.append_array(_slip_gaps(41, true).slice(8))
    for gap in gaps:
        t += float(gap)
        var before_text: String = Rules.current_prompt(state)
        var before_until: float = float((state["prompt"] as Dictionary).get("until", -1.0))
        var shown_before: int = int(state["prompts_shown"])
        var result: Dictionary = Rules.add_step(state, t)
        if not result["ok"]:
            continue
        state = result["state"]
        var after_text: String = Rules.current_prompt(state)
        if not before_text.is_empty() and after_text != before_text and not after_text.is_empty():
            expect(before_until <= t, "a new prompt only replaces one that has already expired")
        expect(int(state["prompts_shown"]) - shown_before <= 1, "at most one prompt starts per step")
    expect(int(state["prompts_shown"]) >= 5, "a long walk shows several prompts")


func _check_heavy_walks() -> void:
    var steady: Dictionary = _walk(Rules.seed_for_walk(1), "normal", 40, _steady_gaps(39))
    expect(not Rules.is_heavy(steady), "a steady walk is not heavy")
    expect(Rules.hint_stage(0) == 0 and Rules.hint_stage(1) == 0, "no hint after fewer than two heavy walks")
    expect(Rules.hint_stage(2) == 1 and Rules.hint_stage(3) == 1, "first hint after two heavy walks")
    expect(Rules.hint_stage(4) == 2, "plainer hint after four heavy walks")


func _check_landscapes() -> void:
    var families: Dictionary = {}
    var previous: String = ""
    for n in range(1, 13):
        var seed_value: int = Rules.seed_for_walk(n)
        var scene: Dictionary = Painting.landscape(seed_value, 40)
        var first: String = var_to_str(scene)
        expect(first == var_to_str(Painting.landscape(seed_value, 40)), "painting %d is identical for the same seed and length" % n)
        expect(first != previous, "walk %d paints a different picture from walk %d" % [n, n - 1])
        previous = first
        families[scene["family"]] = true
        var pieces: Array = scene["pieces"]
        expect(pieces.size() == 40, "walk %d has one piece per step (%d)" % [n, pieces.size()])
        var every_piece_has_ink: bool = true
        for piece in pieces:
            every_piece_has_ink = every_piece_has_ink and (piece["kind"] == "mist" or (piece["line"] as Array).size() >= 2)
        expect(every_piece_has_ink, "walk %d: every piece has an ink line (mist is wash only)" % n)
    expect(families.size() >= 6, "at least six landscape families appear (%d)" % families.size())
    var kinds: Dictionary = {}
    for n in range(1, 13):
        for piece in Painting.landscape(Rules.seed_for_walk(n), 40)["pieces"]:
            kinds[piece["kind"]] = true
    expect(kinds.size() >= 5, "the pieces use at least five kinds of brush (%d)" % kinds.size())
    var short_walk: Array = Painting.landscape(Rules.seed_for_walk(2), 20)["pieces"]
    expect(short_walk.size() == 20, "a short walk paints 20 pieces")
    var blot: Dictionary = Painting.smudge_at(Rules.seed_for_walk(3), 7, 40)
    var anchor: Vector2 = Painting.landscape(Rules.seed_for_walk(3), 40)["pieces"][7]["anchor"]
    expect(is_equal_approx(float(blot["x"]), anchor.x) and is_equal_approx(float(blot["y"]), anchor.y),
        "a smudge blots the piece its step would have painted")
    expect(Painting.blot_points(blot).size() == 8, "a blot is an eight-point grey shape")
