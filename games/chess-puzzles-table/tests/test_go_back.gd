extends SceneTree
## Android Back on the real scene: an open sheet closes first; the language page returns to the
## menu; with no sheet open the game would leave (not run here: quitting would end the test).
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	await _settle(4)
	expect(not scene.sheets.is_open(), "no sheet at the start")
	scene.sheets.open_help()
	scene._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(not scene.sheets.is_open(), "Back closes the help sheet")
	scene.sheets.open_list()
	scene._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(not scene.sheets.is_open(), "Back closes the puzzle list")
	scene.sheets.open_menu()
	scene.sheets.open_languages()
	expect(scene.sheets.page == "language", "the language page is open")
	scene._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(scene.sheets.is_open() and scene.sheets.page == "menu", "Back on the language page returns to the menu")
	scene._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(not scene.sheets.is_open(), "Back from the menu closes it")
	scene.queue_free()
	await _settle(2)
	print("test_go_back: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
