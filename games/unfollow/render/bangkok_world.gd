extends Node3D
## Original modular geometry, generated once; four static instanced batches.
const P = preload("res://render/projection.gd")
const B = preload("res://render/mesh_batches.gd")
const ROAD = preload("res://render/road.gdshader")
const INK := Color("#263542")
const GOLD := Color("#f6ce8b")
const WALLS: Array[Color] = [Color("#74898b"), Color("#b19779"), Color("#697c82"), Color("#9b7774")]
var box_t: Array[Transform3D] = []
var box_c: Array[Color] = []
var round_t: Array[Transform3D] = []
var round_c: Array[Color] = []
var post_t: Array[Transform3D] = []
var post_c: Array[Color] = []
var light_t: Array[Transform3D] = []
var light_c: Array[Color] = []
var road_mat: ShaderMaterial
var gathering: Array[MeshInstance3D] = []
var road: MeshInstance3D
var key: DirectionalLight3D
var env: Environment

func _ready() -> void:
	build()

func cube(p: Vector3, size: Vector3, color: Color, yaw: float = 0.0) -> void:
	box_t.append(B.pose(p, size, yaw))
	box_c.append(color)

func ball(p: Vector3, size: Vector3, color: Color) -> void:
	round_t.append(B.pose(p, size))
	round_c.append(color)

func post(p: Vector3, size: Vector3, color: Color) -> void:
	post_t.append(B.pose(p, size))
	post_c.append(color)

func lamp(p: Vector3, size: Vector3, color: Color) -> void:
	light_t.append(B.pose(p, size))
	light_c.append(color)

func segment(a: Vector3, b: Vector3, width: float, color: Color) -> void:
	var direction := b - a
	var length := direction.length()
	if length < 0.0001:
		return
	var orientation := Basis(Quaternion(Vector3.UP, direction / length))
	box_t.append(Transform3D(orientation * Basis.from_scale(Vector3(width, length, width)), (a + b) * 0.5))
	box_c.append(color)

func build() -> void:
	var world_env := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#172433")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#b0c2db")
	env.ambient_light_energy = 0.72
	world_env.environment = env
	add_child(world_env)
	key = DirectionalLight3D.new()
	key.light_color = Color("#ffe0ba")
	key.light_energy = 0.85
	key.rotation_degrees = Vector3(-52, -32, 0)
	key.shadow_enabled = true # Only static architecture casts real shadows.
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance = 60.0
	key.shadow_bias = 0.08
	add_child(key)
	road = MeshInstance3D.new()
	road.name = "WetRoad"
	var plane := PlaneMesh.new()
	plane.size = Vector2(18.8, 29.0)
	road.mesh = plane
	road_mat = ShaderMaterial.new()
	road_mat.shader = ROAD
	road.material_override = road_mat
	add_child(road)
	# All substantial obstacles stay outside the playable x interval [120,600].
	for side in [-1, 1]:
		var x := float(side)
		cube(Vector3(x * 7.75, 0.03, 0), Vector3(3.5, 0.06, 29), Color("#64706e"))
		cube(Vector3(x * 6.04, 0.08, 0), Vector3(0.16, 0.16, 29), Color("#a9a18c"))
		for i in 28:
			cube(Vector3(x * 7.7, 0.07, -13.5 + float(i)), Vector3(3.1, 0.025, 0.025), Color("#485958"))
		var blocks: Array[float] = [-12.6, -2.6, 2.6, 12.6]
		for i in blocks.size():
			shophouse(x, blocks[i], i)
		for i in 3:
			var z: float = [-12.4, 0.0, 12.4][i]
			stall(x, z, i)
		tuktuk(x, 1.6 if side == -1 else 4.7)
	for i in 18:
		cube(Vector3(0, 0.012, -12.8 + float(i) * 1.5), Vector3(0.07, 0.018, 0.60), Color("#83908b"))
	for z in [-8.6, 9.5]:
		for i in 9:
			cube(Vector3(-5.4 + float(i) * 1.35, 0.016, z), Vector3(0.72, 0.022, 0.28), Color("#abb0a0"))
	# Narrow pools of colored light are stylized reflections, not ray-traced mirrors.
	for i in 24:
		var side := -1.0 if i % 2 == 0 else 1.0
		var z := -13.0 + float((i * 17) % 53) * 0.49
		cube(Vector3(side * (5.2 + float(i % 3) * 0.12), 0.009, z), Vector3(0.10 + float(i % 4) * 0.07, 0.012, 0.4 + float(i % 5) * 0.24), Color("#415a6b") if i % 3 != 0 else Color("#765568"))
	for p in [Vector2(83, 410), Vector2(637, 390), Vector2(82, 885), Vector2(638, 910)]:
		community(P.ground(p))
	B.fill(B.batch(self, "Architecture", B.box(), B.material(), box_t.size(), true), box_t, box_c)
	B.fill(B.batch(self, "FoliageAndProduce", B.round_mesh(), B.material(), round_t.size(), true), round_t, round_c)
	B.fill(B.batch(self, "ColumnsAndPlanters", B.cylinder(), B.material(), post_t.size(), true), post_t, post_c)
	B.fill(B.batch(self, "LanternsAndSigns", B.box(), B.material(true), light_t.size()), light_t, light_c)
	# Original geometry only. Free generation arrays after immutable upload.
	box_t.clear()
	box_c.clear()
	round_t.clear()
	round_c.clear()
	post_t.clear()
	post_c.clear()
	light_t.clear()
	light_c.clear()

func shophouse(side: float, z: float, index: int) -> void:
	var x := side * 10.0
	var h := 2.9 + float(index % 3) * 0.55
	var front := side * 8.39
	var color := WALLS[(index + (1 if side > 0 else 0)) % WALLS.size()]
	cube(Vector3(x, h * 0.5, z), Vector3(3.0, h, 4.3), color)
	cube(Vector3(x, h + 0.12, z), Vector3(3.2, 0.24, 4.5), color.darkened(0.3))
	# Roof parapet and compact water tank add readable height silhouettes.
	cube(Vector3(front, h + 0.30, z), Vector3(0.17, 0.22, 4.4), color.lightened(0.15))
	post(Vector3(x - side * 0.70, h + 0.48, z - 0.8), Vector3(0.60, 0.68, 0.60), Color("#647c87"))
	cube(Vector3(front, 0.18, z), Vector3(0.14, 0.32, 4.3), INK)
	for floor_index in 2:
		var y := 1.0 + float(floor_index) * 1.3
		for j in 3:
			var zz := z - 1.25 + float(j) * 1.25
			cube(Vector3(front, y, zz), Vector3(0.15, 0.74, 0.75), INK)
			cube(Vector3(front - side * 0.10, y + 0.04, zz), Vector3(0.05, 0.52, 0.58), Color("#9ab4b6") if (j + index) % 2 != 0 else Color("#d2bd90"))
			cube(Vector3(front - side * 0.13, y, zz), Vector3(0.04, 0.58, 0.045), INK)
		cube(Vector3(front - side * 0.22, y - 0.43, z), Vector3(0.55, 0.12, 3.8), color.darkened(0.3))
	# Corrugated awning with independent muted stripes.
	for j in 8:
		var awning_color := Color("#bf6e77") if index % 2 == 0 else Color("#5d8e83")
		if j % 2 == 0:
			awning_color = awning_color.lightened(0.25)
		cube(Vector3(front - side * 0.54, 1.9, z - 1.72 + float(j) * 0.49), Vector3(1.30, 0.09, 0.49), awning_color)
	cube(Vector3(front - side * 0.20, 2.35, z + 0.9), Vector3(0.18, 0.44, 1.65), INK)
	lamp(Vector3(front - side * 0.31, 2.35, z + 0.9), Vector3(0.04, 0.22, 1.25), Color("#f2ab87") if index % 2 == 0 else Color("#8bd2cd"))
	for j in [-1, 1]:
		post(Vector3(front - side * 0.93, 0.92, z + float(j) * 1.72), Vector3(0.09, 1.84, 0.09), INK)

func stall(side: float, z: float, index: int) -> void:
	var x := side * 7.55
	var canopy := WALLS[index % WALLS.size()].lightened(0.1)
	cube(Vector3(x, 0.55, z), Vector3(1.16, 1.1, 1.65), Color("#85664d"))
	cube(Vector3(x, 1.12, z), Vector3(1.36, 0.13, 1.87), Color("#d7b584"))
	for dx in [-0.56, 0.56]:
		for dz in [-0.75, 0.75]:
			post(Vector3(x + dx, 0.99, z + dz), Vector3(0.07, 1.98, 0.07), INK)
	for i in 6:
		var stripe := canopy if i % 2 != 0 else canopy.lightened(0.24)
		cube(Vector3(x, 2.05, z - 0.78 + float(i) * 0.31), Vector3(1.66, 0.09, 0.31), stripe)
	for i in 6:
		ball(Vector3(x + float(i % 2) * 0.30 - 0.15, 1.26, z + float(i / 2) * 0.39 - 0.60), Vector3(0.18, 0.13, 0.18), Color("#c6c77c") if i % 2 else Color("#d9a56c"))
	lamp(Vector3(x - side * 0.6, 1.82, z), Vector3(0.1, 0.10, 1.32), GOLD)
	var label := Label3D.new()
	label.text = ["TEA", "NOODLES", "FRUIT"][index % 3]
	label.font_size = 42
	label.pixel_size = 0.008
	label.outline_size = 4
	label.modulate = GOLD
	label.position = Vector3(x, 2.19, z)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(label)

func tuktuk(side: float, z: float) -> void:
	var x := side * 7.5
	var body := Color("#377c8a")
	var roof := Color("#d3ad60")
	cube(Vector3(x, 0.46, z), Vector3(1.02, 0.58, 1.95), body)
	cube(Vector3(x, 0.69, z + 0.40), Vector3(0.93, 0.23, 0.71), INK)
	for dx in [-0.53, 0.53]:
		ball(Vector3(x + dx, 0.26, z + 0.58), Vector3(0.30, 0.52, 0.52), INK)
		post(Vector3(x + dx * 0.75, 1.02, z + 0.58), Vector3(0.07, 0.9, 0.07), INK)
		post(Vector3(x + dx * 0.75, 1.02, z - 0.48), Vector3(0.07, 0.9, 0.07), INK)
	ball(Vector3(x, 0.24, z - 0.95), Vector3(0.30, 0.50, 0.50), INK)
	cube(Vector3(x, 1.50, z + 0.08), Vector3(1.23, 0.14, 1.7), roof)
	lamp(Vector3(x, 0.62, z - 1.0), Vector3(0.25, 0.19, 0.07), GOLD)
	lamp(Vector3(x, 1.61, z - 0.05), Vector3(0.42, 0.12, 0.28), GOLD)

func community(p: Vector3) -> void:
	var side := signf(p.x)
	# Keep physical props on the far side of the gathering point; the destination
	# and approach remain clear for people leaving the crowd.
	post(p + Vector3(side * 1.30, 0.20, 0.68), Vector3(0.85, 0.40, 0.85), Color("#9a8267"))
	post(p + Vector3(side * 1.30, 0.87, 0.68), Vector3(0.15, 1.35, 0.15), Color("#735943"))
	for j in 5:
		var a := float(j) * TAU / 5.0
		ball(p + Vector3(side * 1.30 + cos(a) * 0.36, 1.65 + float(j % 2) * 0.15, 0.68 + sin(a) * 0.36), Vector3(0.88, 0.65, 0.85), Color("#527e62").lightened(float(j % 3) * 0.08))
	var bench := p + Vector3(side * 1.2, 0.34, -0.75)
	cube(bench, Vector3(0.38, 0.13, 1.22), Color("#ba9a6d"))
	for z in [-0.48, 0.48]:
		cube(bench + Vector3(0, -0.18, z), Vector3(0.24, 0.32, 0.11), INK)
	var marker := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.85, 2.6)
	marker.mesh = plane
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://render/quiet_field.gdshader")
	mat.set_shader_parameter("tint", GOLD)
	mat.set_shader_parameter("opacity", 0.0)
	mat.set_shader_parameter("fill_strength", 0.18)
	marker.material_override = mat
	marker.position = p + Vector3(0, 0.025, 0)
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(marker)
	gathering.append(marker)

func update_mood(warmth: float, arrivals: PackedInt32Array, player: Vector2, radius: float) -> void:
	var pos := P.ground(player)
	road_mat.set_shader_parameter("warmth", warmth)
	road_mat.set_shader_parameter("quiet_center", Vector2(pos.x, pos.z))
	road_mat.set_shader_parameter("quiet_radius", radius * P.UNIT)
	env.ambient_light_color = Color("#b0c2db").lerp(Color("#f1dbc0"), warmth * 0.7)
	key.light_energy = lerpf(0.85, 1.12, warmth)
	for i in gathering.size():
		var mat := gathering[i].material_override as ShaderMaterial
		mat.set_shader_parameter("opacity", minf(0.85, float(arrivals[i]) * 0.12))
