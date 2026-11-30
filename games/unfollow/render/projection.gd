extends RefCounted
## Fixed portrait framing. Ground projection is identical to the model's original
## logical coordinates, so changing the renderer cannot change gameplay/input.
const VIEW_SIZE := Vector2i(720, 938)
const VIEW_ORIGIN := Vector2(0, 168)
const CENTER := Vector2(360, 637)
const UNIT := 0.025
const ELEVATION := 58.0
const DEPTH_SCALE := 1.1791784033620965 # 1 / sin(58 degrees)

static func ground(p: Vector2, height: float = 0.0) -> Vector3:
	return Vector3((p.x - CENTER.x) * UNIT, height, (p.y - CENTER.y) * UNIT * DEPTH_SCALE)

static func logical(p: Vector3) -> Vector2:
	return Vector2(p.x / UNIT + CENTER.x, p.z / (UNIT * DEPTH_SCALE) + CENTER.y)

static func configure(camera: Camera3D) -> void:
	var angle := deg_to_rad(ELEVATION)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.size = float(VIEW_SIZE.y) * UNIT
	camera.near = 0.1
	camera.far = 100.0
	camera.position = Vector3(0, sin(angle), cos(angle)) * 42.0
	camera.look_at(Vector3.ZERO, Vector3.UP)
	camera.current = true

static func screen_to_model(camera: Camera3D, screen: Vector2) -> Vector2:
	var local := screen - VIEW_ORIGIN
	var ray := camera.project_ray_origin(local)
	var direction := camera.project_ray_normal(local)
	if absf(direction.y) < 0.00001:
		return CENTER
	return logical(ray + direction * (-ray.y / direction.y))
