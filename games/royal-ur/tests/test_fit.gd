extends "res://tests/harness.gd"
## Fit: on a 375x667 and a 414x896 phone (and on the shortest canvases, an iPad upright and a
## 375x600 window), on every named state, with Larger text off and on, no
## visible control passes an edge of the screen (a sheet's scrolling column may run below the
## fold, never sideways), every button a finger can press is at least 44 px both ways, the
## board's squares are at least 44 px, the header, board and tray keep clear of each other, and
## the status box holds the longest lines it is given.

## Two phones, and an iPad upright, whose canvas is the shortest the game gets (600).
const PHONES := [Vector2i(375, 667), Vector2i(414, 896), Vector2i(768, 1024), Vector2i(375, 600)]
const Words = preload("res://scripts/words.gd")
const I18n = preload("res://scripts/i18n.gd")


func run() -> void:
	label = "test_fit"
	watchdog_s = 300.0
	fresh()
	for phone: Vector2i in PHONES:
		for large in [false, true]:
			var main := await launch(phone)
			main.set_setting("larger_text", large)
			var tag := "%dx%d%s" % [phone.x, phone.y, ", larger text" if large else ""]
			for state: String in Qa.MODES:
				await visit(main, state)
				var view := canvas(main)
				var out: Array[String] = []
				var small: Array[String] = []
				var under: Node = main.sheet if main.sheet != null else main
				for node in shown(under):
					var c := node as Control
					if c.size.x <= 0.0 or c.size.y <= 0.0 or c is ScrollBar or c.name in ["Grain"]:
						continue
					var r := c.get_global_rect()
					var scrolled := inside_scroll(c)
					if r.position.x < -1.0 or r.end.x > view.x + 1.0 or (not scrolled and (r.position.y < -1.0 or r.end.y > view.y + 1.0)):
						out.append("%s %s" % [describe(c), str(r)])
				for b: BaseButton in pressable(main):
					if b.size.x + 0.5 < 44.0 or b.size.y + 0.5 < 44.0:
						small.append("%s %dx%d" % [describe(b), int(b.size.x), int(b.size.y)])
				expect(out.is_empty(), "%s, %s: nothing passes the screen edge; %s" % [tag, state, ", ".join(out.slice(0, 4))])
				expect(small.is_empty(), "%s, %s: every button is 44 px or more; %s" % [tag, state, ", ".join(small.slice(0, 4))])
				for node in under.find_children("*", "ScrollContainer", true, false):
					expect(not (node as ScrollContainer).get_h_scroll_bar().visible, "%s, %s: no horizontal scrolling" % [tag, state])
				if main.sheet == null:
					var screen: Control = main.screen
					var head := (screen.find_child("Header", true, false) as Control).get_global_rect()
					var board := (screen.board as Control).get_global_rect()
					var tray := (screen.find_child("Tray", true, false) as Control).get_global_rect()
					expect(head.end.y <= board.position.y + 0.5 and board.end.y <= tray.position.y + 0.5,
						"%s, %s: header, board and tray keep clear (%d, %d..%d, %d)" % [tag, state, int(head.end.y), int(board.position.y), int(board.end.y), int(tray.position.y)])
					expect(screen.board.square_size() >= 44.0, "%s, %s: a square is %d px" % [tag, state, int(screen.board.square_size())])
					var top_cell: Rect2 = screen.board.rect_of(0, 13)
					var low_cell: Rect2 = screen.board.rect_of(0, 4)
					expect(top_cell.position.y >= 0.0 and low_cell.end.y <= screen.board.size.y + 0.5, "%s, %s: all eight rows are on the board" % [tag, state])
			# The status box holds the longest lines without pushing the dice off the tray, each in
			# the state that says it (Hint stands beside the line only while a piece is to be chosen).
			var lines := [
				["own", I18n.t("%s threw %d: no move.") % [I18n.t("Computer"), 4] + " " + I18n.t("Your throw.")],
				["own", I18n.t("%s brought a piece home.") % I18n.t("Computer") + " " + I18n.t("Your throw.")],
				["own", I18n.t("Throw four coins for the computer and tap the heads.")],
				["own", I18n.t("%s: tap how many coins show heads.") % I18n.t("Stone")],
				["mid", I18n.t("Hint: this piece. Why? is under the ? button.")],
				["coach2", I18n.t("You threw %d.") % 4 + " " + I18n.t("Choose a piece.")],
			]
			for pair: Array in lines:
				await visit(main, pair[0])
				if pair[0] == "coach2":
					main.data["settings"]["coach"] = 3
					main.screen.render()
					await settle(2)
					expect(main.screen.hint_btn.is_visible_in_tree(), "%s: Hint is beside the line while a piece is to be chosen" % tag)
				var line: String = pair[1]
				main.screen.say(line)
				await settle(3)
				var action: Rect2 = main.screen.action.get_global_rect()
				expect(action.end.y <= canvas(main).y + 0.5, "%s: with \"%s\" the button stays on screen (%d)" % [tag, line.left(30), int(action.end.y)])
				expect(main.screen.board.square_size() >= 44.0, "%s: with \"%s\" a square is still %d px" % [tag, line.left(30), int(main.screen.board.square_size())])
			main.set_setting("larger_text", false)
			await quit_scene(main)
	fresh()
