extends Control
## Pinochle Parlor. The four-player partners game lives in partners/room.gd; this file owns the
## two-hand game (rules in rules.gd): state, flow, saving, the coach strip and QA hooks, and
## which of the two is on the table. The table, hand and
## plaques live in table.gd; sheets in sheets.gd. Identity and motion: ../DESIGN.md.

const R = preload("res://scripts/rules.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Table = preload("res://scripts/table.gd")
const Sheets = preload("res://scripts/sheets.gd")
const Rec = preload("res://scripts/records.gd")
const Count = preload("res://scripts/count.gd")
const QaTwo = preload("res://scripts/qa_two.gd")
const Room = preload("res://scripts/partners/room.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")

## Raise with every store release (the build number): the system review request is made at
## most once per release.
const RELEASE := 10
const REST_S := 2.5

const NAVY := Color("#18203A")
const BAIZE := Color("#1F5A47")
const BRASS := Color("#D3AE63")
const IVORY := Color("#F1E9D6")
const MUTED := Color("#CFC6B0")
const INK := Color("#1A1A24")
const CREAM := Color("#FFFBF1")
const NAVY_LIFT := Color("#222D4E")
const NAVY_DEEP := Color("#0F1528")

const SAVE := "user://playtest_v1.json"
const TRICKS := 24
const COACH := [
	"Your melds score once. They're highlighted for you.",
	"Lead any card. While cards remain in the stock, you don't have to follow suit.",
	"Legal cards stay bright. Aces and tens win the most points.",
]
const RANK_WORD := {"9": "nine", "J": "jack", "Q": "queen", "K": "king", "10": "ten", "A": "ace"}
const SUIT_WORD := ["clubs", "diamonds", "hearts", "spades"]
const OLD_SUITS := [0x2663, 0x2666, 0x2665, 0x2660]
const LORA := "res://fonts/Lora-Variable.ttf"
const FIGTREE := "res://fonts/Figtree-Variable.ttf"

# ── rules state (deal, tricks, scores) ──────────────────────────────────────
var stock: Array = []
var hands: Array = [[], []]
var melds: Array = [0, 0]
var meld_lines: Array = [[], []]
var tricks: Array = [0, 0]
var totals: Array = [0, 0]
var trump := 0
var turned := 0
var dealer := 0
var leader := 0
var lead := -1
var tricks_played := 0
var finished := false
var melds_pending := false
var wins := 0
var deals := 0
var best: Dictionary = {"best_meld": 0, "best_deal": 0}
var best_news := ""
var hint_why := ""

# ── progress, settings and presentation ─────────────────────────────────────
var coach_step := 0
var reduced_motion := false
var four_color := false
var note := ""
var trick_you := -1
var trick_cpu := -1
var deal_token := 0
var F: Dictionary = {}
var motion = Motion.new()
var mode := "partners"
var room: Control
var help_btn: Button
var review := ReviewBridge.new()
var table = Table.new()
var sheets = Sheets.new()
var page: VBoxContainer
var scroll: ScrollContainer
var coach_card: PanelContainer
var coach_label: Label
var coach_ok: Button
var action_btn: Button
var suggest_btn: Button
var fx_layer: Control
var sheet_layer: Control


func _ready() -> void:
	Feedback.load_settings()
	review.load_state()
	motion.owner = self
	_fonts()
	var restored := _load()
	motion.reduced_motion = reduced_motion
	_fit_window()
	get_window().size_changed.connect(_fit_window)
	_build()
	if restored:
		render()
	else:
		deal()
	Display.watch(self)
	resized.connect(_layout)
	_layout()
	show_mode(mode)


## Puts one of the two games on the table; the other waits where it was left.
func show_mode(which: String) -> void:
	mode = which
	var partners := mode == "partners"
	scroll.visible = not partners
	room.visible = partners
	if partners:
		room.open()
	else:
		room.close_room()


func set_mode(which: String) -> void:
	sheets.close()
	if which != mode:
		show_mode(which)
		persist()


func open_help() -> void:
	var partners := mode == "partners"
	sheets.help(partners, room.why if partners else hint_why, room.help_btn if partners else help_btn)


## A finished hand is saved and its result is on screen: the one pause where the system review
## request may appear. The bridge decides; without the native plugin it does nothing.
func _hand_done() -> void:
	review.record_completion(maxi(deals + int(room.stats["hands"]), review.completions() + 1))
	if is_inside_tree() and not room.instant:
		get_tree().create_timer(REST_S).timeout.connect(_at_rest)


func _at_rest() -> void:
	var idle: bool = room.st.get("phase", "") == "over" if mode == "partners" else finished
	review.maybe_request_review(RELEASE, idle)


## The design size is 414 x 896. A shorter phone would shrink all of it, buttons included, to fit
## that height; it gets a shorter page at full width instead (down to an iPhone SE's shape).
func _fit_window() -> void:
	var w := get_window()
	if get_viewport() != w or w.size.x <= 0:
		return
	var tall := clampf(414.0 * w.size.y / w.size.x, 736.0, 896.0)
	var want := Vector2i(414, int(round(tall)))
	if w.content_scale_size != want:
		w.content_scale_size = want


func _fonts() -> void:
	F = {
		"display": Look.font(LORA, 680),
		"score": Look.font(LORA, 700, {}, {"lnum": 1, "tnum": 1}),
		"ui": Look.font(FIGTREE, 500),
		"bold": Look.font(FIGTREE, 700),
	}


# ── persistence ─────────────────────────────────────────────────────────────
## Loads settings and progress. Returns true when a valid deal in progress was restored.
func _load() -> bool:
	var s := read_data()
	wins = _int(s.get("wins"), 0, 0, 1000000)
	deals = _int(s.get("deals"), 0, 0, 1000000)
	best = Rec.from_save(s)
	wins = mini(wins, deals)
	dealer = _int(s.get("dealer"), deals % 2, 0, 1)
	reduced_motion = s.get("reduced_motion", false) == true
	four_color = s.get("four_color", false) == true
	coach_step = _int(s.get("coach"), 0 if s.is_empty() else COACH.size(), 0, COACH.size())
	# Players of 1.0 keep the two-hand game they know; new players start with partners.
	mode = "two" if not s.is_empty() and s.get("mode") != "partners" else "partners"
	note = s.get("note") if s.get("note") is String else ""
	return not s.is_empty() and _restore(s)


## Validates every field of a saved deal before use. Any problem means a fresh deal.
func _restore(s: Dictionary) -> bool:
	var hs: Variant = s.get("hands")
	if not (hs is Array) or hs.size() != 2:
		return false
	var h0: Variant = _cards(hs[0], 12)
	var h1: Variant = _cards(hs[1], 12)
	var st: Variant = _cards(s.get("stock"), 48)
	if h0 == null or h1 == null or st == null:
		return false
	var t := _int(s.get("turned"), -1, 0, 47)
	var ld := _int(s.get("lead"), -1, -1, 47)
	var ldr := _int(s.get("leader"), 0, 0, 1)
	if t < 0 or (ld >= 0 and ldr != 1):
		return false
	var seen := {}
	var all: Array = h0 + h1 + st
	if ld >= 0:
		all.append(ld)
	for c in all:
		if seen.has(c):
			return false
		seen[c] = true
	var pts_m: Variant = _pair(s.get("melds"), 100000)
	var pts_t: Variant = _pair(s.get("tricks"), 100000)
	var pts_tot: Variant = _pair(s.get("totals"), 200000)
	var lines: Variant = s.get("meld_lines")
	if pts_m == null or pts_t == null or pts_tot == null or not (lines is Array) or lines.size() != 2:
		return false
	var done: bool = s.get("finished", false) == true
	if done and (not st.is_empty() or not h0.is_empty() or not h1.is_empty()):
		return false
	stock = st
	hands = [h0, h1]
	turned = t
	trump = R.suit(t)
	lead = ld
	leader = ldr
	melds = pts_m
	tricks = pts_t
	totals = pts_tot
	meld_lines = [_strings(lines[0]), _strings(lines[1])]
	tricks_played = _int(s.get("tricks_played"), 0, 0, TRICKS)
	finished = done
	melds_pending = s.get("melds_pending", false) == true
	trick_you = -1
	trick_cpu = ld
	return true


func persist() -> void:
	save_data({"wins": wins, "deals": deals, "dealer": dealer, "stock": stock, "hands": hands,
		"turned": turned, "lead": lead, "leader": leader, "melds": melds, "meld_lines": meld_lines,
		"tricks": tricks, "totals": totals, "tricks_played": tricks_played, "finished": finished,
		"melds_pending": melds_pending, "note": note, "coach": coach_step,
		"reduced_motion": reduced_motion, "four_color": four_color,
		"best_meld": best["best_meld"], "best_deal": best["best_deal"], "mode": mode})


func save_data(v: Dictionary) -> bool:
	var f := FileAccess.open(SAVE + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("Save failed: %s" % FileAccess.get_open_error())
		return false
	f.store_string(JSON.stringify({"version": 1, "state": v}))
	f.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(SAVE + ".tmp"), ProjectSettings.globalize_path(SAVE)) == OK


func read_data() -> Dictionary:
	if not FileAccess.file_exists(SAVE):
		return {}
	var f := FileAccess.open(SAVE, FileAccess.READ)
	if f == null or f.get_length() > 131072:
		return {}
	var v: Variant = JSON.parse_string(f.get_as_text())
	if v is Dictionary and v.get("version") == 1 and v.get("state") is Dictionary:
		return v["state"]
	return {}


## JSON numbers load as floats; accept whole numbers only and clamp to the range.
static func _int(v: Variant, fallback: int, lo: int, hi: int) -> int:
	if (v is int or v is float) and v == int(v):
		return clampi(int(v), lo, hi)
	return fallback


static func _cards(v: Variant, max_n: int) -> Variant:
	if not (v is Array) or v.size() > max_n:
		return null
	var out: Array = []
	for x in v:
		if not (x is int or x is float) or x != int(x) or int(x) < 0 or int(x) > 47:
			return null
		out.append(int(x))
	return out


static func _pair(v: Variant, hi: int) -> Variant:
	if not (v is Array) or v.size() != 2:
		return null
	var out: Array = []
	for x in v:
		if not (x is int or x is float) or x != int(x) or int(x) < 0 or int(x) > hi:
			return null
		out.append(int(x))
	return out


static func _strings(v: Variant) -> Array:
	var out: Array = []
	if v is Array:
		for x in v:
			if x is String and out.size() < 12:
				# Saves from before 1.1 name suits with symbols that iPhones cannot draw here.
				for i in 4:
					x = x.replace(String.chr(OLD_SUITS[i]), SUIT_WORD[i])
				out.append(x)
	return out


# ── layout (built once) ─────────────────────────────────────────────────────
func _build() -> void:
	var bg := ColorRect.new()
	bg.color = NAVY
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var wall := Control.new()
	wall.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wall.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wall.draw.connect(_draw_wall.bind(wall))
	wall.resized.connect(wall.queue_redraw)
	add_child(wall)
	Look.texture_layer(self, Look.grain(BRASS, 0.03, 128, 5))
	scroll = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 18)
	scroll.add_child(margin)
	page = VBoxContainer.new()
	page.add_theme_constant_override("separation", 10)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(page)
	SafeArea.attach(scroll)
	_build_masthead()
	table.setup(self, F, motion, four_color)
	table.build_top(page)
	table.build_table(page)
	_build_coach()
	table.build_hand(page)
	_build_actions()
	table.card_chosen.connect(human)
	room = Room.new()
	add_child(room)
	room.setup(self, F, motion)
	room.hand_finished.connect(_hand_done)
	fx_layer = _layer()
	sheet_layer = _layer()
	sheets.setup(self, sheet_layer, F, motion, {
		"reduced": set_reduced_motion, "four": set_four_color, "restart": restart_deal, "mode": set_mode,
		"tips": replay_tips, "score": score_melds, "next": next_deal})


## Deco backdrop: a brass fan of hairlines from the top centre, at 8 % alpha.
func _draw_wall(wall: Control) -> void:
	var s := wall.size
	var origin := Vector2(s.x * 0.5, -60.0)
	for i in range(-11, 12):
		var a := PI * 0.5 + float(i) * 0.09
		wall.draw_line(origin, origin + Vector2(cos(a), sin(a)) * s.y * 1.4, Color(BRASS, 0.08), 1.0)
	wall.draw_arc(origin, s.y * 0.42, 0.0, TAU, 96, Color(BRASS, 0.07), 1.0)


func _layer() -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	return c


func _build_masthead() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	page.add_child(row)
	row.add_child(_fan_icon())
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", 0)
	row.add_child(titles)
	var title := Look.label(titles, "Pinochle Parlor", F["display"], 26, IVORY)
	title.accessibility_name = "Pinochle Parlor"
	Look.label(titles, "Two players", F["ui"], 16, MUTED)
	help_btn = Sheets.round_button(row, "Help", "?", open_help, F["bold"], motion)
	Sheets.round_button(row, "Menu", "", _open_menu, F["bold"], motion)


func _fan_icon() -> Control:
	var icon := Control.new()
	icon.custom_minimum_size = Vector2(34, 30)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.draw.connect(func() -> void:
		for k in 3:
			var a := -PI * 0.5 + float(k - 1) * 0.5
			icon.draw_line(Vector2(17, 28), Vector2(17, 28) + Vector2(cos(a), sin(a)) * 26.0, BRASS, 2.5))
	return icon


func _build_coach() -> void:
	coach_card = PanelContainer.new()
	page.add_child(coach_card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	coach_card.add_child(row)
	coach_label = Look.label(row, "", F["ui"], 17, INK)
	coach_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	coach_ok = Sheets.key_button(row, "Got it", _advance_coach, false, F["bold"], motion)
	coach_ok.custom_minimum_size = Vector2(96, 48)
	coach_ok.size_flags_horizontal = Control.SIZE_SHRINK_END
	coach_ok.size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _build_actions() -> void:
	action_btn = Sheets.key_button(page, "Melds this deal", _on_action, true, F["bold"], motion)
	action_btn.custom_minimum_size = Vector2(0, 56)
	suggest_btn = Sheets.key_button(page, "Suggest", suggest_card, false, F["bold"], motion)
	suggest_btn.custom_minimum_size = Vector2(0, 48)


func _layout() -> void:
	table.layout(size.x)


# ── flow ────────────────────────────────────────────────────────────────────
func deal() -> void:
	deal_token += 1
	best_news = ""
	stock = R.deck()
	stock.shuffle()
	hands = [[], []]
	tricks = [0, 0]
	finished = false
	lead = -1
	tricks_played = 0
	trick_you = -1
	trick_cpu = -1
	for i in 12:
		hands[0].append(stock.pop_back())
		hands[1].append(stock.pop_back())
	turned = stock[0]
	trump = R.suit(turned)
	for p in 2:
		var m: Dictionary = R.meld(hands[p], trump)
		melds[p] = m["points"]
		meld_lines[p] = m["lines"]
	totals = melds.duplicate()
	leader = 1 - dealer
	melds_pending = true
	note = "Your melds are highlighted. Score them to begin." if melds[0] > 0 else "No melds in your hand. Score to begin."
	start_trick()
	persist()
	render()
	table.sweep_melds()


func start_trick() -> void:
	if leader == 1 and not finished:
		lead = R.cpu_play(hands[1], -1, trump, stock.is_empty())
		hands[1].erase(lead)
		trick_you = -1
		trick_cpu = lead
	else:
		lead = -1


## The player's card. Illegal or early taps shake the card and explain why.
func human(c: int) -> void:
	if finished or not c in hands[0]:
		return
	if melds_pending:
		_refuse(c, "Score your melds first, then play. Use the button below the hand.")
		return
	var legal: Array = R.legal(hands[0], lead, trump, stock.is_empty())
	if not c in legal:
		_refuse(c, _why_not(c, legal))
		return
	if coach_step == 1:
		coach_step = 2
	hands[0].erase(c)
	var other := lead
	var winner := 1
	if leader == 0:
		other = R.cpu_play(hands[1], c, trump, stock.is_empty())
		hands[1].erase(other)
		winner = 1 if R.beats(other, c, trump) else 0
	else:
		winner = 0 if R.beats(c, other, trump) else 1
	var pts: int = R.VALUES[R.rank(c)] + R.VALUES[R.rank(other)]
	if stock.is_empty() and hands[0].is_empty() and hands[1].is_empty():
		pts += 10
		finished = true
	tricks[winner] += pts
	totals[winner] += pts
	tricks_played += 1
	trick_you = c
	trick_cpu = other
	note = "You played the %s, the Host played the %s. %s takes %d." % [
		card_words(c), card_words(other), "You" if winner == 0 else "The Host", pts]
	leader = winner
	if not stock.is_empty():
		hands[winner].append(stock.pop_back())
		hands[1 - winner].append(stock.pop_back())
	if finished:
		_finish_deal()
	else:
		start_trick()
	persist()
	render()
	table.float_points(pts, winner, fx_layer, reduced_motion)


func score_melds() -> void:
	if not melds_pending:
		return
	melds_pending = false
	sheets.close()
	if coach_step == 0:
		coach_step = 1
	note = ("Melds scored: %d points." % melds[0]) if melds[0] > 0 else "No melds this deal. Lead or follow to begin."
	table.sweep_melds()
	persist()
	render()


func next_deal() -> void:
	sheets.close()
	dealer = 1 - dealer
	deal()


func restart_deal() -> void:
	sheets.close()
	if mode == "partners" and room.in_progress():
		sheets.confirm("Start a new game?", "This game ends without a result.", "New game", _new_partners_game)
	elif mode == "partners":
		room.new_game()
	else:
		deal()


func _new_partners_game() -> void:
	sheets.close()
	room.new_game()


func replay_tips() -> void:
	sheets.close()
	if mode == "partners":
		room.replay_tips()
		return
	coach_step = 0
	persist()
	render()


func set_reduced_motion(on: bool) -> void:
	reduced_motion = on
	motion.reduced_motion = on
	persist()


func set_four_color(on: bool) -> void:
	four_color = on
	table.set_four_color(on)
	room.render()
	persist()


func _advance_coach() -> void:
	if coach_step >= COACH.size():
		return
	coach_step += 1
	persist()
	render()


## Shows a calm hint for the next card. It changes only the note; the deal is untouched.
func suggest_card() -> void:
	if finished:
		return
	if melds_pending:
		note = "Score your melds first, then ask for a suggestion."
		render()
		return
	var s: Dictionary = R.suggest(hands[0], lead, trump, stock.is_empty())
	if int(s["card"]) < 0:
		return
	note = R.suggest_text(s["why"], card_words(int(s["card"])))
	hint_why = note
	render()
	persist()
	if not reduced_motion:
		for i in table.hand_cards.size():
			if table.hand_cards[i] == s["card"]:
				motion.sweep([table.hand_faces[i]], Color(1.0, 0.9, 0.55))
				break


func _on_action() -> void:
	if melds_pending:
		score_melds()
	elif finished:
		next_deal()
	else:
		sheets.melds(meld_lines[0], melds[0], false)


func _open_menu() -> void:
	sheets.menu(four_color, mode == "partners")


func _finish_deal() -> void:
	deals += 1
	var won: bool = totals[0] > totals[1]
	if won:
		wins += 1
	var rec: Dictionary = Rec.update(best, melds[0], totals[0])
	best = {"best_meld": rec["best_meld"], "best_deal": rec["best_deal"]}
	best_news = Rec.news(rec)
	lead = -1
	note = "Deal over. You %d, the Host %d." % [totals[0], totals[1]]
	_hand_done()
	if won:
		_celebrate()
	_after(0.9 if won else 0.5, _summary_if.bind(deal_token))


func _summary_if(token: int) -> void:
	if token == deal_token and finished:
		_show_summary()


func _show_summary() -> void:
	var won: bool = totals[0] > totals[1]
	var level: bool = totals[0] == totals[1]
	var stamp := "Deal won" if won else ("Drawn deal" if level else "Host takes it")
	var color := BRASS if won else MUTED
	var lines: Array = [
		"You: meld %d + tricks %d = %d" % [melds[0], tricks[0], totals[0]],
		"Parlor Host: meld %d + tricks %d = %d" % [melds[1], tricks[1], totals[1]],
		"Deals won %d of %d" % [wins, deals],
	]
	if Rec.line(best) != "":
		lines.append(Rec.line(best))
	if best_news != "":
		lines.append(best_news)
	sheets.summary(stamp, color, "Deal %d" % deals, lines)


func _celebrate() -> void:
	table.sweep_table()
	motion.celebrate(fx_layer, table.table_center(), [BRASS, CREAM, BAIZE])


func _after(seconds: float, cb: Callable) -> void:
	if reduced_motion or not is_inside_tree():
		cb.call()
	else:
		get_tree().create_timer(seconds).timeout.connect(cb)


func _refuse(c: int, reason: String) -> void:
	note = reason
	table.shake_card(c)
	render()


func _why_not(_c: int, legal: Array) -> String:
	if lead < 0 or not stock.is_empty() or legal.is_empty():
		return "That card can't be played here."
	var s: int = R.suit(lead)
	var word: String = SUIT_WORD[s]
	if _has_suit(hands[0], s):
		if R.beats(int(legal[0]), lead, trump):
			return "Beat the %s with a higher %s if you can." % [card_words(lead), word.trim_suffix("s")]
		return "You must follow %s now that the stock is empty." % word
	return "You have no %s, so you must play trump." % word


static func _has_suit(hand: Array, s: int) -> bool:
	for c in hand:
		if R.suit(c) == s:
			return true
	return false


static func card_words(c: int) -> String:
	return "%s of %s" % [RANK_WORD[R.RANKS[R.rank(c)]], SUIT_WORD[R.suit(c)]]


# ── render ──────────────────────────────────────────────────────────────────
func render() -> void:
	table.set_top(turned, trump, stock.size(), totals, melds, tricks, leader)
	table.set_trick(trick_you, trick_cpu, _trick_status())
	var shown: Array = hands[0].duplicate()
	shown.sort()
	var playable := not melds_pending and not finished
	var legal: Array = R.legal(hands[0], lead, trump, stock.is_empty()) if playable else []
	var meld_set: Array = Table.meld_members(hands[0], trump) if melds_pending else []
	table.set_hand(shown, legal, playable, meld_set)
	table.set_melds(meld_lines[0], melds[0], melds_pending)
	table.set_count(still_out())
	_render_narration()
	_render_action()


## "Still out" counts once the stock is empty, from cards the player has seen.
func still_out() -> String:
	if finished or melds_pending or not stock.is_empty():
		return ""
	var seen: Array = [turned]
	if lead >= 0:
		seen.append(lead)
	return Count.line(Count.unseen(hands[0], Count.played(stock, hands, lead), trump, seen))


func _trick_status() -> String:
	if finished:
		return "Deal complete"
	if melds_pending:
		return "Score your melds to begin"
	var head := "Trick %d of %d · " % [mini(tricks_played + 1, TRICKS), TRICKS]
	if lead < 0:
		return head + "Your lead"
	return head + "Host led the %s" % card_words(lead)


func _render_narration() -> void:
	var coaching := coach_step < COACH.size() and not finished
	coach_ok.visible = coaching
	var line: String = COACH[coach_step] if coaching else (note if note != "" else _trick_status())
	coach_label.text = line
	coach_label.add_theme_color_override("font_color", INK if coaching else IVORY)
	if coaching:
		coach_card.add_theme_stylebox_override("panel", Look.box(CREAM, 14, BRASS, 2,
			Color(0, 0, 0, 0.3), 8, Vector2(0, 3), Vector4(14, 10, 14, 10)))
	else:
		coach_card.add_theme_stylebox_override("panel", Look.box(NAVY_LIFT, 14, Color(0, 0, 0, 0), 0,
			Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(14, 10, 14, 10)))


func _render_action() -> void:
	suggest_btn.visible = not finished and not melds_pending
	if melds_pending:
		action_btn.text = ("Score melds · %d" % melds[0]) if melds[0] > 0 else "Start play"
	elif finished:
		action_btn.text = "Next deal"
	else:
		action_btn.text = "Melds this deal"


# ── QA hooks (tools/qa_shot.gd, store capture) ──────────────────────────────
func qa_reset(seed_value: int) -> void:
	wins = 0
	deals = 0
	dealer = 0
	coach_step = COACH.size()
	show_mode("two")
	seed(seed_value)
	deal()


func qa_play_moves(n: int) -> void:
	if melds_pending:
		score_melds()
	for k in n:
		if finished:
			break
		var legal: Array = R.legal(hands[0], lead, trump, stock.is_empty())
		if legal.is_empty():
			break
		human(int(legal[0]))


## Screenshot states for capture tools (no effect on play).
func qa_mode(which: String) -> void:
	if not room.qa_mode(which):
		QaTwo.mode(self, which)
