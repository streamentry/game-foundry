extends Node3D
## All crowds are rendered through fixed-capacity GPU instancing. No per-NPC
## scene nodes, physics bodies, skeletons or navigation meshes.
const P = preload("res://render/projection.gd")
const B = preload("res://render/mesh_batches.gd")
const Crowd = preload("res://crowd.gd")
const INK := Color("#303544")
const SAGE := Color("#a6b79b")
const CORAL := Color("#d97b91")
const CYAN := Color("#88c7ca")
const PAPER := Color("#f6e4c6")
# The walker stands on a warm lit disc: a shape-and-brightness cue that stays
# readable inside a dense pastel crowd (frame review, 2026-11-30).
const WALKER_GLOW := Color("#ffcf73")
const SKIN: Array[Color] = [Color("#e4b991"), Color("#bb8564"), Color("#98684d"), Color("#dba981")]
const CLOTH: Array[Color] = [Color("#bd7290"), Color("#cb9679"), Color("#8296b5"), Color("#927ca6"), Color("#ceba83"), Color("#82948b")]
var bodies: MultiMeshInstance3D
var heads: MultiMeshInstance3D
var legs: MultiMeshInstance3D
var arms: MultiMeshInstance3D
var shoes: MultiMeshInstance3D
var phones: MultiMeshInstance3D
var shadows: MultiMeshInstance3D
var bags: MultiMeshInstance3D
var headings := PackedFloat32Array()
var previous_count := 0
var walker_heading := 0.0

func _ready() -> void:
	var lit := B.material()
	var flat := B.material(true)
	var capacity := Crowd.LIMIT + 1
	bodies = B.batch(self, "Coats", B.tapered(), lit, capacity)
	heads = B.batch(self, "HeadsAndHair", B.round_mesh(), lit, capacity * 2)
	legs = B.batch(self, "Trousers", B.box(), lit, capacity * 2)
	arms = B.batch(self, "Arms", B.box(), lit, capacity * 2)
	shoes = B.batch(self, "Shoes", B.box(), lit, capacity * 2)
	phones = B.batch(self, "PhoneScreens", B.box(), flat, capacity)
	shadows = B.batch(self, "ContactShadows", B.round_mesh(), flat, capacity)
	bags = B.batch(self, "Satchels", B.box(), lit, capacity)

func reset_pose() -> void:
	headings.clear()
	previous_count = 0
	walker_heading = 0.0

func put(batch: MultiMeshInstance3D, index: int, position: Vector3, size: Vector3, color: Color, yaw: float = 0.0) -> void:
	batch.multimesh.set_instance_transform(index, B.pose(position, size, yaw))
	batch.multimesh.set_instance_color(index, color)

func local(p: Vector3, offset: Vector3, yaw: float) -> Vector3:
	return p + offset.rotated(Vector3.UP, yaw)

func render_crowd(model: Crowd, previous: PackedVector2Array, player_delta: Vector2, time: float, reduced: bool) -> void:
	var n := mini(model.positions.size(), Crowd.LIMIT)
	if n < previous_count:
		reset_pose()
	headings.resize(n)
	var phone_count := 0
	var bag_count := 0
	for i in n:
		var p := model.positions[i]
		var delta := p - previous[i] if i < previous.size() else model.player - p
		var moving := delta.length_squared() > 0.01 and model.settled[i] == 0
		if moving:
			headings[i] = atan2(delta.x, delta.y * P.DEPTH_SCALE)
		var has_phone := model.states[i] == Crowd.SEEK
		person(i, P.ground(p), headings[i], model.states[i], i, moving and not reduced, time, false)
		if has_phone:
			phone(i, phone_count, P.ground(p), headings[i], i)
			phone_count += 1
		elif i % 5 == 0:
			bag(bag_count, P.ground(p), headings[i], false)
			bag_count += 1
	if player_delta.length_squared() > 0.01:
		walker_heading = atan2(player_delta.x, player_delta.y * P.DEPTH_SCALE)
	person(n, P.ground(model.player), walker_heading, Crowd.FREE, 0, player_delta.length_squared() > 0.01 and not reduced, time, true)
	bag(bag_count, P.ground(model.player), walker_heading, true)
	bag_count += 1
	var total := n + 1
	bodies.multimesh.visible_instance_count = total
	heads.multimesh.visible_instance_count = total * 2
	legs.multimesh.visible_instance_count = total * 2
	arms.multimesh.visible_instance_count = total * 2
	shoes.multimesh.visible_instance_count = total * 2
	phones.multimesh.visible_instance_count = phone_count
	shadows.multimesh.visible_instance_count = total
	bags.multimesh.visible_instance_count = bag_count
	previous_count = n

func person(i: int, p: Vector3, yaw: float, state: int, variant: int, moving: bool, time: float, walker: bool) -> void:
	var scale_factor := 1.23 if walker else 0.89 + float(variant % 7) * 0.024
	var skin := SKIN[variant % SKIN.size()]
	var cloth := PAPER if walker else CLOTH[variant % CLOTH.size()]
	if not walker:
		cloth = cloth.lerp(CORAL if state == Crowd.SEEK else CYAN if state == Crowd.FOLLOW else SAGE, 0.58)
	var stride := sin(time * 12.5 + float(variant % 13)) * 0.095 if moving else 0.0
	var bob := absf(stride) * 0.16
	var base := p + Vector3(0, bob, 0)
	var s := scale_factor
	if walker:
		put(shadows, i, p + Vector3(0, 0.026, 0), Vector3(1.0, 0.017, 1.12) * s, WALKER_GLOW)
	else:
		put(shadows, i, p + Vector3(0, 0.018, 0), Vector3(0.38, 0.017, 0.43) * s, Color("#35414a"))
	put(bodies, i, base + Vector3(0, 0.47 * s, 0), Vector3(0.34, 0.40, 0.24) * s, cloth, yaw)
	put(heads, i * 2, base + Vector3(0, 0.79 * s, 0), Vector3(0.25, 0.29, 0.25) * s, skin, yaw)
	put(heads, i * 2 + 1, base + Vector3(0, 0.89 * s, 0), Vector3(0.26, 0.13, 0.26) * s, INK, yaw)
	for k in 2:
		var side := -1.0 if k == 0 else 1.0
		var leg := Vector3(side * 0.09, 0.19, side * stride) * s
		put(legs, i * 2 + k, local(base, leg, yaw), Vector3(0.115, 0.31, 0.12) * s, Color("#bcb39b") if walker else INK, yaw)
		put(shoes, i * 2 + k, local(p, Vector3(side * 0.09, 0.055, side * stride + 0.04) * s, yaw), Vector3(0.13, 0.09, 0.21) * s, INK, yaw)
		var arm_z := 0.09 if state == Crowd.SEEK and not walker else -side * stride
		put(arms, i * 2 + k, local(base, Vector3(side * 0.20, 0.45, arm_z) * s, yaw), Vector3(0.085, 0.28, 0.09) * s, skin.lerp(cloth, 0.35), yaw)

func phone(_actor: int, i: int, p: Vector3, yaw: float, variant: int) -> void:
	var s := 0.89 + float(variant % 7) * 0.024
	put(phones, i, local(p, Vector3(0.19, 0.60, 0.18) * s, yaw), Vector3(0.10, 0.16, 0.035) * s, Color("#fff0cf"), yaw)

func bag(i: int, p: Vector3, yaw: float, walker: bool) -> void:
	var s := 1.23 if walker else 0.95
	put(bags, i, local(p, Vector3(-0.20, 0.42, -0.015) * s, yaw), Vector3(0.13, 0.22, 0.20) * s, Color("#8b8b70"), yaw)
