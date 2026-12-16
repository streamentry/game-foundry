extends RefCounted
## Daily deal: one deal per calendar day, the same for every player, picked from a table of
## deals the built-in solver has won (scripts/daily_deals.gd, built by tools/gen_daily.gd).
## Pure functions; the clock is read only by the caller. No streaks: a missed day costs nothing.

const Table = preload("res://scripts/daily_deals.gd")
const KEEP := 400  # days of cleared dailies kept in the save


## Days since 1970-01-01 for a date (calendar date only; time and zone are ignored).
static func epoch_day(year: int, month: int, day: int) -> int:
	return int(Time.get_unix_time_from_datetime_dict({"year": year, "month": month, "day": day,
		"hour": 12, "minute": 0, "second": 0}) / 86400)


## Index into the table for a calendar date; 0 is Table.START.
static func day_index(year: int, month: int, day: int) -> int:
	var s: Array = Table.START
	return epoch_day(year, month, day) - epoch_day(s[0], s[1], s[2])


## The deal number for a day index. Days past the end of the table cycle through it, so
## every daily deal is one the solver has won. Days before START use the first entries.
static func deal_for(index: int) -> int:
	var n: int = Table.DEALS.size()
	return int(Table.DEALS[posmod(index, n)])


static func is_daily_number(deal: int) -> bool:
	return Table.DEALS.has(deal)


## Adds a day to the cleared list, keeping it sorted, unique and bounded.
static func mark(cleared: Array, index: int) -> Array:
	var out := cleared.duplicate()
	if not out.has(index):
		out.append(index)
	out.sort()
	return out.slice(maxi(0, out.size() - KEEP))


## Cleared days among the seven ending today (oldest first): for the calm week row.
static func week(cleared: Array, today: int) -> Array:
	var out: Array = []
	for d in range(today - 6, today + 1):
		out.append(cleared.has(d))
	return out
