extends RefCounted
## Which deals the game offers. Deals 1 to NUMBERED are the numbered ones; the rest, up to
## Unwinnable.CHECKED_TO, are kept for the daily deal. A deal with no winning line is skipped,
## so every deal the game offers can be won (proof: tools/build_deals.py, tests/test_deals.gd).

const Unwinnable = preload("res://scripts/unwinnable.gd")
const NUMBERED := 5000
const DAY_ZERO := [2026, 12, 1]
const KEEP_DAYS := 400  # days of cleared daily deals kept in the save

static var _daily: Array = []


static func winnable(n: int) -> bool:
	return n >= 1 and n <= Unwinnable.CHECKED_TO and not Unwinnable.DEALS.has(n)


## The numbered deal after n. After the last one the numbers start again at 1.
static func next_after(n: int) -> int:
	var k := n + 1 if n < NUMBERED else 1
	while not winnable(k):
		k = k + 1 if k < NUMBERED else 1
	return k


## The numbered deal before n, or the first one.
static func previous_before(n: int) -> int:
	var k := mini(n, NUMBERED + 1) - 1
	while k >= 1 and not winnable(k):
		k -= 1
	return k if k >= 1 else next_after(0)


# ── the daily deal ──────────────────────────────────────────────────────────
## Day number of a calendar date; DAY_ZERO is 0. Only the date counts, not the time or zone.
static func day_index(year: int, month: int, day: int) -> int:
	return _epoch_day(year, month, day) - _epoch_day(DAY_ZERO[0], DAY_ZERO[1], DAY_ZERO[2])


static func _epoch_day(year: int, month: int, day: int) -> int:
	return int(Time.get_unix_time_from_datetime_dict({"year": year, "month": month, "day": day,
		"hour": 12, "minute": 0, "second": 0}) / 86400)


## The deal of a day: the same for every player, never one of the numbered deals.
static func daily(day: int) -> int:
	if _daily.is_empty():
		_daily = range(NUMBERED + 1, Unwinnable.CHECKED_TO + 1).filter(winnable)
	return _daily[posmod(day, _daily.size())]


## The cleared days with one more day: sorted, unique and bounded.
static func mark(cleared: Array, day: int) -> Array:
	var out := cleared.duplicate()
	if not out.has(day):
		out.append(day)
	out.sort()
	return out.slice(maxi(0, out.size() - KEEP_DAYS))


## Cleared or not, for the seven days that end today (oldest first).
static func week(cleared: Array, day: int) -> Array:
	return range(day - 6, day + 1).map(func(d: int) -> bool: return cleared.has(d))
