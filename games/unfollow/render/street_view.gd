extends SubViewportContainer
## Dedicated 3D render viewport. The 720x938 playfield matches the
## original model. HUD remains crisp 2D CanvasItem content outside this viewport.
const P = preload("res://render/projection.gd")
const Crowd = preload("res://crowd.gd")
const City = preload("res://render/bangkok_world.gd")
const Actors = preload("res://render/crowd_renderer.gd")
const FIELD = preload("res://render/quiet_field.gdshader")
var world_view: SubViewport
var camera: Camera3D
var city: City
var actors: Actors
var quiet_field: MeshInstance3D
var release_wave: MeshInstance3D
var conversion_wave: MeshInstance3D
var zone_fields: Array[MeshInstance3D] = []
var hazard_fields: Array[MeshInstance3D] = []

func _ready() -> void:
	name = "OrthographicBangkok"
	position = P.VIEW_ORIGIN
	size = Vector2(P.VIEW_SIZE)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	stretch = false
	world_view = SubViewport.new()
	world_view.name = "Bangkok3D"
	world_view.size = P.VIEW_SIZE
	world_view.own_world_3d = true
	world_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	world_view.msaa_3d = Viewport.MSAA_2X
	world_view.gui_disable_input = true
	add_child(world_view)
	var scene := Node3D.new()
	scene.name = "District"
	world_view.add_child(scene)
	camera = Camera3D.new()
	scene.add_child(camera)
	P.configure(camera)
	city = City.new()
	city.name = "BangkokWorld"
	scene.add_child(city)
	actors = Actors.new()
	actors.name = "CrowdBatches"
	scene.add_child(actors)
	quiet_field = make_field(scene, "QuietField", Color("#b9e4aa"), 0.11)
	release_wave = make_field(scene, "ReleaseWave", Color("#ffe6a3"), 0.0)
	conversion_wave = make_field(scene, "ConversionWave", Color("#bce8d7"), 0.0)
	# Variant B only: the four gathering places where letting go is possible.
	for i in Crowd.DESTINATIONS.size():
		zone_fields.append(make_field(scene, "GatheringZone%d" % i, Color("#ffd98a"), 0.16))
	for i in Crowd.HAZARD_BASE.size():
		hazard_fields.append(make_field(scene, "AttentionZone%d" % i, Color("#ff527d"), 0.10))

func make_field(parent: Node3D, label: String, tint: Color, fill_strength: float) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.0, 2.0)
	node.mesh = plane
	var mat := ShaderMaterial.new()
	mat.shader = FIELD
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("fill_strength", fill_strength)
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

func field(node: MeshInstance3D, center: Vector2, radius: float, opacity: float, height: float) -> void:
	node.visible = opacity > 0.0
	node.position = P.ground(center, height)
	node.scale = Vector3(maxf(0.01, radius * P.UNIT / 0.93), 1.0, maxf(0.01, radius * P.UNIT * P.DEPTH_SCALE / 0.93))
	var mat := node.material_override as ShaderMaterial
	mat.set_shader_parameter("opacity", opacity)

func reset_pose() -> void:
	actors.reset_pose()

func model_point(screen: Vector2) -> Vector2:
	return P.screen_to_model(camera, screen)

func sync(model: Crowd, previous: PackedVector2Array, player_delta: Vector2, time: float, reduced: bool, wave_origin: Vector2, wave_extent: float, wave_time: float, conversion: float) -> void:
	var radius := model.radius()
	var warmth := minf(1.0, float(model.freed) / 65.0)
	city.update_mood(warmth, model.arrived, model.player, radius)
	actors.render_crowd(model, previous, player_delta, time, reduced)
	field(quiet_field, model.player, radius, 0.78, 0.028)
	var zones := model.release_rule == Crowd.RULE_ZONES
	for i in zone_fields.size():
		field(zone_fields[i], Crowd.DESTINATIONS[i], Crowd.ZONE_RADIUS, 0.55 if zones else 0.0, 0.022)
	if model.release_rule == Crowd.RULE_ROUTES:
		for i in zone_fields.size():
			var opacity := 0.25 if model.site_delivered[i] > 0 else 0.90 if model.route_release_count(i) > 0 else 0.55
			field(zone_fields[i], Crowd.ROUTE_POINTS[i], Crowd.ROUTE_RADIUS, opacity, 0.026)
	for i in hazard_fields.size():
		field(hazard_fields[i], model.route_hazards[i], Crowd.HAZARD_RADIUS[i], 0.65 if model.release_rule == Crowd.RULE_ROUTES else 0.0, 0.029)
	var progress := clampf(1.0 - wave_time / 0.85, 0.0, 1.0)
	field(release_wave, wave_origin, lerpf(20.0, wave_extent, progress), 0.0 if reduced or wave_time <= 0.0 else 1.0 - progress, 0.034)
	field(conversion_wave, model.player, radius + (0.32 - conversion) * 70.0, 0.0 if reduced or conversion <= 0.0 else conversion / 0.32 * 0.62, 0.038)
