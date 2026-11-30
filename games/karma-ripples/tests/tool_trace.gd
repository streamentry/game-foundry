extends SceneTree
## Dev tool, not part of the test suite. Prints the event log of one scene with one placement.
## Run: $G --headless --path . --script res://tests/tool_trace.gd -- <scene> <villager|-> <kind|-> <tick>

const Rules = preload("res://scripts/karma_rules.gd")


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var index: int = int(args[0])
	var state: Dictionary = Rules.new_scenario(index)
	if args.size() > 1 and args[1] == "full":
		_list_full(state, args[2])
		quit(0)
		return
	if args.size() > 3:
		state = Rules.place_intention(state, args[1], args[2], int(args[3]))["state"]
	var fin: Dictionary = Rules.run(state)
	for p in fin["villagers"]:
		print("start %s tension %d pos %s carries %s" % [p["id"], int(p["tension"]), str(p["pos"]), str(p["carries"])])
	for e in Rules.event_log(fin):
		print("t%d %s %s" % [int(e["tick"]), e["kind"], e["text"]])
	print("END upset %d" % Rules.upset_count(fin))
	quit(0)


func _list_full(base: Dictionary, kind: String) -> void:
	var out: Array = []
	for p in base["villagers"]:
		for tick in range(Rules.LOOP_TICKS):
			var placed: Dictionary = Rules.place_intention(base, str(p["id"]), kind, tick)
			if Rules.upset_count(Rules.run(placed["state"])) == 0:
				out.append("%s@%d" % [p["id"], tick])
	print("FULL %s: %s" % [kind, " ".join(out)])

