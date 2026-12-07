extends Node3D

const CookieAssets = preload("res://cookie_assets.gd")
const Room = preload("res://workshop_room.gd")
const CookieSupport = preload("res://cookie_support.gd")
const PileCollision = preload("res://pile_collision.gd")
const PILE_SIZE := 720
const PRODUCTION_PILE := 275000
const MAX_STOCK := 480000
const REACH := 3.05
const PICK_RADIUS := 0.18
const PILE_WIDTH_SCALE := 0.74
const PILE_HEIGHT_SCALE := 0.63
const COOKIE_SCALE := 0.58
const SETTLE_SPEED := 2.8
const TREASURE_SITES: Array[Vector3] = [Vector3(0, 1.54, -2.10), Vector3(2.75, 0.24, 0.70)]
const LAYERS: Array[int] = [158, 141, 121, 104, 84, 61, 37, 14]
const PALETTES: Array[Color] = [Color("#d69b53"), Color("#ab6845"), Color("#d28b78")]
const LEFT := [
	Vector2(0,-0.16), Vector2(-0.13,-0.30), Vector2(-0.33,-0.36), Vector2(-0.52,-0.26),
	Vector2(-0.62,-0.08), Vector2(-0.60,0.11), Vector2(-0.50,0.26), Vector2(-0.34,0.31),
	Vector2(-0.19,0.23), Vector2(0,0.11), Vector2(-0.025,0.02), Vector2(0.022,-0.06)
]
const RIGHT := [
	Vector2(0,-0.16), Vector2(0.15,-0.30), Vector2(0.34,-0.36), Vector2(0.53,-0.24),
	Vector2(0.62,-0.08), Vector2(0.60,0.11), Vector2(0.49,0.26), Vector2(0.33,0.31),
	Vector2(0.18,0.23), Vector2(0,0.11), Vector2(-0.025,0.02), Vector2(0.022,-0.06)
]

var hero_mesh: ArrayMesh
var heap := MultiMesh.new()
var poses: Array[Transform3D] = []
var cookie_ids := PackedInt32Array()
var treasure_ids := PackedInt32Array()
var treasure_cover: Array[PackedInt32Array] = []
var tones: Array[Color] = []
var original_poses: Array[Transform3D] = []
var original_tones: Array[float] = []
var halves: Array[ArrayMesh] = []
var fragments: Array[Dictionary] = []
var impact := 0.0
var tool_model := Node3D.new()
var tool_tip := Vector3.ZERO
var tool_kind := 0
var current_variety := 0
var tool_material := StandardMaterial3D.new()
var handle_material := StandardMaterial3D.new()
var tool_parts: Array[MeshInstance3D] = []
var crumb_mesh := BoxMesh.new()
var crumb_material := StandardMaterial3D.new()
var highlight := MeshInstance3D.new()
var glint := Label3D.new()
var present := {}
var starter_treasures := PackedInt32Array()
var support := CookieSupport.new()
var pile_collision := PileCollision.new()
var settling := {}
var recent_falls := PackedInt32Array()
var recent_rolls := PackedInt32Array()
var permit_id := -1
var first_gold_id := -1


func _ready() -> void:
	add_child(pile_collision)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color("#49372f")
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color("#fbe4cc")
	environment.environment.ambient_light_energy = 0.51
	add_child(environment)
	_add_light(Vector3(-55, -24, 0), Color("#ffe5c5"), 0.82, true)
	_add_light(Vector3(-35, 139, 0), Color("#ffd4bc"), 0.35, false)

	var assets := CookieAssets.meshes()
	hero_mesh = assets["whole"]
	heap.transform_format = MultiMesh.TRANSFORM_3D
	heap.use_colors = true
	heap.mesh = assets["pile"]
	support.set_mesh(heap.mesh)
	heap.instance_count = PILE_SIZE
	var instancer := MultiMeshInstance3D.new()
	instancer.multimesh = heap
	instancer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	add_child(instancer)
	highlight.mesh = heap.mesh
	highlight.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glow := _material(Color("#e8b15f"))
	glow.emission_enabled = true
	glow.emission = Color("#e8b15f")
	glow.emission_energy_multiplier = 0.49
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	highlight.material_override = glow
	add_child(highlight)
	highlight.hide()
	glint.text = "✦"
	glint.font_size = 68
	glint.pixel_size = 0.008
	glint.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	glint.modulate = Color("#ffd979")
	glint.outline_modulate = Color("#6d461d")
	glint.outline_size = 5
	add_child(glint)
	glint.hide()
	halves.assign([assets["left"], assets["right"]])
	_build_layout()
	_locate_treasures(TREASURE_SITES)
	starter_treasures = treasure_ids.duplicate()
	_resize_layout()
	tool_material.albedo_color = Color("#a8b3b0")
	tool_material.metallic = 0.55
	tool_material.roughness = 0.37
	handle_material.albedo_color = Color("#623625")
	crumb_mesh.size = Vector3(0.082, 0.059, 0.095)
	crumb_material.albedo_color = Color("#ce934f")
	add_child(tool_model)
	tool_model.hide()


func _add_light(angles: Vector3, color: Color, energy: float, shadows: bool) -> void:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = angles
	light.light_color = color
	light.light_energy = energy
	light.shadow_enabled = shadows
	light.directional_shadow_max_distance = 32.0
	add_child(light)


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.85
	return material


func _box(parent: Node3D, size: Vector3, point: Vector3, material: Material) -> MeshInstance3D:
	var geometry := BoxMesh.new()
	geometry.size = size
	var part := MeshInstance3D.new()
	part.mesh = geometry
	part.material_override = material
	part.position = point
	parent.add_child(part)
	return part


func _add_dough(surface: SurfaceTool, outline: Array, broken: bool) -> void:
	var points := PackedVector2Array(outline)
	var inset := PackedVector3Array()
	var outer_top := PackedVector3Array()
	var outer_base := PackedVector3Array()
	for point in points:
		var arch := 0.095 + 0.11 * (1.0 - absf(point.x) / 0.65)
		inset.append(Vector3(point.x * 0.93, arch + 0.038, point.y * 0.83))
		outer_top.append(Vector3(point.x, arch, point.y))
		outer_base.append(Vector3(point.x * 0.93, -0.085, point.y * 0.93))
	var triangles := Geometry2D.triangulate_polygon(points)
	for offset in range(0, triangles.size(), 3):
		var a := triangles[offset]
		var b := triangles[offset + 1]
		var c := triangles[offset + 2]
		_face(surface, inset[a], inset[b], inset[c], Vector3.UP, Color("#fff0d9"))
		_face(surface, outer_base[a], outer_base[c], outer_base[b], Vector3.DOWN, Color("#b98359"))
	for i in range(points.size()):
		var j := (i + 1) % points.size()
		var edge := points[j] - points[i]
		var normal := Vector3(edge.y, 0, -edge.x).normalized()
		if points[2].x < 0:
			normal = -normal
		var crust := Color("#daaa77")
		if absf(points[i].x) < 0.05 and absf(points[j].x) < 0.05:
			crust = Color("#eed4ac") if broken else Color("#a7734d")
		var bevel := (normal + Vector3.UP).normalized()
		_face(surface, inset[i], outer_top[i], outer_top[j], bevel, Color("#edc290"))
		_face(surface, inset[i], outer_top[j], inset[j], bevel, Color("#edc290"))
		_face(surface, outer_top[i], outer_base[i], outer_base[j], normal, crust)
		_face(surface, outer_top[i], outer_base[j], outer_top[j], normal, crust)


func _face(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, normal: Vector3, tint: Color) -> void:
	surface.set_normal(normal)
	surface.set_color(tint)
	surface.add_vertex(a)
	surface.add_vertex(b)
	surface.add_vertex(c)


func _build_layout() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 33017
	for layer in range(LAYERS.size()):
		var radius := 4.32 - layer * 0.48
		for index in range(LAYERS[layer]):
			var distance := radius * sqrt((index + 0.5) / LAYERS[layer])
			var angle := index * 2.39996 + layer * 1.834 + rng.randf_range(-0.16, 0.16)
			var point := Vector3(cos(angle) * distance, 0.24 + layer * 0.325, sin(angle) * distance)
			point.y += rng.randf_range(-0.065, 0.068)
			var tilt := rng.randf_range(0.18, 0.40)
			if layer == 0 and index < 26:
				var spill_angle := index * 2.39996
				var spill_radius := rng.randf_range(4.95, 7.1)
				point = Vector3(cos(spill_angle) * spill_radius, 0.083, sin(spill_angle) * spill_radius)
				tilt = 0.055
			var basis := Basis.from_euler(Vector3(rng.randf_range(-tilt, tilt) * 0.52, rng.randf_range(0, TAU),
				rng.randf_range(-tilt, tilt) * 0.52))
			basis = basis.scaled(Vector3.ONE * rng.randf_range(0.52, 0.85))
			original_poses.append(Transform3D(basis, point))
			original_tones.append(rng.randf_range(-0.28, 0.25))


func _locate_treasures(sites: Array[Vector3]) -> void:
	treasure_ids.clear()
	for site in sites:
		var closest := 0
		var best := INF
		for id in range(PILE_SIZE):
			var distance := original_poses[id].origin - site
			var score := distance.x * distance.x + distance.z * distance.z + distance.y * distance.y * 8.0
			if score < best:
				best = score
				closest = id
		treasure_ids.append(closest)


func fresh_layout(size: int = PILE_SIZE) -> PackedInt32Array:
	return PackedInt32Array(range(size))


func _resize_layout() -> void:
	for index in range(original_poses.size()):
		var pose := original_poses[index]
		var width := 0.89 if index < 26 else PILE_WIDTH_SCALE
		pose.origin *= Vector3(width, PILE_HEIGHT_SCALE, width)
		pose.basis = pose.basis.scaled(Vector3.ONE * COOKIE_SCALE)
		original_poses[index] = pose


func load_batch(ids: PackedInt32Array, variety: int, size: int = PILE_SIZE, batch: int = 1,
		chosen: PackedInt32Array = PackedInt32Array(), carried: PackedInt32Array = PackedInt32Array(),
		rolls: Dictionary = {}) -> void:
	var goal_sites: Array[Vector3] = [Vector3(7.7, 1.2, -6.0), Vector3(13.6, 0.23, 4.8)]
	if batch > 1:
		var sites: Array[Vector3] = [Vector3(-1.48, 0.97, 0), Vector3(0.55, 0.15, 1.98)]
		goal_sites = [Vector3(-4.1, 0.95, -1.8), Vector3(2.1, 0.22, 4.1)]
		if batch >= 3:
			sites = [Vector3(1.48, 0.97, 0.16), Vector3(0, 0.15, -1.98)]
			goal_sites = [Vector3(11.5, 1.6, 4.1), Vector3(20.8, 0.30, -5.4)]
		_locate_treasures(sites)
	else:
		treasure_ids = starter_treasures.duplicate()
	if chosen.size() == 2:
		treasure_ids = chosen.duplicate()
	else:
		_choose_live_treasures(ids, carried, goal_sites)
	if heap.instance_count != size:
		heap.instance_count = size
	support.build(ids, size, treasure_ids, goal_sites, rolls)
	recent_falls.clear()
	recent_rolls.clear()
	treasure_cover.clear()
	for id in treasure_ids:
		var column := support.slot_for_id[id]
		var above := PackedInt32Array()
		for other in support.stacks[column]:
			if support.cookie_priority[other] > support.cookie_priority[id]:
				above.append(other)
		treasure_cover.append(above)
	current_variety = variety
	cookie_ids = ids.duplicate()
	present.clear()
	settling.clear()
	poses.clear()
	tones.clear()
	for index in range(ids.size()):
		var id := ids[index]
		present[id] = index
		var pose := support.pose(id)
		poses.append(pose)
		heap.set_instance_transform(index, poses[index])
		tones.append(_cookie_tone(ids[index], variety))
		heap.set_instance_color(index, tones[index])
	heap.visible_instance_count = poses.size()
	pile_collision.rebuild(support, poses, present)


func _choose_live_treasures(ids: PackedInt32Array, carried: PackedInt32Array, sites: Array[Vector3]) -> void:
	for slot in range(treasure_ids.size()):
		if ids.has(treasure_ids[slot]) or carried.has(treasure_ids[slot]):
			continue
		var replacement := -1
		var best := INF
		for id in ids:
			if treasure_ids.has(id):
				continue
			var distance := absf(float(id - (560 if slot == 0 else 95)))
			if id < original_poses.size():
				distance = original_poses[id].origin.distance_squared_to(sites[slot])
			if distance < best:
				best = distance
				replacement = id
		if replacement >= 0:
			treasure_ids[slot] = replacement


func recolor(variety: int) -> void:
	if variety == current_variety:
		return
	current_variety = variety
	for index in range(tones.size()):
		var tint := PALETTES[variety].lerp(tones[index], 0.18)
		tones[index] = tint
		heap.set_instance_color(index, tint)


func _cookie_tone(index: int, variety: int) -> Color:
	var variation := original_tones[index] if index < original_tones.size() else sin(float(index) * 3.19) * 0.24
	return PALETTES[variety].lightened(variation) if variation > 0.0 else PALETTES[variety].darkened(-variation)


func _take_cookie(index: int) -> int:
	var last := poses.size() - 1
	var id := cookie_ids[index]
	pile_collision.mark(support.slot_for_id[id])
	support.remove(id)
	settling.erase(id)
	present.erase(id)
	cookie_ids[index] = cookie_ids[last]
	cookie_ids.resize(last)
	poses[index] = poses[last]
	tones[index] = tones[last]
	poses.pop_back()
	tones.pop_back()
	if index < poses.size():
		present[cookie_ids[index]] = index
		heap.set_instance_transform(index, poses[index])
		heap.set_instance_color(index, tones[index])
	heap.visible_instance_count = poses.size()
	return id


func take_group(index: int, count: int, radius: float, origin: Vector3) -> PackedInt32Array:
	if count == 1:
		var id := _take_cookie(index)
		_settle_after_pickup()
		return PackedInt32Array([id])
	var center := poses[index].origin
	var nearby: Array[Vector2] = [Vector2(-1, index)]
	for id in support.near_cells(center - Vector3(radius, 0, radius), center + Vector3(radius, 0, radius)):
		if not present.has(id):
			continue
		var candidate: int = present[id]
		if candidate == index:
			continue
		var point := poses[candidate].origin
		var distance := center.distance_squared_to(point)
		var reachable := origin.distance_squared_to(point) <= (REACH + PICK_RADIUS) * (REACH + PICK_RADIUS)
		if distance <= radius * radius and absf(point.y - center.y) < 0.40 and reachable:
			nearby.append(Vector2(distance, candidate))
	nearby.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var indices: Array[int] = []
	for position in range(mini(count, nearby.size())):
		indices.append(int(nearby[position].y))
	indices.sort()
	indices.reverse()
	var taken := PackedInt32Array()
	for item in indices:
		taken.append(_take_cookie(item))
	_settle_after_pickup()
	return taken


func take_for_line(count: int) -> PackedInt32Array:
	var taken := PackedInt32Array()
	for step in range(count):
		var target := -1
		var farthest_west := INF
		for index in range(poses.size()):
			if poses[index].origin.x < farthest_west and not treasure_ids.has(cookie_ids[index]) and cookie_ids[index] != permit_id and cookie_ids[index] != first_gold_id:
				target = index
				farthest_west = poses[index].origin.x
		if target == -1:
			break
		taken.append(_take_cookie(target))
	if not taken.is_empty():
		_settle_after_pickup()
	return taken


func add_supply(count: int) -> int:
	# Bound lifetime stock; individual additions stay small and use the
	# current support grid, preserving all existing cookie positions.
	count = mini(count, maxi(0, MAX_STOCK - heap.instance_count))
	if count <= 0:
		return 0
	var added := support.append_supply(count)
	cookie_ids.append_array(added)
	for id in added:
		present[id] = poses.size()
		var pose := support.pose(id)
		pose.origin.y = minf(Room.ROOM_HEIGHT - 0.7, pose.origin.y + 2.8 + float(id % 7) * 0.10)
		poses.append(pose)
		tones.append(_cookie_tone(id, current_variety))
		settling[id] = 0.0
		pile_collision.mark(support.slot_for_id[id])
	heap.instance_count += count
	for index in range(poses.size()):
		heap.set_instance_transform(index, poses[index])
		heap.set_instance_color(index, tones[index])
	heap.visible_instance_count = poses.size()
	# Newly delivered cookies can also cover an existing treasure.
	for slot in range(treasure_ids.size()):
		var treasure := treasure_ids[slot]
		for id in added:
			if support.slot_for_id[id] == support.slot_for_id[treasure] and support.cookie_priority[id] > support.cookie_priority[treasure]:
				treasure_cover[slot].append(id)
	return count


func catch_cookie(id: int) -> bool:
	if id == permit_id or id == first_gold_id or treasure_ids.has(id) or not present.has(id):
		return false
	if support.stacks[support.slot_for_id[id]].back() != id:
		return false
	_take_cookie(present[id])
	return true


func cover_remaining(slot: int) -> int:
	var cover := 0
	for id in treasure_cover[slot]:
		if present.has(id):
			cover += 1
	return cover


func show_hint(slot: int, from: Vector3, hint_range: float, exposed: bool) -> void:
	glint.hide()
	if slot < 0 or not present.has(treasure_ids[slot]):
		return
	var index: int = present[treasure_ids[slot]]
	var point := poses[index].origin
	if from.distance_to(point) <= hint_range:
		glint.position = point + Vector3.UP * (0.34 if exposed else 1.85 - point.y * 0.27)
		glint.text = "✦" if exposed else "✧"
		glint.modulate.a = 0.82 + sin(Time.get_ticks_msec() * 0.005) * 0.18 if exposed else 0.88
		glint.show()


func break_held(pose: Transform3D, count: int, tool: int, golden: bool, extra_crumbs: bool) -> void:
	var point := pose.origin
	if tool > 0:
		_animate_tool(tool, point)
		tool_model.position = point
		tool_model.rotation.y = pose.basis.get_euler().y
	for index in range(mini(count, 5)):
		var offset := Vector3(randf_range(-0.13, 0.13), randf_range(-0.10, 0.10), randf_range(-0.13, 0.13))
		var piece_pose := Transform3D(pose.basis.scaled(Vector3.ONE * 0.25), point + offset * 0.73)
		_spawn_halves(piece_pose, PALETTES[current_variety], golden and index == 0)
	if extra_crumbs:
		_scatter_crumbs(point)
	impact = 0.23 if golden else 0.14


func pick_target(view: Camera3D, player_rid: RID) -> int:
	var origin := view.global_position
	var direction := -view.global_basis.z
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * REACH)
	query.collision_mask = 1
	query.exclude = [player_rid]
	var obstacle := get_world_3d().direct_space_state.intersect_ray(query)
	var reach := REACH if obstacle.is_empty() else origin.distance_to(obstacle["position"])
	var best := -1
	for id in support.near_cells(origin, origin + direction * reach):
		if not present.has(id):
			continue
		var index: int = present[id]
		var offset := poses[index].origin - origin
		var along := offset.dot(direction)
		if along <= 0.0 or along > reach + PICK_RADIUS:
			continue
		var across := offset.length_squared() - along * along
		if across <= PICK_RADIUS * PICK_RADIUS:
			var hit := along - sqrt(maxf(0.0, PICK_RADIUS * PICK_RADIUS - across))
			if hit < reach:
				reach = hit
				best = index
	return best


func show_target(index: int) -> void:
	highlight.visible = index >= 0
	if highlight.visible:
		var source := poses[index]
		highlight.transform = Transform3D(source.basis.scaled(Vector3.ONE * 1.045), source.origin)


func _spawn_halves(pose: Transform3D, tint: Color, golden: bool) -> void:
	for index in range(halves.size()):
		var piece := MeshInstance3D.new()
		piece.mesh = halves[index]
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var crust := halves[index].surface_get_material(0).duplicate() as StandardMaterial3D
		crust.albedo_color = CookieAssets.tint(current_variety)
		crust.cull_mode = BaseMaterial3D.CULL_DISABLED
		if golden:
			crust.emission_enabled = true
			crust.emission = Color("#fbb239")
			crust.emission_energy_multiplier = 0.75
		piece.material_override = crust
		add_child(piece)
		piece.transform = pose
		var side := -1.0 if index == 0 else 1.0
		var launch := pose.basis.x.normalized() * side * randf_range(1.4, 3.4)
		launch.y += randf_range(2.5, 4.4)
		_track_fragment(piece, launch, Vector3(randf_range(-3, 3), randf_range(-5, 5), side * 5.0))


func _scatter_crumbs(point: Vector3) -> void:
	for index in range(14):
		var crumb := MeshInstance3D.new()
		crumb.mesh = crumb_mesh
		crumb.material_override = crumb_material
		crumb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(crumb)
		crumb.position = point + Vector3(randf_range(-0.20, 0.20), 0.15, randf_range(-0.20, 0.20))
		var speed := Vector3(randf_range(-3, 3), randf_range(2, 5), randf_range(-3, 3))
		_track_fragment(crumb, speed, Vector3.ONE * randf_range(-7, 7))


func _track_fragment(piece: MeshInstance3D, velocity: Vector3, spin: Vector3) -> void:
	if fragments.size() >= 90:
		var oldest: Dictionary = fragments.pop_front()
		oldest["node"].queue_free()
	fragments.append({"node": piece, "velocity": velocity, "age": 0.0, "spin": spin})


func _animate_tool(tool: int, point: Vector3) -> void:
	tool_tip = point
	if tool_kind != tool or tool_parts.is_empty():
		for part in tool_parts:
			part.queue_free()
		tool_parts.clear()
		tool_kind = tool
		match tool:
			0:
				tool_model.hide()
			1:
				tool_parts.append(_box(tool_model, Vector3(0.13,0.12,1.30), Vector3(-0.22,0,0.36), tool_material))
				tool_parts.append(_box(tool_model, Vector3(0.13,0.12,1.30), Vector3(0.22,0,0.36), tool_material))
				tool_parts[0].rotation.y = -0.17
				tool_parts[1].rotation.y = 0.17
			2:
				tool_parts.append(_box(tool_model, Vector3(0.83,0.35,0.43), Vector3.ZERO, tool_material))
				tool_parts.append(_box(tool_model, Vector3(0.19,0.20,1.18), Vector3(0,0.04,0.64), handle_material))
			3:
				tool_parts.append(_box(tool_model, Vector3(1.65,0.24,1.28), Vector3.ZERO, tool_material))
				tool_parts.append(_box(tool_model, Vector3(0.31,0.87,0.35), Vector3(0,0.49,0), handle_material))
	tool_model.visible = tool > 0
	tool_model.rotation.y = 0.38


func _process(delta: float) -> void:
	_animate_settling(delta)
	pile_collision.flush(support, poses, present)
	if impact > 0.0:
		impact = maxf(0.0, impact - delta)
		tool_model.position = tool_tip + Vector3(0, 0.27 + (0.23 - impact) * 7.5, 0)
	elif tool_model.visible:
		tool_model.hide()
	for index in range(fragments.size() - 1, -1, -1):
		var fragment := fragments[index]
		var age: float = fragment["age"] + delta
		var piece: MeshInstance3D = fragment["node"]
		if age >= 0.8:
			piece.queue_free()
			fragments.remove_at(index)
			continue
		var velocity: Vector3 = fragment["velocity"]
		velocity.y -= delta * 14.0
		piece.position += velocity * delta
		piece.rotation += fragment["spin"] * delta
		if age >= 0.52:
			piece.scale *= exp(-delta * 10.0)
		fragment["velocity"] = velocity
		fragment["age"] = age


func _settle_after_pickup() -> void:
	for id in support.settle():
		if poses[present[id]].origin.y - support.heights[id] >= 0.085:
			recent_falls.append(id)
		settling[id] = settling.get(id, 0.0)
	for slot in support.affected:
		pile_collision.mark(slot)
	recent_rolls.append_array(support.rolled)


func _animate_settling(delta: float) -> void:
	if settling.is_empty():
		return
	for id in settling.keys():
		pile_collision.mark(support.slot_for_id[id])
		var index: int = present[id]
		var pose := poses[index]
		var target := support.pose(id)
		var lateral := Vector2(pose.origin.x, pose.origin.z)
		var destination := Vector2(target.origin.x, target.origin.z)
		lateral = lateral.move_toward(destination, SETTLE_SPEED * delta)
		pose.origin.x = lateral.x
		pose.origin.z = lateral.y
		var speed := float(settling[id]) + 9.8 * delta
		settling[id] = speed
		pose.origin.y = maxf(target.origin.y, pose.origin.y - speed * delta)
		pose.basis = pose.basis.orthonormalized().slerp(target.basis.orthonormalized(), minf(1.0, delta * 14.0)).scaled(target.basis.get_scale())
		poses[index] = pose
		heap.set_instance_transform(index, pose)
		if pose.origin.is_equal_approx(target.origin):
			poses[index] = target
			heap.set_instance_transform(index, target)
			settling.erase(id)

func take_near(at: Vector3, radius: float, count: int) -> PackedInt32Array:
	var taken := PackedInt32Array()
	for attempt in range(count):
		var target := -1
		var closest := radius * radius
		for index in range(poses.size()):
			var id := cookie_ids[index]
			if treasure_ids.has(id) or id == permit_id or id == first_gold_id:
				continue
			var distance := poses[index].origin.distance_squared_to(at + Vector3.UP * 0.8)
			if distance < closest and support.stacks[support.slot_for_id[id]].back() == id:
				target = index
				closest = distance
		if target < 0:
			break
		taken.append(_take_cookie(target))
	if not taken.is_empty():
		_settle_after_pickup()
	return taken
