extends RefCounted

# Import dependencies are explicit so exports include the GLBs and their textures.
const WHOLE = preload("res://assets/cookies/fortune_cookie_cozy.glb")
const LEFT = preload("res://assets/cookies/cookie_half_left.glb")
const RIGHT = preload("res://assets/cookies/cookie_half_right.glb")
const PILE = preload("res://assets/cookies/fortune_cookie_pile_lod.glb")
static var cached := {}

static func meshes() -> Dictionary:
	if not cached.is_empty():
		return cached
	var whole := _flatten(WHOLE)
	var frame := _game_frame(whole.get_aabb())
	cached["whole"] = _transform(whole, frame)
	cached["left"] = _transform(_flatten(LEFT), frame)
	cached["right"] = _transform(_flatten(RIGHT), frame)
	var pile := _flatten(PILE)
	cached["pile"] = _transform(pile, _game_frame(pile.get_aabb()))
	# The heap keeps its per-instance palette and subtle toasted height gradient.
	var material := cached["pile"].surface_get_material(0) as StandardMaterial3D
	material.albedo_color = Color.WHITE
	material.vertex_color_use_as_albedo = true
	var arrays: Array = cached["pile"].surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors := PackedColorArray()
	for vertex in vertices:
		colors.append(Color("#c5a078").lerp(Color("#fff0d4"), clampf((vertex.y + 0.085) / 0.318, 0.0, 1.0)))
	arrays[Mesh.ARRAY_COLOR] = colors
	var colored := ArrayMesh.new()
	colored.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	colored.surface_set_material(0, material)
	cached["pile"] = colored
	return cached

static func _game_frame(bounds: AABB) -> Transform3D:
	# Match existing cookie units/pickup footprint, with its original bottom offset.
	var scale := Vector3(1.24, 0.318, 0.72) / bounds.size
	var center := Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z)
	return Transform3D(Basis.from_scale(scale), Vector3(0, -0.085, 0) - center * scale)

static func _flatten(scene: PackedScene) -> ArrayMesh:
	var root := scene.instantiate()
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append(root, Transform3D.IDENTITY, surface)
	var mesh := surface.commit()
	root.free()
	assert(mesh != null and mesh.get_surface_count() == 1, "Cookie GLB must contain a single material mesh")
	return mesh

static func _append(node: Node, parent: Transform3D, surface: SurfaceTool) -> void:
	var transform := parent
	if node is Node3D:
		transform *= node.transform
	if node is MeshInstance3D and node.mesh != null:
		for index in range(node.mesh.get_surface_count()):
			surface.append_from(node.mesh, index, transform)
			var original: Material = node.get_active_material(index)
			if original is StandardMaterial3D:
				var material := original.duplicate() as StandardMaterial3D
				material.roughness = 0.88
				material.metallic = 0.0
				surface.set_material(material)
	for child in node.get_children():
		_append(child, transform, surface)

static func _transform(mesh: ArrayMesh, transform: Transform3D) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.append_from(mesh, 0, transform)
	surface.set_material(mesh.surface_get_material(0))
	surface.index()
	return surface.commit()

static func tint(variety: int) -> Color:
	return [Color.WHITE, Color(0.80, 0.67, 0.83), Color(0.98, 0.90, 1.0)][variety]
