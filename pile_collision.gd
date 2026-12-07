extends Node3D

const LAYER := 2
const CHUNK_SIZE := 4.0
const PILE_FOOTPRINT := Vector2(0.40, 0.40)
const MIN_BLOCK_HEIGHT := 0.22

var chunks := {}
var shapes := {}
var dirty := {}


func rebuild(support, positions: Array[Transform3D], present: Dictionary) -> void:
	for body in chunks.values():
		body.collision_layer = 0
		body.queue_free()
	chunks.clear()
	shapes.clear()
	dirty.clear()
	for slot in range(support.stacks.size()):
		if not support.stacks[slot].is_empty():
			_sync_slot(slot, support, positions, present)


func mark(slot: int) -> void:
	dirty[slot] = true


func flush(support, positions: Array[Transform3D], present: Dictionary) -> void:
	for slot in dirty:
		_sync_slot(slot, support, positions, present)
	dirty.clear()


func _sync_slot(slot: int, support, positions: Array[Transform3D], present: Dictionary) -> void:
	var stack: Array = support.stacks[slot]
	# Floor scatter is collectible through the pile's spatial index; it does
	# not need a player collider. Keep solid blocking only for the mound.
	if stack.size() <= 1:
		_disable_slot(slot)
		return
	var id: int = stack.back()
	var top_pose := positions[int(present[id])]
	var center: Vector3 = support.positions[slot]
	var moving_between_slots := top_pose.origin.distance_squared_to(Vector3(center.x, top_pose.origin.y, center.z)) > 0.065
	var base_height: float = support.heights[id] if moving_between_slots else top_pose.origin.y
	var height := maxf(0.025, base_height + support.upper[id])
	if height <= MIN_BLOCK_HEIGHT:
		_disable_slot(slot)
		return
	var collider: CollisionShape3D = shapes.get(slot)
	if collider == null:
		collider = CollisionShape3D.new()
		collider.shape = BoxShape3D.new()
		_chunk(support.positions[slot]).add_child(collider)
		shapes[slot] = collider
	collider.disabled = false
	collider.shape.size = Vector3(PILE_FOOTPRINT.x, height, PILE_FOOTPRINT.y)
	collider.position = Vector3(center.x, height * 0.5, center.z)


func _disable_slot(slot: int) -> void:
	var collider: CollisionShape3D = shapes.get(slot)
	if collider != null:
		collider.disabled = true


func _chunk(point: Vector3) -> StaticBody3D:
	var key := Vector2i(floori(point.x / CHUNK_SIZE), floori(point.z / CHUNK_SIZE))
	if not chunks.has(key):
		var body := StaticBody3D.new()
		body.collision_layer = LAYER
		body.collision_mask = 0
		add_child(body)
		chunks[key] = body
	return chunks[key]
