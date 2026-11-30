extends RefCounted
## Shared unit meshes, one material per rendering class; fixed-capacity
## MultiMesh batches for animated actors, and immutable static geometry batches.
static func material(unlit: bool = false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.WHITE
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.86
	if unlit:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat

static func box() -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE
	return mesh

static func round_mesh() -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 10
	mesh.rings = 5
	return mesh

static func cylinder() -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.5
	mesh.bottom_radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 10
	mesh.rings = 1
	return mesh

static func tapered() -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.37
	mesh.bottom_radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 8
	mesh.rings = 1
	return mesh

static func pose(p: Vector3, dimensions: Vector3, yaw: float = 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(dimensions), p)

static func batch(parent: Node3D, label: String, mesh: Mesh, mat: Material, capacity: int, shadows: bool = false) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.name = label
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = capacity
	mm.visible_instance_count = 0
	node.multimesh = mm
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Conservative bounds include every actor and pose in this fixed district.
	node.custom_aabb = AABB(Vector3(-13, -1, -20), Vector3(26, 12, 40))
	parent.add_child(node)
	return node

static func fill(node: MultiMeshInstance3D, transforms: Array[Transform3D], colors: Array[Color]) -> void:
	assert(transforms.size() == colors.size())
	assert(transforms.size() <= node.multimesh.instance_count)
	for i in transforms.size():
		node.multimesh.set_instance_transform(i, transforms[i])
		node.multimesh.set_instance_color(i, colors[i])
	node.multimesh.visible_instance_count = transforms.size()
