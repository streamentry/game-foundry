extends RefCounted
## The ledger book: ribbons at balanced-page milestones, and the days this month on which
## today's page balanced. Pure static functions. main.gd owns the saved state; sheets.gd draws it.

const MILESTONES := [10, 25, 50, 100, 250]
const MAX_DAYS := 400
const MONTH_LENGTHS := [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]


## Balanced pages across all difficulties.
static func total(ledger: Array) -> int:
	var t := 0
	for n in ledger:
		t += int(n)
	return t


## Milestones reached at this total, in ascending order.
static func earned(total_pages: int) -> Array:
	var out: Array = []
	for m in MILESTONES:
		if m <= total_pages:
			out.append(m)
	return out


## The first milestone above this total, or -1 once every ribbon is earned.
static func next_milestone(total_pages: int) -> int:
	for m in MILESTONES:
		if m > total_pages:
			return m
	return -1


## The largest milestone m with before < m <= after, or -1 when none was passed.
static func crossed(before: int, after: int) -> int:
	for i in range(MILESTONES.size() - 1, -1, -1):
		var m: int = MILESTONES[i]
		if before < m and m <= after:
			return m
	return -1


## Keeps well-formed YYYY-MM-DD strings only, without duplicates, sorted ascending.
## Only the most recent MAX_DAYS entries are kept. Never mutates the input.
static func clean_days(v: Variant) -> Array:
	if not v is Array:
		return []
	var seen := {}
	var out: Array = []
	for e in v:
		if e is String and _is_day(e) and not seen.has(e):
			seen[e] = true
			out.append(e)
	out.sort()
	if out.size() > MAX_DAYS:
		out = out.slice(out.size() - MAX_DAYS)
	return out


## A new array with `day` added once. The input is not changed.
static func add_day(days: Array, day: String) -> Array:
	var grown: Array = days.duplicate()
	grown.append(day)
	return clean_days(grown)


## Sorted day-of-month numbers present for this year and month.
static func month_days(days: Array, year: int, month: int) -> Array:
	var prefix := "%04d-%02d-" % [year, month]
	var out: Array = []
	for d in clean_days(days):
		if d.begins_with(prefix):
			out.append(int(d.substr(8, 2)))
	return out


static func days_in_month(year: int, month: int) -> int:
	var m := clampi(month, 1, 12)
	if m == 2 and _is_leap(year):
		return 29
	return MONTH_LENGTHS[m - 1]


static func _is_leap(year: int) -> bool:
	return year % 4 == 0 and (year % 100 != 0 or year % 400 == 0)


static func _is_day(s: String) -> bool:
	if s.length() != 10:
		return false
	for i in 10:
		var c := s.unicode_at(i)
		if i == 4 or i == 7:
			if c != 45:
				return false
		elif c < 48 or c > 57:
			return false
	return true
