extends Node3D

const State = preload("res://fortune_state.gd")
const LOCATION := Vector3(-12.4, 2.35, -17.68)
const COLUMNS := 27
const SPACING := Vector2(0.42, 0.38)
const CARD := Vector2(0.35, 0.29)
const INTERACT_DISTANCE := 2.8

var slots: Array[MeshInstance3D] = []
var pins: Array[MeshInstance3D] = []
var header: Label3D
var tally: Label3D
var empty_material: StandardMaterial3D
var note_materials: Array[StandardMaterial3D] = []
var displayed := PackedInt32Array()
var rarity_materials: Array[StandardMaterial3D] = []


func _ready() -> void:
	position = LOCATION
	_box(Vector3(11.68, 3.24, 0.14), Vector3.ZERO, _material("#573e2e"))
	_box(Vector3(11.49, 3.05, 0.075), Vector3(0, 0, 0.077), _material("#987653"))
	empty_material = _material("#805f44")
	var pin_material := _material("#876538")
	note_materials = [_material("#f2dfb3"), _material("#cecfa1"),
		_material("#ddad93"), _material("#efbd55")]
	rarity_materials = [_material("#f2dfb3"), _material("#b6d9c9"), _material("#c8b1e8")]
	header = _label(Vector3(0, 1.88, 0.08), "СТЕНА ПРЕДСКАЗАНИЙ", 0.0057)
	tally = _label(Vector3(0, -1.83, 0.08), "", 0.0038)
	for id in range(State.NOTE_COUNT):
		var point := _slot_position(id)
		var slot := _box(Vector3(CARD.x, CARD.y, 0.027), point, empty_material)
		slots.append(slot)
		var pin := _box(Vector3(0.041, 0.043, 0.038),
			point + Vector3(0, CARD.y * 0.34, 0.025), pin_material)
		pin.hide()
		pins.append(pin)


func sync(discovered: PackedInt32Array, mounted: PackedInt32Array) -> void:
	tally.text = "На стене %d / %d   ·   С собой %d" % [
		mounted.size(), State.NOTE_COUNT, discovered.size() - mounted.size()]
	if displayed == mounted:
		return
	displayed = mounted.duplicate()
	for id in range(slots.size()):
		var placed := mounted.has(id)
		if placed:
			var note := State.note_details(id)
			slots[id].material_override = rarity_materials[State.note_rarity(id)] if note["kind"] == State.Kind.NORMAL else note_materials[note["kind"]]
		else:
			slots[id].material_override = empty_material
		pins[id].visible = placed


func nearby(view: Camera3D) -> bool:
	var local := to_local(view.global_position)
	return local.z >= 0.0 and local.z <= INTERACT_DISTANCE and absf(local.x) <= 6.2


func aimed_card(view: Camera3D, mounted: PackedInt32Array) -> int:
	if not nearby(view):
		return -1
	var origin := to_local(view.global_position)
	var direction := global_basis.inverse() * -view.global_basis.z
	if direction.z >= -0.001:
		return -1
	var distance := (0.145 - origin.z) / direction.z
	if distance < 0.0 or distance > INTERACT_DISTANCE + 1.1:
		return -1
	var hit := origin + direction * distance
	var column := roundi(hit.x / SPACING.x + 13.0)
	var row := roundi(3.5 - hit.y / SPACING.y)
	var id := row * COLUMNS + column
	if column < 0 or column >= COLUMNS or row < 0 or id >= State.NOTE_COUNT or not mounted.has(id):
		return -1
	var center := _slot_position(id)
	if absf(hit.x - center.x) <= CARD.x * 0.5 and absf(hit.y - center.y) <= CARD.y * 0.5:
		return id
	return -1


func _slot_position(id: int) -> Vector3:
	return Vector3((id % COLUMNS - 13) * SPACING.x, (3.5 - floori(float(id) / COLUMNS)) * SPACING.y, 0.135)


func _material(tint: String) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = Color(tint)
	result.roughness = 0.92
	return result


func _box(size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var geometry := BoxMesh.new()
	geometry.size = size
	var mesh := MeshInstance3D.new()
	mesh.mesh = geometry
	mesh.material_override = material
	mesh.position = at
	add_child(mesh)
	return mesh


func _label(at: Vector3, value: String, scale_factor: float) -> Label3D:
	var label := Label3D.new()
	label.position = at
	label.text = value
	label.font_size = 78
	label.pixel_size = scale_factor
	label.modulate = Color("#fff0cd")
	label.outline_size = 3
	add_child(label)
	return label
