extends RefCounted
## Shared constants for Stillness Detective. Case text, geometry and clue
## timings live in scripts/cases/. Pure data; no scene or input dependencies.

const ROOM_SIZE: Vector2 = Vector2(382.0, 400.0)
const MAX_DT: float = 1.0
const SETTLE_ANCHOR: Vector2 = Vector2(190.0, 200.0)
const DEFAULT_CASE: String = "teahouse"
## Minimum on-screen touch size for a target, in physical pixels.
const TOUCH_MIN_PX: float = 48.0
## Smallest room scale used on the audited layouts (see tests/test_cases.gd).
const MIN_ROOM_SCALE: float = 0.55
