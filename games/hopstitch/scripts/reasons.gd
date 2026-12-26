extends RefCounted
## The reason for a hint in one plain sentence. ai.gd decides which one is true.

const I18n = preload("res://scripts/i18n.gd")


static func of(m: Dictionary) -> String:
	match m["kind"]:
		"win":
			return I18n.t("This fills the point across and wins.")
		"trade":
			return I18n.t("A button is in the way there. Near the end you may trade places with it.")
		"home":
			return I18n.t("This brings one more button into the point across.")
		"room":
			return I18n.t("Moving deeper into the point across makes room for your next button.")
		"tail":
			return I18n.t("This is one of your last buttons. Buttons left behind cost the most moves later.")
		"hop":
			return I18n.t("Hops: %d. Rows closer to the point across: %d.") % [m["hops"], m["closer"]]
		"setup":
			return I18n.t("A small move now. It opens a better one for your next turn.")
	return I18n.t("No better hop is open. This keeps your buttons moving.")
