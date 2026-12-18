extends RefCounted
## Milestone seals: a seal is earned when the count of won deals reaches a mark.
## Pure helpers, no scene or save state.

const I18n = preload("res://scripts/i18n.gd")

const MARKS := [1, 10, 25, 50, 100, 250, 500]


## The largest mark passed by a win that takes the count from won_before to won_after, else 0.
static func reached(won_before: int, won_after: int) -> int:
	var best := 0
	for m in MARKS:
		if won_before < m and m <= won_after:
			best = m
	return best


## Every mark a player with this many won deals has earned, lowest first.
static func earned(won: int) -> Array:
	var out: Array = []
	for m in MARKS:
		if m <= won:
			out.append(m)
	return out


## The calm line shown under a seal on the deal-cleared sheet, in the current language.
static func line(m: int) -> String:
	match m:
		1:
			return I18n.t("Your first deal won.")
		10:
			return I18n.t("Tenth deal won.")
		25:
			return I18n.t("Twenty-five deals won.")
		50:
			return I18n.t("Fifty deals won.")
		100:
			return I18n.t("A hundred deals won.")
		250:
			return I18n.t("Two hundred and fifty deals won.")
		500:
			return I18n.t("Five hundred deals won.")
	return ""
