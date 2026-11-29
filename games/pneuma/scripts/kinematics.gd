extends RefCounted
## Motion shared by the flight rules and the course generator. Pure: no Node,
## Input or OS time. Vertical speed eases toward a target instead of snapping.

const FORWARD_SPEED: float = 30.0  # world units per second at Normal pace
const RISE_SPEED: float = 20.0     # target vertical speed while holding
const SINK_SPEED: float = 10.0     # target vertical speed while released
const ACCEL: float = 60.0          # vertical speed change per second, toward target


## Next {"vy", "base_y"} after world_dt seconds. drift is a crosswind push in
## world units per second, zero outside a crosswind zone.
static func vertical(vy: float, base_y: float, holding: bool, world_dt: float, drift: float) -> Dictionary:
	var target: float = RISE_SPEED if holding else -SINK_SPEED
	var next_vy: float = move_toward(vy, target, ACCEL * world_dt)
	return {"vy": next_vy, "base_y": base_y + (next_vy + drift) * world_dt}
