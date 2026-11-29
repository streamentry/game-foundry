extends SceneTree
## Presentation checks: the Larger text scale keeps every size at or above 16 px.

const Presentation = preload("res://scripts/presentation.gd")
var checks := 0
var failures := 0

func expect(ok: bool, description: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + description)

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    expect(Presentation.scaled_size(16, false) == 16, "normal 16 px stays 16 px")
    expect(Presentation.scaled_size(16, true) == 19, "larger 16 px becomes 19 px")
    expect(Presentation.scaled_size(30, true) == 36, "larger 30 px becomes 36 px")
    expect(Presentation.scaled_size(1, false) == 16, "minimum 16 px is enforced in normal mode")
    for base in range(16, 41):
        expect(Presentation.scaled_size(base, true) >= 16, "larger size for base %d is at least 16 px" % base)
    print("Good Eye presentation: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
