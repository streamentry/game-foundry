extends SceneTree
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
var count: int = 0
var errors: int = 0

func expect(ok: bool, note: String) -> void:
    count += 1
    if not ok:
        errors += 1
        push_error("FAIL: " + note)

func _initialize() -> void:
    var fingerprints: Dictionary = {}
    for index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(index)
        expect(Rules.valid_level(board), "board %d island lines of sight" % index)
        expect(Rules.count_solutions(board, 2) == 1, "board %d unique connected bridge weights" % index)
        var reference: Array = Factory.reference_bridges(index)
        expect(Rules.complete(board, reference), "board %d reference bridges satisfy every island" % index)
        var altered: Array = reference.duplicate()
        var used: int = reference.find_custom(func(value): return int(value) > 0)
        altered[used] = 0
        expect(not Rules.complete(board, altered), "board %d cannot drop a needed bridge" % index)
        var key: String = str(board["nodes"]) + str(board["clues"])
        expect(not fingerprints.has(key), "board %d original arrangement" % index)
        fingerprints[key] = true
    var board: Dictionary = Factory.make(0)
    expect(Rules.find_edge(board, 0, 1) >= 0, "aligned nearest islands connect")
    expect(Rules.find_edge(board, 0, 4) == -1, "distant off-axis islands cannot connect")
    var damaged: Array = Rules.blank(board)
    damaged[0] = 3
    expect(not Rules.valid_entries(board, damaged), "three bridges disallowed")
    expect(not Rules.complete(board, Rules.blank(board)), "empty bridge map never wins")
    var hint_solves: int = 0
    for index in range(Factory.COUNT):
        var hint_level: Dictionary = Factory.make(index)
        var hint_ref: Array = Factory.reference_bridges(index)
        var hint_rng := RandomNumberGenerator.new()
        hint_rng.seed = 1603 + index
        var samples: Array = [Rules.blank(hint_level)]
        for trial in range(40):
            var sample: Array = []
            for e in range(hint_ref.size()):
                sample.append(hint_rng.randi_range(0, int(hint_ref[e])))
            samples.append(sample)
        for sample in samples:
            var sample_copy: Array = sample.duplicate()
            var hint_result: Dictionary = Rules.hint(hint_level, sample)
            expect(sample == sample_copy, "board %d hint leaves state unchanged" % index)
            if int(hint_result["edge"]) >= 0:
                var hinted: int = int(hint_result["edge"])
                expect(int(hint_ref[hinted]) >= int(hint_result["need"]), "board %d hint bound holds" % index)
                expect(int(hint_result["need"]) > int(sample[hinted]), "board %d hint asks for something new" % index)
        expect(int(Rules.hint(hint_level, hint_ref)["edge"]) == -1, "board %d solved harbor gets no hint" % index)
        var walk: Array = Rules.blank(hint_level)
        for step in range(50):
            var step_hint: Dictionary = Rules.hint(hint_level, walk)
            if int(step_hint["edge"]) < 0:
                break
            walk[int(step_hint["edge"])] = int(step_hint["need"])
        if Rules.complete(hint_level, walk):
            hint_solves += 1
    var over_level: Dictionary = {"nodes": [[0, 0], [0, 1]], "clues": [1, 1], "edges": [[0, 1]]}
    var over_hint: Dictionary = Rules.hint(over_level, [2])
    expect(int(over_hint["edge"]) == -1 and str(over_hint["text"]).begins_with("First fix"),
        "over-full island gets no hint")
    for index in range(Factory.COUNT):
        var state_level: Dictionary = Factory.make(index)
        var state_blank: Array = Rules.blank(state_level)
        var blank_states: Array = Rules.island_states(state_level, state_blank)
        expect(blank_states.count("open") == state_level["nodes"].size(),
            "board %d blank islands are all open" % index)
        var state_ref: Array = Factory.reference_bridges(index)
        var ref_copy: Array = state_ref.duplicate()
        var ref_states: Array = Rules.island_states(state_level, state_ref)
        expect(ref_states.count("done") == state_level["nodes"].size(),
            "board %d reference islands are all done" % index)
        expect(state_ref == ref_copy, "board %d island states leave entries unchanged" % index)
        var bumped: Array = state_ref.duplicate()
        var bump_edge: int = bumped.find_custom(func(value): return int(value) < 2)
        if bump_edge < 0:
            # Every reference bridge is already double; overfill the first one.
            bump_edge = 0
        if bumped.size() > 0:
            bumped[bump_edge] = int(bumped[bump_edge]) + 1
            var bumped_copy: Array = bumped.duplicate()
            var over_states: Array = Rules.island_states(state_level, bumped)
            var bump_pair: Array = state_level["edges"][bump_edge]
            expect(over_states[int(bump_pair[0])] == "over" and over_states[int(bump_pair[1])] == "over",
                "board %d overfilled bridge marks both ends over" % index)
            expect(bumped == bumped_copy, "board %d island states do not mutate entries" % index)
    print("hint-only solves: %d of %d" % [hint_solves, Factory.COUNT])
    print("Bridge Isles rules: %d checks, %d failures" % [count, errors])
    quit(0 if errors == 0 else 1)
