extends RefCounted

# Dense overlapping footprints hide support columns. Layer offsets and full
# yaw variation break all visible alignment; support slots are internal only.
const LAYOUT_VERSION := 5
const STEP := Vector2(0.235, 0.215)
const MOUND_CENTER := Vector2(4.5, -4.4)
const MOUND_RADIUS := Vector2(36.0, 12.0)
const CONTACT := 0.001

var positions: Array[Vector3] = []
var slot_yaw := PackedFloat32Array()
var poses: Array[Transform3D] = []
var lower := PackedFloat32Array()
var upper := PackedFloat32Array()
var variations: Array[Basis] = []
var bounds: Array[Vector2] = []
var ground_variations: Array[Basis] = []
var ground_bounds: Array[Vector2] = []
var slot_for_id := PackedInt32Array()
var cookie_priority := PackedInt32Array()
var heights := PackedFloat32Array()
var stacks: Array[Array] = []
var dirty := {}
var cells := {}
var slot_cells := {}
var relocations := {}
var rolled := PackedInt32Array()
var affected := PackedInt32Array()


func set_mesh(mesh: Mesh) -> void:
	var vertices: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var rng := RandomNumberGenerator.new()
	rng.seed = 917031
	for index in range(96):
		var tilt := 0.85 if index % 5 == 0 else 0.52
		var angle := Vector3(rng.randf_range(-tilt, tilt), 0, rng.randf_range(-tilt, tilt))
		var basis := Basis.from_euler(angle)
		var interval := Vector2(INF, -INF)
		for vertex in vertices:
			var height := (basis * vertex).y
			interval = Vector2(minf(interval.x, height), maxf(interval.y, height))
		variations.append(basis)
		bounds.append(interval)
		# Loose cookies rest on their broad underside, with only a slight tilt.
		var ground_basis := Basis.from_euler(Vector3(rng.randf_range(-0.035, 0.035), 0, rng.randf_range(-0.035, 0.035)))
		var ground_interval := Vector2(INF, -INF)
		for vertex in vertices:
			var ground_height := (ground_basis * vertex).y
			ground_interval.x = minf(ground_interval.x, ground_height)
			ground_interval.y = maxf(ground_interval.y, ground_height)
		ground_variations.append(ground_basis)
		ground_bounds.append(ground_interval)


func build(ids: PackedInt32Array, size: int,
		treasures: PackedInt32Array, sites: Array[Vector3], saved_rolls: Dictionary) -> void:
	var restored := saved_rolls.duplicate()
	positions.clear()
	slot_yaw.clear()
	stacks.clear()
	dirty.clear()
	cells.clear()
	slot_cells.clear()
	relocations.clear()
	rolled.clear()
	affected.clear()
	slot_for_id.resize(size)
	cookie_priority.resize(size)
	heights.resize(size)
	poses.resize(size)
	lower.resize(size)
	upper.resize(size)
	var spill_rng := RandomNumberGenerator.new()
	spill_rng.seed = 63019
	for id in range(26):
		var point := Vector3(spill_rng.randf_range(-6.5, 8.0), 0, spill_rng.randf_range(5.5, 7.1))
		var slot := _make_slot(point, float(id) * 1.35)
		_assign(id, slot, 0)
	_fill_mound(size - 26)
	for index in range(treasures.size()):
		_relocate(treasures[index], sites[index], treasures)
	for slot in range(positions.size()):
		var cell := _cell(positions[slot])
		if not slot_cells.has(cell):
			slot_cells[cell] = []
		slot_cells[cell].append(slot)
	for id: int in ids:
		if restored.has(id):
			var placement: Vector2i = restored[id]
			if placement.x >= 0 and placement.x < positions.size():
				_assign(id, placement.x, placement.y)
				relocations[id] = placement
	for id in range(size):
		var point := _prepare_pose(id)
		var cell := _cell(point)
		if not cells.has(cell):
			cells[cell] = []
		cells[cell].append(id)
	var order: Array[int] = []
	order.assign(ids)
	order.sort_custom(func(a: int, b: int) -> bool:
		return cookie_priority[a] < cookie_priority[b] or (cookie_priority[a] == cookie_priority[b] and a < b))
	for id in order:
		var slot := slot_for_id[id]
		var surface := 0.0
		if not stacks[slot].is_empty():
			var previous: int = stacks[slot].back()
			surface = heights[previous] + upper[previous]
		if stacks[slot].is_empty():
			_prepare_pose(id, true)
		stacks[slot].append(id)
		heights[id] = surface - lower[id] + CONTACT


func _fill_mound(count: int) -> void:
	var slots := PackedInt32Array()
	var scores := PackedFloat32Array()
	var rows := floori(MOUND_RADIUS.y / STEP.y)
	var columns := floori(MOUND_RADIUS.x / STEP.x)
	for row in range(-rows, rows + 1):
		for column in range(-columns, columns + 1):
			var point := Vector2((column + (0.5 if posmod(row, 2) == 1 else 0.0)) * STEP.x, row * STEP.y)
			var normalized := point / MOUND_RADIUS
			# Rounded rectangular footprint spreads stock toward all four walls.
			var radial := sqrt(pow(normalized.x, 4) + pow(normalized.y, 4))
			if radial > 1.0:
				continue
			var room_point := point + MOUND_CENTER
			# Keep the entrance/workbench aisle and the conveyor installation clear.
			if room_point.y > 6.9 or room_point.y < -15.4:
				continue
			if room_point.x > -18.0 and room_point.x < -7.0 and room_point.y > -1.2 and room_point.y < 5.2:
				continue
			if room_point.x > -9.0 and room_point.x < -7.0 and room_point.y >= 5.2:
				continue
			var seed_value := posmod(row * 97367 + column * 19213, 101)
			point += Vector2(sin(seed_value * 2.4), cos(seed_value * 5.1)) * 0.058
			var waves := sin(point.x * 0.62) * cos(point.y * 0.81)
			# All cleared areas need a sloped shore, not just the entrance.
			# A shared distance field also removes thin towers between two aisles.
			var shore := maxf(0.0, 1.0 - _clearance(room_point) / 4.5)
			# A cone-like envelope reaches floor level gradually, instead of
			# filling the entire footprint with tall equal-height towers.
			scores.append(maxf(sqrt(radial) * 26.0, shore * 50.0) + waves * 0.48 + sin(seed_value * 3.19) * 0.40)
			point += MOUND_CENTER
			slots.append(_make_slot(Vector3(point.x, 0, point.y), sin(seed_value * 3.17) * 0.13))
	var order: Array[Vector3] = []
	var levels := ceili(float(count) / slots.size()) + 28
	for layer in range(levels):
		for index in range(slots.size()):
			order.append(Vector3(layer + scores[index], slots[index], layer))
	order.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.x < b.x or (a.x == b.x and a.y < b.y))
	for index in range(count):
		_assign(26 + index, int(order[index].y), int(order[index].z))


func _clearance(point: Vector2) -> float:
	var distance := minf(6.9 - point.y, point.y + 15.4)
	for area in [Rect2(-18.0, -1.2, 11.0, 6.4), Rect2(-9.0, 5.2, 2.0, 1.7)]:
		var closest := Vector2(clampf(point.x, area.position.x, area.end.x), clampf(point.y, area.position.y, area.end.y))
		distance = minf(distance, point.distance_to(closest))
	return maxf(0.0, distance)


func _make_slot(point: Vector3, yaw: float) -> int:
	var slot := positions.size()
	positions.append(point)
	slot_yaw.append(yaw)
	stacks.append([])
	return slot


func _assign(id: int, slot: int, layer: int) -> void:
	slot_for_id[id] = slot
	cookie_priority[id] = layer


func _relocate(id: int, site: Vector3, treasures: PackedInt32Array) -> void:
	var closest := -1
	var best := INF
	for candidate in range(26, slot_for_id.size()):
		if treasures.has(candidate):
			continue
		var slot := slot_for_id[candidate]
		var point := positions[slot]
		point.y = 0.055 + 0.16 * cookie_priority[candidate]
		var distance := point.distance_squared_to(site)
		if distance < best:
			best = distance
			closest = candidate
	if closest >= 0:
		var swap_slot := slot_for_id[id]
		var swap_layer := cookie_priority[id]
		_assign(id, slot_for_id[closest], cookie_priority[closest])
		_assign(closest, swap_slot, swap_layer)


func _prepare_pose(id: int, on_floor: bool = false) -> Vector3:
	var slot := slot_for_id[id]
	var point := positions[slot]
	# Separate random streams avoid correlated angles, sizes and offsets.
	# Seed by ID so orientation and contact bounds also survive rolling.
	var rng := RandomNumberGenerator.new()
	rng.seed = id * 104729 + 33017
	point += Vector3(rng.randf_range(-0.10, 0.10), 0, rng.randf_range(-0.10, 0.10))
	var variant := rng.randi_range(0, variations.size() - 1)
	var size := rng.randf_range(0.265, 0.33)
	var yaw := rng.randf_range(0.0, TAU)
	var tilt := ground_variations[variant] if on_floor else variations[variant]
	var interval := ground_bounds[variant] if on_floor else bounds[variant]
	var basis := (Basis(Vector3.UP, yaw) * tilt).scaled(Vector3.ONE * size)
	lower[id] = interval.x * size
	upper[id] = interval.y * size
	poses[id] = Transform3D(basis, point)
	return point


func pose(id: int) -> Transform3D:
	var transform := poses[id]
	var point := transform.origin
	point.y = heights[id]
	transform.origin = point
	return transform


func remove(id: int) -> void:
	var slot := slot_for_id[id]
	stacks[slot].erase(id)
	relocations.erase(id)
	dirty[slot] = true


func settle() -> PackedInt32Array:
	var moved := {}
	rolled.clear()
	affected.clear()
	var unstable: Array[int] = []
	for slot: int in dirty:
		var surface := 0.0
		for id: int in stacks[slot]:
			var old_basis := poses[id].basis
			_prepare_pose(id, surface == 0.0)
			var height := surface - lower[id] + CONTACT
			surface = height + upper[id]
			if not is_equal_approx(height, heights[id]) or not old_basis.is_equal_approx(poses[id].basis):
				heights[id] = height
				moved[id] = true
		unstable.append(slot)
		unstable.append_array(_neighbors(slot))
		affected.append(slot)
	dirty.clear()
	# Revisit source and destination after every roll: removing a bottom
	# cookie can release several neighboring layers, with bounded work.
	var cursor := 0
	var budget := 160
	while cursor < unstable.size() and budget > 0:
		var slot := unstable[cursor]
		cursor += 1
		if _roll_top(slot):
			budget -= 1
			var id: int = stacks[affected[affected.size() - 1]].back()
			moved[id] = true
			unstable.append(slot)
			unstable.append(slot_for_id[id])
			unstable.append_array(_neighbors(slot))
	var result := PackedInt32Array()
	for id: int in moved:
		result.append(id)
	return result


func _neighbors(slot: int) -> Array[int]:
	var result: Array[int] = []
	var cell := _cell(positions[slot])
	for x in range(cell.x - 1, cell.x + 2):
		for z in range(cell.y - 1, cell.y + 2):
			for neighbor: int in slot_cells.get(Vector2i(x, z), []):
				if neighbor != slot and positions[slot].distance_to(positions[neighbor]) <= 0.96:
					result.append(neighbor)
	return result


func _cell(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x), floori(point.z))


func _surface(slot: int) -> float:
	if stacks[slot].is_empty():
		return 0.0
	var top: int = stacks[slot].back()
	return heights[top] + upper[top]


func _roll_top(slot: int) -> bool:
	if stacks[slot].is_empty():
		return false
	var id: int = stacks[slot].back()
	var from := positions[slot]
	var cell := _cell(from)
	var base := heights[id] + lower[id]
	var lowest := base
	var target := -1
	for x in range(cell.x - 1, cell.x + 2):
		for z in range(cell.y - 1, cell.y + 2):
			for neighbor: int in slot_cells.get(Vector2i(x, z), []):
				if neighbor == slot:
					continue
				var distance := from.distance_to(positions[neighbor])
				if distance > 0.96:
					continue
				var height := _surface(neighbor)
				if base - height > 0.025 + distance * 0.12 and height < lowest:
					target = neighbor
					lowest = height
	if target < 0:
		return false
	var old_cell := _cell(poses[id].origin)
	cells[old_cell].erase(id)
	stacks[slot].pop_back()
	var order := 0 if stacks[target].is_empty() else cookie_priority[stacks[target].back()] + 1
	_assign(id, target, order)
	var new_cell := _cell(_prepare_pose(id, stacks[target].is_empty()))
	heights[id] = lowest - lower[id] + CONTACT
	stacks[target].append(id)
	if not cells.has(new_cell):
		cells[new_cell] = []
	cells[new_cell].append(id)
	relocations[id] = Vector2i(target, order)
	if not rolled.has(id):
		rolled.append(id)
	affected.append(slot)
	affected.append(target)

	return true


func append_supply(count: int) -> PackedInt32Array:
	var start := slot_for_id.size()
	var size := start + count
	slot_for_id.resize(size)
	cookie_priority.resize(size)
	heights.resize(size)
	poses.resize(size)
	lower.resize(size)
	upper.resize(size)
	var rng := RandomNumberGenerator.new()
	rng.seed = start * 4799 + 7133
	var slots: Array[int] = []
	for slot in range(26, positions.size()):
		var offset := Vector2(positions[slot].x, positions[slot].z) - MOUND_CENTER
		if (offset / MOUND_RADIUS).length_squared() < 0.36:
			slots.append(slot)
	var added := PackedInt32Array()
	for id in range(start, size):
		var slot := slots[rng.randi_range(0, slots.size() - 1)]
		var surface := _surface(slot)
		var order := 0 if stacks[slot].is_empty() else cookie_priority[stacks[slot].back()] + 1
		_assign(id, slot, order)
		var cell := _cell(_prepare_pose(id, stacks[slot].is_empty()))
		heights[id] = surface - lower[id] + CONTACT
		stacks[slot].append(id)
		if not cells.has(cell):
			cells[cell] = []
		cells[cell].append(id)
		relocations[id] = Vector2i(slot, order)
		added.append(id)
	return added


func near_cells(from: Vector3, to: Vector3) -> Array[int]:
	var candidates: Array[int] = []
	var x_start := floori(minf(from.x, to.x) - 0.35)
	var x_end := floori(maxf(from.x, to.x) + 0.35)
	var z_start := floori(minf(from.z, to.z) - 0.35)
	var z_end := floori(maxf(from.z, to.z) + 0.35)
	for x in range(x_start, x_end + 1):
		for z in range(z_start, z_end + 1):
			var cell := Vector2i(x, z)
			if cells.has(cell):
				candidates.append_array(cells[cell])
	return candidates
