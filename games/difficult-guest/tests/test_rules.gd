extends SceneTree
## Rules checks for The Difficult Guest: dialogue graph integrity, listening versus reactive outcomes, night flow.

const Data = preload("res://scripts/guests.gd")
const Rules = preload("res://scripts/guest_rules.gd")
const MAX_PLAY_STEPS: int = 20

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + what)


func _initialize() -> void:
    _check_data()
    _check_graph()
    _check_paths()
    _check_choices()
    _check_tea_and_flow()
    _check_night()
    _check_typing()
    print("Difficult Guest rules: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)


func _first_of_kind(options: Array, kind: String) -> String:
    for raw in options:
        var option: Dictionary = raw
        if String(option["kind"]) == kind:
            return String(option["id"])
    return ""


func _play_listen(state: Dictionary) -> Dictionary:
    var current: Dictionary = state
    for _step in range(MAX_PLAY_STEPS):
        if String(current["phase"]) == "done":
            break
        current = Rules.choose(current, _first_of_kind(Rules.options(current), "listen"))["state"]
    return current


func _collect(state: Dictionary, kinds: Array, found: Dictionary) -> void:
    if String(state["phase"]) == "done":
        found[String(state["outcome"])] = true
        return
    for raw in Rules.options(state):
        var option: Dictionary = raw
        if kinds.has(option["kind"]):
            var result: Dictionary = Rules.choose(state, String(option["id"]))
            _collect(result["state"], kinds, found)


func _check_data() -> void:
    expect(Data.IDS.size() == 5, "five guests in the night")
    expect(Data.GUESTS.size() == 5, "guest table matches the id list")
    var groups: Dictionary = {}
    for guest_id in Data.IDS:
        var guest: Dictionary = Data.GUESTS[guest_id]
        groups[String(guest["group"])] = int(groups.get(String(guest["group"]), 0)) + 1
        expect(not String(guest["name"]).strip_edges().is_empty(), "%s has a name" % guest_id)
        expect(not String(guest["role"]).strip_edges().is_empty(), "%s has a role" % guest_id)
        expect(Dictionary(guest["nodes"]).has("open"), "%s has an opening node" % guest_id)
        expect(int(guest["threshold"]) > int(guest["start"]), "%s must be moved to open up" % guest_id)
    expect(groups.get("friend", 0) == 1 and groups.get("stranger", 0) == 2 and groups.get("regular", 0) == 2,
        "groups are one friend, two strangers, two regulars")
    expect(Data.TEA_NOTES.size() >= 2, "tea has more than one note")
    for note in Data.TEA_NOTES:
        expect(not String(note).strip_edges().is_empty(), "tea note is not empty")


func _check_graph() -> void:
    var endings: Array = ["reveal", "storm", "leave"]
    for guest_id in Data.IDS:
        var nodes: Dictionary = Data.GUESTS[guest_id]["nodes"]
        for ending_id in endings:
            expect(nodes.has(ending_id), "%s has %s ending" % [guest_id, ending_id])
        for node_id in nodes:
            var node: Dictionary = nodes[node_id]
            var says: String = String(node.get("says", ""))
            expect(not says.strip_edges().is_empty(), "%s/%s has text" % [guest_id, node_id])
            if node.has("ending"):
                expect(["revealed", "stormed", "left"].has(node["ending"]), "%s/%s ending is known" % [guest_id, node_id])
                expect(not String(node.get("ledger", "")).strip_edges().is_empty(), "%s/%s has a ledger line" % [guest_id, node_id])
                continue
            var options: Array = node.get("options", [])
            expect(not options.is_empty(), "%s/%s is not a dead end" % [guest_id, node_id])
            var seen: Dictionary = {}
            var listens: int = 0
            var reacts: int = 0
            for raw in options:
                var option: Dictionary = raw
                var option_id: String = String(option["id"])
                expect(not option_id.is_empty() and not seen.has(option_id), "%s/%s option id is unique" % [guest_id, node_id])
                seen[option_id] = true
                expect(not String(option["text"]).strip_edges().is_empty(), "%s/%s option text is not empty" % [guest_id, node_id])
                expect(nodes.has(String(option["next"])) and not endings.has(String(option["next"])),
                    "%s/%s option %s resolves to a conversation node" % [guest_id, node_id, option_id])
                if String(option["kind"]) == "listen":
                    listens += 1
                    expect(int(option["shift"]) > 0, "%s/%s listening raises openness" % [guest_id, node_id])
                elif String(option["kind"]) == "react":
                    reacts += 1
                    expect(int(option["shift"]) < 0, "%s/%s reactive reply lowers openness" % [guest_id, node_id])
                else:
                    expect(false, "%s/%s option kind is known" % [guest_id, node_id])
            expect(listens >= 1 and reacts >= 1, "%s/%s offers both listening and reactive replies" % [guest_id, node_id])


func _check_paths() -> void:
    for guest_id in Data.IDS:
        var listened: Dictionary = {}
        _collect(Rules.solo_state(guest_id), ["listen"], listened)
        expect(listened.has("revealed"), "%s has a reveal reachable by listening alone" % guest_id)
        var reacted: Dictionary = {}
        _collect(Rules.solo_state(guest_id), ["react"], reacted)
        expect(not reacted.has("revealed"), "%s never reveals to reactive replies" % guest_id)
        expect(reacted.has("stormed"), "%s can storm off after reactive replies" % guest_id)
        var everything: Dictionary = {}
        _collect(Rules.solo_state(guest_id), ["listen", "react"], everything)
        expect(everything.has("left"), "%s can be left when the visit runs out of beats" % guest_id)
        var greedy: Dictionary = _play_listen(Rules.solo_state(guest_id))
        expect(String(greedy["outcome"]) == "revealed", "%s reveals to a first-listen playthrough" % guest_id)
        expect(int(greedy["beats"]) <= Rules.MAX_BEATS, "%s reveal fits the beat limit" % guest_id)


func _check_choices() -> void:
    var state: Dictionary = Rules.solo_state("tomas")
    var before: Dictionary = state.duplicate(true)
    var bad: Dictionary = Rules.choose(state, "nope")
    expect(not bool(bad["ok"]), "unknown option id is rejected")
    expect(state == before, "rejected option leaves state untouched")
    var opts: Array = Rules.options(state)
    expect(opts.size() == 4, "each beat offers four replies")
    var first: Dictionary = opts[0]
    expect(first.has("id") and first.has("text") and first.has("kind"), "options carry id, text and kind")
    var listen_id: String = _first_of_kind(opts, "listen")
    var listened: Dictionary = Rules.choose(state, listen_id)
    expect(bool(listened["ok"]), "listening reply is accepted")
    var after: Dictionary = listened["state"]
    expect(state == before, "choose does not mutate the input state")
    expect(int(after["openness"]) > int(before["openness"]), "listening raises openness")
    expect(int(after["beats"]) == 1, "one beat is recorded")
    expect(String(after["node"]) != String(before["node"]), "a reply moves the conversation")
    var react_id: String = _first_of_kind(opts, "react")
    var reacted: Dictionary = Rules.choose(state, react_id)["state"]
    expect(int(reacted["openness"]) < int(before["openness"]), "reactive reply lowers openness")
    var done: Dictionary = Rules.choose(Rules.solo_state("harlan"), "r2")["state"]
    expect(String(done["phase"]) == "done" and String(done["outcome"]) == "stormed", "a sharp put-down can end the visit")
    expect(Rules.options(done).is_empty(), "a finished visit offers no replies")
    var done_before: Dictionary = done.duplicate(true)
    expect(Rules.choose(done, "l1")["ok"] == false and done == done_before, "replies rejected after a visit ends")


func _check_tea_and_flow() -> void:
    var base: Dictionary = Rules.solo_state("harlan")
    var poured: Dictionary = Rules.pour_tea(base)
    expect(bool(poured["ok"]), "tea can be poured at any beat")
    var s: Dictionary = poured["state"]
    expect(int(s["openness"]) == int(base["openness"]) and int(s["beats"]) == 0, "tea does not change openness or use a beat")
    expect(int(s["calm"]) == 1, "tea stores one calm beat")
    expect(not String(s["note"]).strip_edges().is_empty(), "tea gives a line of text")
    var twice: Dictionary = Rules.pour_tea(s)["state"]
    expect(int(twice["calm"]) == 1, "calm beats do not stack")
    var react_id: String = _first_of_kind(Rules.options(s), "react")
    var softened: Dictionary = Rules.choose(s, react_id)["state"]
    expect(int(softened["openness"]) == int(s["openness"]), "a calm beat absorbs the next reactive penalty")
    expect(int(softened["calm"]) == 0, "the calm beat is spent")
    var finished: Dictionary = Rules.choose(base, "r2")["state"]
    var finished_before: Dictionary = finished.duplicate(true)
    expect(not bool(Rules.pour_tea(finished)["ok"]) and finished == finished_before, "tea is refused after a visit ends")
    expect(not bool(Rules.next_guest(base)["ok"]) and Rules.next_guest(base)["state"] == base, "next guest is refused mid-visit")
    var night: Dictionary = Rules.new_night(42)
    var visited: Dictionary = _play_listen(night)
    var next_state: Dictionary = Rules.next_guest(visited)["state"]
    var second: String = String(night["order"][1])
    expect(Rules.current_guest(next_state) == second, "next guest starts after a finished visit")
    expect(int(next_state["openness"]) == int(Data.GUESTS[second]["start"]), "next guest starts at their own openness")
    expect(String(next_state["phase"]) == "talking" and int(next_state["beats"]) == 0, "next visit starts fresh")


func _check_night() -> void:
    var night_a: Dictionary = Rules.new_night(42)
    var night_b: Dictionary = Rules.new_night(42)
    expect(night_a["order"] == night_b["order"], "same seed gives the same guest order")
    expect(Rules.current_guest(night_a) == "tomas", "the friend opens the night")
    var seen: Dictionary = {}
    for guest_id in night_a["order"]:
        seen[guest_id] = true
    expect(seen.size() == 5, "every guest appears exactly once")
    var orders: Dictionary = {}
    for seed_value in range(1, 21):
        orders[str(Rules.new_night(seed_value)["order"])] = true
    expect(orders.size() > 1, "different seeds shuffle the strangers and regulars")
    var order: Array = night_a["order"]
    expect(Data.GUESTS[order[1]]["group"] == "stranger" and Data.GUESTS[order[2]]["group"] == "stranger"
        and Data.GUESTS[order[3]]["group"] == "regular" and Data.GUESTS[order[4]]["group"] == "regular",
        "the night runs friend, then strangers, then regulars")
    var state: Dictionary = night_a
    var played: int = 0
    while not Rules.is_night_over(state) and played < 10:
        state = _play_listen(state)
        expect(String(state["phase"]) == "done", "a guest visit ends")
        state = Rules.next_guest(state)["state"]
        played += 1
    expect(played == 5 and Rules.is_night_over(state), "the night ends after five guests")
    expect(Rules.options(state).is_empty(), "no replies after the night")
    expect(state["ledger"].size() == 5, "the ledger records every guest")
    var revealed_count: int = 0
    for entry in state["ledger"]:
        if String(entry["outcome"]) == "revealed":
            revealed_count += 1
    expect(revealed_count == 5, "listening all night reveals all five guests")
    expect(Rules.is_revealed(state, "tomas") and Rules.is_revealed(state, "bea"), "reveals are recorded per guest")
    var next_night: Dictionary = Rules.new_night(43, state["revealed"])
    expect(Rules.is_revealed(next_night, "dev"), "reveals persist into the next night")
    var stormed: Dictionary = Rules.choose(Rules.solo_state("harlan"), "r2")["state"]
    expect(not Rules.is_revealed(stormed, "harlan"), "a storm is not recorded as a reveal")


func _check_typing() -> void:
    var s: Dictionary = Rules.solo_state("tomas")
    expect(Rules.visible_text(s).is_empty(), "nothing shows before typing starts")
    var normal: Dictionary = Rules.step(s, 0.5, "normal")
    expect(float(normal["typed"]) > 0.0, "typing advances over time")
    var slow: Dictionary = Rules.step(s, 0.5, "slow")
    expect(float(slow["typed"]) < float(normal["typed"]), "slow pace types fewer characters")
    expect(Rules.step(s, -1.0, "normal") == s, "negative time changes nothing")
    var running: Dictionary = s
    for _i in range(500):
        running = Rules.step(running, 0.25, "normal")
    expect(float(running["typed"]) == float(Rules.says(s).length()), "typing stops at the end of the line")
    expect(Rules.visible_text(Rules.skip_typing(s)) == Rules.says(s), "skip shows the whole line")
    var partial: String = Rules.visible_text(normal)
    expect(Rules.says(s).begins_with(partial), "visible text is a prefix of the line")
