extends RefCounted
## Vendored from shared/foundry-kit — foundry-kit v1 (2026-12-19). Edit there, then run tools/sync_foundry_kit.py.
## On-device earned notification nudge scheduler (AGENTS.md 2026-12-14).
## Enforces:
##  - Explicit post-win opt-in consent (never asked at launch)
##  - Earned real game-state triggers only
##  - Frequency caps: max 1/day, max 3/rolling 7 days
##  - Quiet hours (default 21:00-09:00)
##  - Auto-pause after 2 consecutive ignored nudges until next app open
##  - Never fires during an active session
##  - Hand-written bank >= 20 varied lines per type with 30-day non-repeat rotation
##  - Banned-phrase / anti-AI-slop / anti-guilt enforcement

const MAX_PER_DAY := 1
const MAX_PER_WEEK := 3
const MAX_IGNORED_STREAK := 2
const MIN_BANK_LINES := 20
const NO_REPEAT_DAYS := 30

const BANNED_SUBSTRINGS := [
	"ready to level up",
	"we miss you",
	"your brain needs you",
	"don't forget your brain",
	"brain training",
	"lose your streak",
	"streak is in danger",
	"keep your streak",
	"hurry",
	"last chance",
	"limited time",
	"running out",
	"senior",
	"elderly",
]

const BANNED_EMOJI := ["🚀", "✨", "🔥", "🎉", "😱", "💯"]

var consented := false
var consent_asked := false
var in_session := false
var quiet_start_hour := 21
var quiet_end_hour := 9
var preferred_hour := 19
var ignored_streak := 0
var enabled_types: Dictionary = {}
var sent_days: Array[int] = []
var line_last_day: Dictionary = {}
var _dispatcher: Callable = Callable()


func _init(dispatcher: Callable = Callable()) -> void:
	_dispatcher = dispatcher


func can_request_consent(completed_rounds: int) -> bool:
	return completed_rounds >= 1 and not consent_asked and not consented


func set_consent(allowed: bool) -> void:
	consent_asked = true
	consented = allowed


func set_type_enabled(nudge_type: String, enabled: bool) -> void:
	enabled_types[nudge_type] = enabled


func is_type_enabled(nudge_type: String) -> bool:
	return bool(enabled_types.get(nudge_type, true))


func set_in_session(active: bool) -> void:
	in_session = active
	if active:
		ignored_streak = 0


func record_ignored() -> void:
	ignored_streak += 1


func record_app_open() -> void:
	ignored_streak = 0


func adjust_for_quiet_hours(hour: int) -> int:
	var h := posmod(hour, 24)
	if is_quiet_hour(h):
		return quiet_end_hour
	return h


func is_quiet_hour(hour: int) -> bool:
	var h := posmod(hour, 24)
	if quiet_start_hour > quiet_end_hour:
		return h >= quiet_start_hour or h < quiet_end_hour
	return h >= quiet_start_hour and h < quiet_end_hour


static func validate_line(line: String) -> Array[String]:
	var errs: Array[String] = []
	var trimmed := line.strip_edges()
	if trimmed.is_empty():
		errs.append("empty line")
		return errs
	var lower := trimmed.to_lower()
	for phrase in BANNED_SUBSTRINGS:
		if lower.find(phrase) != -1:
			errs.append("banned phrase: " + phrase)
	for em in BANNED_EMOJI:
		if trimmed.find(em) != -1:
			errs.append("banned emoji: " + em)
	return errs


static func validate_bank(bank: Array) -> Array[String]:
	var errs: Array[String] = []
	if bank.size() < MIN_BANK_LINES:
		errs.append("bank has %d lines; minimum is %d" % [bank.size(), MIN_BANK_LINES])
	var seen: Dictionary = {}
	for i in range(bank.size()):
		var raw := str(bank[i])
		for e in validate_line(raw):
			errs.append("line[%d]: %s" % [i, e])
		var key := raw.strip_edges().to_lower()
		if seen.has(key):
			errs.append("line[%d]: duplicate line" % i)
		seen[key] = true
	return errs


func _count_on_day(day: int) -> int:
	var n := 0
	for d in sent_days:
		if d == day:
			n += 1
	return n


func _count_in_rolling_week(day: int) -> int:
	var n := 0
	for d in sent_days:
		if d <= day and day - d < 7:
			n += 1
	return n


func _pick_line(nudge_type: String, bank: Array, day: int) -> String:
	for i in range(bank.size()):
		var key := "%s:%d" % [nudge_type, i]
		var last_day: int = int(line_last_day.get(key, -999999))
		if day - last_day >= NO_REPEAT_DAYS:
			line_last_day[key] = day
			return str(bank[i])
	return ""


## Attempt to schedule one earned-state nudge. Returns a Dictionary with
## {"scheduled": bool, "reason": String, "hour": int, "text": String}.
func try_schedule(
	nudge_type: String,
	earned_context: String,
	bank: Array,
	day: int,
	target_hour: int = -1
) -> Dictionary:
	if not consented:
		return {"scheduled": false, "reason": "no_consent", "hour": -1, "text": ""}
	if in_session:
		return {"scheduled": false, "reason": "in_session", "hour": -1, "text": ""}
	if not is_type_enabled(nudge_type):
		return {"scheduled": false, "reason": "type_disabled", "hour": -1, "text": ""}
	if earned_context.strip_edges().is_empty():
		return {"scheduled": false, "reason": "not_earned", "hour": -1, "text": ""}
	if ignored_streak >= MAX_IGNORED_STREAK:
		return {"scheduled": false, "reason": "paused_after_ignores", "hour": -1, "text": ""}
	if _count_on_day(day) >= MAX_PER_DAY:
		return {"scheduled": false, "reason": "daily_cap", "hour": -1, "text": ""}
	if _count_in_rolling_week(day) >= MAX_PER_WEEK:
		return {"scheduled": false, "reason": "weekly_cap", "hour": -1, "text": ""}
	if not validate_bank(bank).is_empty():
		return {"scheduled": false, "reason": "invalid_bank", "hour": -1, "text": ""}
	var template := _pick_line(nudge_type, bank, day)
	if template.is_empty():
		return {"scheduled": false, "reason": "rotation_exhausted", "hour": -1, "text": ""}
	var rendered := template.replace("{context}", earned_context.strip_edges())
	if not validate_line(rendered).is_empty():
		return {"scheduled": false, "reason": "invalid_rendered_copy", "hour": -1, "text": ""}
	var scheduled_hour := adjust_for_quiet_hours(preferred_hour if target_hour < 0 else target_hour)
	sent_days.append(day)
	_dispatch_native(nudge_type, rendered, day, scheduled_hour)
	return {"scheduled": true, "reason": "ok", "hour": scheduled_hour, "text": rendered}


func _dispatch_native(nudge_type: String, body: String, day: int, hour: int) -> void:
	if _dispatcher.is_valid():
		_dispatcher.call(nudge_type, body, day, hour)
		return
	if Engine.has_singleton("LocalNotifications"):
		var plugin: Object = Engine.get_singleton("LocalNotifications")
		if plugin.has_method("schedule"):
			plugin.call("schedule", nudge_type, body, day, hour)
