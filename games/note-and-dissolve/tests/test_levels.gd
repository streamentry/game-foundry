extends SceneTree
## Content checks for the 50 generated sessions: ramp shape, the Slow-is-gentler rule,
## the twist on every session on Slow (asserted), Normal results (recorded), and the
## difficulty ramp by 10-session bucket for a deliberately imperfect noter.

const Rules = preload("res://scripts/note_rules.gd")
const Sessions = preload("res://scripts/sessions.gd")
const Catalog = preload("res://scripts/note_catalog.gd")
const Policies = preload("res://tests/policies.gd")
const Copy = preload("res://scripts/copy.gd")

const BUCKET: int = 10

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + what)


func _initialize() -> void:
    _check_shape()
    _check_gentle_slow()
    _check_twist_every_session_on_slow()
    _report_normal()
    _check_ramp()
    _check_names_and_chapters()
    print("Note & Dissolve levels: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)


func _check_shape() -> void:
    expect(Sessions.COUNT >= 50, "at least 50 sessions exist")
    var previous: Dictionary = Sessions.session(0)
    var seeds: Dictionary = {}
    for i in range(Sessions.COUNT):
        var p: Dictionary = Sessions.session(i)
        expect(int(p["index"]) == i, "session %d reports its index" % (i + 1))
        expect(not seeds.has(int(p["seed"])), "session %d has a unique seed" % (i + 1))
        seeds[int(p["seed"])] = true
        var labels: Array = p["labels"]
        expect(labels.size() >= 2 and labels.size() <= 5, "session %d has 2 to 5 labels" % (i + 1))
        expect(String(labels[0]) == Catalog.REMEMBERING, "session %d includes a neutral thought" % (i + 1))
        if i > 0:
            expect(int(p["waves"]) >= int(previous["waves"]), "session %d waves never shrink" % (i + 1))
            expect(int(p["total"]) >= int(previous["total"]), "session %d has at least as many thoughts" % (i + 1))
            expect(labels.size() >= (previous["labels"] as Array).size(), "session %d never loses a label" % (i + 1))
            expect(float(p["speed"]) >= float(previous["speed"]), "session %d drifts no slower" % (i + 1))
            var rate: float = float(p["burst"]) / float(p["gap"])
            var previous_rate: float = float(previous["burst"]) / float(previous["gap"])
            expect(rate >= previous_rate - 0.0001, "session %d brings thoughts no less often" % (i + 1))
            expect(float(p["ring"]) <= float(previous["ring"]), "session %d ring never grows" % (i + 1))
        previous = p
    expect(int(Sessions.session(0)["labels"].size()) == 2, "the first session starts with two labels")
    expect(int(Sessions.session(Sessions.COUNT - 1)["labels"].size()) == 5, "the last session uses all five labels")


## Slow is the gentler pace of the same session: slower drift, longer gaps, more dwell time.
func _check_gentle_slow() -> void:
    for i in range(Sessions.COUNT):
        var p: Dictionary = Sessions.session(i)
        var slow: Dictionary = Rules.new_session(p, Rules.PACE_SLOW)
        var normal: Dictionary = Rules.new_session(p, Rules.PACE_NORMAL)
        expect(float(slow["speed"]) <= float(normal["speed"]), "session %d: Slow never drifts faster than Normal" % (i + 1))
        expect(float(slow["gap"]) >= float(normal["gap"]), "session %d: Slow never arrives faster than Normal" % (i + 1))
        var dwell_slow: float = (float(p["ring"]) - Rules.CENTRE_RADIUS) / float(slow["speed"])
        var dwell_normal: float = (float(p["ring"]) - Rules.CENTRE_RADIUS) / float(normal["speed"])
        expect(dwell_slow >= dwell_normal, "session %d: Slow gives at least as long in the ring" % (i + 1))


func _check_twist_every_session_on_slow() -> void:
    var failed_clear: Array = []
    for i in range(Sessions.COUNT):
        var p: Dictionary = Sessions.session(i)
        var noted: Dictionary = Policies.summary(Policies.play(p, Rules.PACE_SLOW, Policies.NOTE))
        expect(bool(noted["clear"]) and int(noted["clutter"]) == 0, "session %d: noting clears on Slow" % (i + 1))
        for policy in Policies.TWIST_POLICIES:
            var result: Dictionary = Policies.summary(Policies.play(p, Rules.PACE_SLOW, policy))
            expect(not bool(result["clear"]), "session %d: %s does not clear on Slow" % [i + 1, policy])
            expect(int(result["clutter"]) > int(noted["clutter"]), "session %d: %s ends with more clutter" % [i + 1, policy])
            if bool(result["clear"]):
                failed_clear.append(i + 1)
    print("Twist on Slow: noting clears %d of %d sessions; grab, strike, grasp and idle clear none." % [Sessions.COUNT, Sessions.COUNT])


## Recorded, not asserted: how the same scripted players do on Normal.
func _report_normal() -> void:
    var counts: Dictionary = {}
    for policy in [Policies.NOTE, Policies.IMPERFECT] + Policies.TWIST_POLICIES:
        counts[policy] = 0
    for i in range(Sessions.COUNT):
        for policy in counts.keys():
            if bool(Policies.summary(Policies.play(Sessions.session(i), Rules.PACE_NORMAL, policy))["clear"]):
                counts[policy] = int(counts[policy]) + 1
    print("Normal pace, sessions cleared of %d: note %d, imperfect %d, grab %d, strike %d, grasp %d, idle %d" % [
        Sessions.COUNT, counts[Policies.NOTE], counts[Policies.IMPERFECT], counts[Policies.GRAB],
        counts[Policies.STRIKE], counts[Policies.GRASP], counts[Policies.IDLE]])


## Difficulty ramp: an imperfect noter (one wrong label in six presses) on Slow, by bucket.
func _check_ramp() -> void:
    var rows: Array = []
    for start in range(0, Sessions.COUNT, BUCKET):
        var cleared: int = 0
        var clutter_total: int = 0
        var n: int = 0
        for i in range(start, mini(start + BUCKET, Sessions.COUNT)):
            var result: Dictionary = Policies.summary(Policies.play(Sessions.session(i), Rules.PACE_SLOW, Policies.IMPERFECT))
            n += 1
            clutter_total += int(result["clutter"])
            if bool(result["clear"]):
                cleared += 1
        rows.append({"from": start + 1, "to": start + n, "clear": float(cleared) / float(n), "clutter": float(clutter_total) / float(n)})
    print("Ramp (imperfect noter, 1 wrong label in 6, Slow):")
    for row in rows:
        print("  sessions %2d-%2d  clear rate %3d%%  average clutter %.2f" % [
            int(row["from"]), int(row["to"]), roundi(float(row["clear"]) * 100.0), float(row["clutter"])])
    var first: Dictionary = rows[0]
    var last: Dictionary = rows[rows.size() - 1]
    expect(float(last["clear"]) < float(first["clear"]), "the ramp lowers the clear rate from first to last bucket")
    expect(float(last["clutter"]) > float(first["clutter"]), "the ramp raises average clutter from first to last bucket")


## Session names and chapters: display text and grouping only.
func _check_names_and_chapters() -> void:
    expect(Sessions.NAMES.size() == 60, "there are 60 session names")
    var seen: Dictionary = {}
    for name in Sessions.NAMES:
        var text: String = String(name)
        expect(not seen.has(text), "session name '%s' is unique" % text)
        seen[text] = true
        expect(text.length() > 0 and text.length() <= 18, "session name '%s' is 1 to 18 characters" % text)
        for word in Copy.HIDDEN_RULE_WORDS:
            expect(text.to_lower().find(String(word).to_lower()) < 0,
                "session name '%s' does not hint at a hidden rule ('%s')" % [text, word])
    expect(Sessions.CHAPTERS.size() * Sessions.CHAPTER_SIZE == Sessions.COUNT, "chapters cover every session")
    expect(Sessions.chapter_of(0) == 0, "session 1 is in chapter 0")
    expect(Sessions.chapter_of(9) == 0, "session 10 is in chapter 0")
    expect(Sessions.chapter_of(10) == 1, "session 11 is in chapter 1")
    expect(Sessions.chapter_of(59) == 5, "session 60 is in chapter 5")
    expect(Sessions.chapters_complete(9) == 0, "nine clears complete no chapter")
    expect(Sessions.chapters_complete(10) == 1, "ten clears complete one chapter")
    expect(Sessions.chapters_complete(60) == 6, "all sixty clears complete six chapters")
    expect(Sessions.cleared_in_chapter(1, 15) == 5, "fifteen clears leave five cleared in chapter 1")
    expect(Sessions.cleared_in_chapter(0, 60) == 10, "a chapter never counts past its ten sessions")
    expect(Sessions.cleared_in_chapter(2, 5) == 0, "no clears in a chapter not yet reached")
