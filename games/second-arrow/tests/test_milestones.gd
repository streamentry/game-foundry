extends SceneTree
## Milestone checks for The Second Arrow, using the shared milestones.gd template.
## Records one solved stage per key, awards badges at 10, 25, 50 and every stage
## (60), and persists across a reload. The test resets the saved file and the
## template's in-memory cache at the start and the end, so it leaves no residue.

const Milestones = preload("res://scripts/milestones.gd")
const Stages = preload("res://scripts/stages.gd")

const TOTAL: int = Stages.STAGE_COUNT
const FIRST_BADGE_AT: int = 10
const QUARTER_AT: int = 25
const HALF_AT: int = 50

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


## Forgets every saved and cached milestone, so each run starts from zero.
func _reset() -> void:
	if FileAccess.file_exists(Milestones.PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Milestones.PATH))
	Milestones._loaded = false
	Milestones._solved = {}


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_reset()
	_check_record_is_idempotent()
	_reset()
	_check_badge_lines()
	_reset()
	_check_persistence()
	_reset()
	print("Milestones: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


## Recording the same stage twice counts once and returns no new line.
func _check_record_is_idempotent() -> void:
	expect(Milestones.solved_count() == 0, "a fresh milestone store has no solved boards")
	var first: String = Milestones.record("1", TOTAL)
	expect(first == "", "the first solve of stage 1 earns no badge")
	expect(Milestones.record("1", TOTAL) == "", "a second record of stage 1 returns no line")
	expect(Milestones.solved_count() == 1, "recording stage 1 twice counts it once (have %d)" % Milestones.solved_count())


## Badge lines at 10, 25, 50 and the final stage; the goal line names the next one.
func _check_badge_lines() -> void:
	var at_ten: String = ""
	var at_quarter: String = ""
	var at_half: String = ""
	var at_total: String = ""
	for stage in range(1, TOTAL + 1):
		var line: String = Milestones.record(str(stage), TOTAL)
		if stage == FIRST_BADGE_AT:
			at_ten = line
		elif stage == QUARTER_AT:
			at_quarter = line
		elif stage == HALF_AT:
			at_half = line
		elif stage == TOTAL:
			at_total = line
		elif stage != 1:
			expect(line == "", "stage %d (no milestone) returns no line" % stage)
	expect(at_ten.find("First Ten") >= 0, "the 10th solve names the First Ten badge: %s" % at_ten)
	expect(at_quarter.find("Quarter Hundred") >= 0, "the 25th solve names the Quarter Hundred badge: %s" % at_quarter)
	expect(at_half.find("Half Hundred") >= 0, "the 50th solve names the Half Hundred badge: %s" % at_half)
	expect(at_total.find("Every Board") >= 0, "the last stage names the Every Board badge: %s" % at_total)
	expect(Milestones.solved_count() == TOTAL, "all %d stages are counted (have %d)" % [TOTAL, Milestones.solved_count()])
	expect(Milestones.badges_text(TOTAL).find("Every Board") >= 0, "badges_text lists Every Board at the total")
	expect(Milestones.next_text(TOTAL) == "", "no next goal once every stage is solved")


## Persistence: a reload from the saved file keeps the same count and badges.
func _check_persistence() -> void:
	for stage in range(1, FIRST_BADGE_AT + 1):
		Milestones.record(str(stage), TOTAL)
	var before: String = Milestones.badges_text(TOTAL)
	expect(before == "Badges: First Ten", "after ten solves the badge line is 'Badges: First Ten' (got '%s')" % before)
	Milestones._loaded = false
	Milestones._solved = {}
	expect(Milestones.solved_count() == FIRST_BADGE_AT, "a reload reads the ten saved solves (have %d)" % Milestones.solved_count())
	expect(Milestones.badges_text(TOTAL) == before, "the badge line survives a reload")
	expect(Milestones.next_text(TOTAL) == "15 more boards to the Quarter Hundred badge.",
		"the goal line after ten solves names the next badge (got '%s')" % Milestones.next_text(TOTAL))
