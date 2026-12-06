extends SceneTree
## Finishing seal checks: the seal shows only when a walk is done, its scale eases from
## 1.25 to exactly 1.0, Reduce motion draws it full size at once, the gallery painting
## is sealed with its walk number, and the stroke fade is eased but still ends at 1.0.
## Rules output is unchanged by any of this.

const Rules = preload("res://scripts/slowstep_rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Gallery = preload("res://scripts/gallery.gd")
const BoardScript = preload("res://scripts/board.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + what)


func _initialize() -> void:
    call_deferred("_run")


func _wipe() -> void:
    for path in [Progress.FILE_PATH, Progress.FILE_PATH + ".tmp", Progress.LEGACY_PATH]:
        if FileAccess.file_exists(path):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _frames(count: int) -> void:
    for i in range(count):
        await process_frame


func _make_app(size: Vector2i, text_scale: float) -> Array:
    var vp := SubViewport.new()
    vp.size = size
    vp.gui_embed_subwindows = true
    root.add_child(vp)
    var app = load("res://scenes/main.tscn").instantiate()
    vp.add_child(app)
    await _frames(3)
    app.apply_text_scale(text_scale)
    await _frames(3)
    return [vp, app]


func _run() -> void:
    _wipe()
    _pure_checks()
    var made: Array = await _make_app(Vector2i(414, 896), 1.0)
    var vp: SubViewport = made[0]
    var app = made[1]
    app._on_length_pressed("short")
    await _walk_and_seal_check(app)
    await _gallery_seal_check(app)
    await _reduce_motion_check(app)
    await _relaunch_check(vp, app)
    _wipe()
    print("Slowstep seal: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)


## Eased fade and seal scale are pure: no tree, no save file.
func _pure_checks() -> void:
    var board = BoardScript.new()
    expect(board.eased_fade(0.0) == 0.0, "the fade starts at 0")
    expect(board.eased_fade(1.0) == 1.0, "the fade ends at exactly 1.0")
    expect(board.eased_fade(2.0) == 1.0, "the fade stays at 1.0 past the end")
    expect(board.eased_fade(-1.0) == 0.0, "the fade clamps below 0")
    expect(is_equal_approx(board.eased_fade(0.5), 0.75), "the fade is ease-out: 0.5 gives 0.75")
    var previous: float = -1.0
    var monotonic: bool = true
    for step in range(101):
        var value: float = board.eased_fade(float(step) / 100.0)
        if value < previous:
            monotonic = false
        previous = value
    expect(monotonic, "the eased fade never decreases")
    board.seal_ramp = 1.0
    expect(board.seal_scale() == 1.0, "the seal is exactly 1.0 when its ramp is complete")
    board.seal_ramp = 0.0
    expect(board.seal_scale() == 1.25, "the seal starts at 1.25")
    board.seal_ramp = 0.5
    expect(board.seal_scale() > 1.0 and board.seal_scale() < 1.25, "the seal eases between 1.25 and 1.0")
    board.free()


## The walk seals only when it is done; the ramp runs and ends at exactly 1.0.
func _walk_and_seal_check(app) -> void:
    expect(not app.board.sealed, "a walk in progress is not sealed")
    for i in range(19):
        app._clock_base_ms += 2000
        app._on_step_pressed()
    expect(not Rules.is_done(app.state) and not app.board.sealed, "the seal waits for the last step")
    app._clock_base_ms += 2000
    app._on_step_pressed()
    expect(Rules.is_done(app.state), "the Short walk is finished after 20 steps")
    expect(app.board.sealed, "a finished walk shows the seal")
    expect(app.board.seal_number == int(app.data["walk_number"]), "the seal carries the walk number")
    expect(app.board.seal_scale() == 1.25, "with motion, the seal starts at 1.25 on the finishing step")
    expect(app.board.accessibility_name.contains("sealed"), "the finished board names the seal")
    var frames: int = 0
    while app.board.seal_ramp < 1.0 and frames < 2000:
        await process_frame
        frames += 1
    expect(app.board.seal_ramp == 1.0, "the seal ramp reaches exactly 1.0 (after %d frames)" % frames)
    expect(app.board.seal_scale() == 1.0, "the seal settles at exactly 1.0")
    expect(app.step_button.disabled, "a sealed walk still locks Step")
    app._on_step_pressed()
    expect(int(app.state["steps"]) == 20, "Step is not gated by the seal: a finished walk takes no more steps")


## The painting in the gallery is sealed with its own walk number.
func _gallery_seal_check(app) -> void:
    var n: int = int(app.data["walks"][app.data["walks"].size() - 1]["n"])
    app._show_page("gallery")
    await _frames(2)
    app._open_painting(n)
    expect(app.view_board.sealed, "the gallery painting is sealed")
    expect(app.view_board.seal_number == n, "the gallery seal carries its walk number")
    expect(app.view_board.seal_ramp == 1.0 and app.view_board.seal_scale() == 1.0, "the gallery seal is full size at once")
    var replayed: Dictionary = Gallery.replay(Gallery.find(app.data, n))
    expect(Rules.strokes(replayed).size() == 20, "the sealed painting still has all 20 strokes")
    expect(Rules.clean_count(replayed) == Rules.clean_count(app.state), "sealing does not change the clean count")
    expect(Rules.smudge_count(replayed) == Rules.smudge_count(app.state), "sealing does not change the smudge count")
    app._show_page("walk")
    await _frames(2)


## Reduce motion: the seal is drawn at full size on the finishing frame. New walk clears it.
func _reduce_motion_check(app) -> void:
    app._on_new_walk_pressed()
    expect(not app.board.sealed, "a new walk is not sealed")
    expect(app._seal_ramp == 1.0, "a new walk starts with the seal ramp complete")
    app._on_motion_pressed()
    expect(bool(app.data["settings"]["reduce_motion"]), "reduce motion is on for this check")
    app._on_length_pressed("short")
    for i in range(20):
        app._clock_base_ms += 2000
        app._on_step_pressed()
    expect(app.board.sealed, "with reduce motion the finished walk is sealed")
    expect(app.board.seal_ramp == 1.0 and app.board.seal_scale() == 1.0, "with reduce motion the seal is full size immediately")
    await _frames(5)
    expect(app.board.seal_scale() == 1.0, "the seal stays full size with reduce motion")
    app._on_motion_pressed()
    expect(not bool(app.data["settings"]["reduce_motion"]), "reduce motion is turned off again")
    expect(app.board.seal_ramp == 1.0, "toggling reduce motion sets the seal ramp to complete")


## A relaunch with a finished walk as the current walk shows the seal at full size.
func _relaunch_check(vp: SubViewport, app) -> void:
    var finished_n: int = int(app.data["walk_number"])
    app.queue_free()
    vp.queue_free()
    await _frames(3)
    var made: Array = await _make_app(Vector2i(414, 896), 1.0)
    var vp2: SubViewport = made[0]
    var resumed = made[1]
    expect(int(resumed.data["walk_number"]) == finished_n, "the finished walk is still the current walk after relaunch")
    expect(resumed.board.sealed and resumed._seal_ramp == 1.0, "a relaunched finished walk is sealed at full size")
    expect(resumed.board.seal_scale() == 1.0, "a relaunched seal is exactly 1.0")
    resumed.queue_free()
    vp2.queue_free()
    await _frames(3)
