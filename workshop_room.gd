extends Node3D

const BENCH_POSITION := Vector3(4.6, 0, 8.15)
const CONVEYOR_AREA := Rect2(-18, -1.2, 11, 6.4)
const WEST_WALL := -33.0
const EAST_WALL := 42.0
const ROOM_WIDTH := 75.4
const ROOM_MIDDLE := 4.5
const ROOM_HEIGHT := 13.0
const ROOM_DEPTH := 40.4
const ROOM_CENTER_Z := 2.0
const REAR_WALL := -18.0


func _ready() -> void:
	var floor := _material("#655747")
	var grout := _material("#514538")
	var wall := _material("#728075")
	var trim := _material("#3f534a")
	var wood := _material("#80523b")
	var counter := _material("#b18a63")
	var beam := _material("#5a4335")
	_box(Vector3(ROOM_WIDTH, 0.30, ROOM_DEPTH), Vector3(ROOM_MIDDLE, -0.15, ROOM_CENTER_Z), floor, true)
	_box(Vector3(ROOM_WIDTH, 0.24, ROOM_DEPTH), Vector3(ROOM_MIDDLE, ROOM_HEIGHT + 0.06, ROOM_CENTER_Z), _material("#b9aa94"), true)
	for side in [-1.0, 1.0]:
		var x := WEST_WALL if side < 0.0 else EAST_WALL
		_box(Vector3(0.32, ROOM_HEIGHT, ROOM_DEPTH), Vector3(x, ROOM_HEIGHT * 0.5, ROOM_CENTER_Z), wall, true)
		_box(Vector3(ROOM_WIDTH, ROOM_HEIGHT, 0.32), Vector3(ROOM_MIDDLE, ROOM_HEIGHT * 0.5, ROOM_CENTER_Z + side * 20.0), wall, true)
		_box(Vector3(0.14, 0.22, ROOM_DEPTH - 0.65), Vector3(x - side * 0.22, 0.12, ROOM_CENTER_Z), trim)
		_box(Vector3(ROOM_WIDTH - 0.65, 0.22, 0.14), Vector3(ROOM_MIDDLE, 0.12, ROOM_CENTER_Z + side * 19.78), trim)
		_box(Vector3(0.10, 0.12, ROOM_DEPTH - 0.65), Vector3(x - side * 0.21, 1.15, ROOM_CENTER_Z), trim)
		_box(Vector3(ROOM_WIDTH - 0.65, 0.12, 0.10), Vector3(ROOM_MIDDLE, 1.15, ROOM_CENTER_Z + side * 19.79), trim)
	for offset in range(-17, 22):
		_box(Vector3(ROOM_WIDTH - 0.70, 0.008, 0.014), Vector3(ROOM_MIDDLE, 0.003, offset), grout)
	for offset in range(-32, 42):
		_box(Vector3(0.014, 0.008, ROOM_DEPTH - 0.7), Vector3(offset, 0.003, ROOM_CENTER_Z), grout)
	for x in range(-30, 42, 6):
		_box(Vector3(0.20, 0.24, ROOM_DEPTH - 0.6), Vector3(x, ROOM_HEIGHT - 0.23, ROOM_CENTER_Z), beam)
	for x in range(-27, 40, 6):
		_lamp(Vector3(x, ROOM_HEIGHT - 0.45, -9))
		_lamp(Vector3(x, ROOM_HEIGHT - 0.45, 3))
		_lamp(Vector3(x, ROOM_HEIGHT - 0.45, 16))
	_lamp(Vector3(-12.0, ROOM_HEIGHT - 0.45, -13.0))
	_mark_conveyor_area()
	_box(Vector3(6.2, 1.04, 1.28), Vector3(-2.3, 0.53, -16.9), wood, true)
	_box(Vector3(6.35, 0.13, 1.38), Vector3(-2.3, 1.05, -16.9), counter)
	for x in [-4.55, -3.45, -2.35, -1.25, -0.15, 0.65]:
		_box(Vector3(0.62, 0.68, 0.065), Vector3(x, 0.6, -16.23), beam)
		_box(Vector3(0.16, 0.045, 0.08), Vector3(x, 0.76, -16.18), counter)
	_sign("УПРАВЛЕНИЕ УЧЁТА БУДУЩЕГО", Vector3(-2.3, 3.0, -17.79), 0.0049)
	_sign("ПРИКАЗ № 0 · МАСТЕРСКУЮ ЗАКРЫТЬ", Vector3(-2.3, 2.48, -17.78), 0.0036)
	_sign("СКЛАД НЕУЧТЁННОГО БУДУЩЕГО", Vector3(20.8, 2.65, -17.77), 0.0068)
	_box(Vector3(3.10, 0.16, 1.30), Vector3(4.6, 1.01, 9.0), counter, true)
	for x in [3.29, 5.91]:
		_box(Vector3(0.15, 0.95, 1.08), Vector3(x, 0.48, 9.0), wood, true)
	_box(Vector3(0.51, 0.09, 0.34), Vector3(4.8, 1.14, 8.9), _material("#decaa1"))
	var bench_sign := _sign("МАСТЕРСКАЯ  [E]", Vector3(4.6, 1.92, 9.71), 0.0038)
	bench_sign.rotation.y = PI
	_box(Vector3(2.8, 0.56, 0.12), Vector3(4.6, 1.92, 9.80), beam)
	var pane := _material("#aec6bb")
	pane.emission_enabled = true
	pane.emission = Color("#779b97")
	pane.emission_energy_multiplier = 0.40
	_box(Vector3(3.35, 2.1, 0.09), Vector3(4.48, 2.67, -17.79), beam)
	for x in [3.72, 5.24]:
		for y in [2.205, 3.13]:
			_box(Vector3(1.39, 0.81, 0.10), Vector3(x, y, -17.73), pane)


func _mark_conveyor_area() -> void:
	var stripe := _material("#c5a366")
	var size := CONVEYOR_AREA.size
	var center := CONVEYOR_AREA.get_center()
	for side in [-1.0, 1.0]:
		_box(Vector3(size.x, 0.01, 0.055), Vector3(center.x, 0.010, center.y + side * size.y * 0.5), stripe)
		_box(Vector3(0.055, 0.01, size.y), Vector3(center.x + side * size.x * 0.5, 0.010, center.y), stripe)
	var sign := _sign("ПРОИЗВОДСТВЕННЫЙ СКЛАД", Vector3(WEST_WALL + 0.20, 2.25, 0), 0.010)
	sign.rotation.y = PI * 0.5


func _material(tint: String) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = Color(tint)
	result.roughness = 0.88
	return result


func _box(size: Vector3, at: Vector3, material: Material, solid: bool = false) -> void:
	var geometry := BoxMesh.new()
	geometry.size = size
	var mesh := MeshInstance3D.new()
	mesh.mesh = geometry
	mesh.material_override = material
	mesh.position = at
	add_child(mesh)
	if solid:
		var body := StaticBody3D.new()
		body.position = at
		var collider := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		collider.shape = shape
		body.add_child(collider)
		add_child(body)


func _lamp(at: Vector3) -> void:
	var lamp := _material("#ffe0ab")
	lamp.emission_enabled = true
	lamp.emission = Color("#f7bb72")
	lamp.emission_energy_multiplier = 0.55
	_box(Vector3(1.85, 0.14, 0.46), at, lamp)
	var light := OmniLight3D.new()
	light.position = at + Vector3.DOWN * 0.35
	light.light_color = Color("#ffe2b9")
	light.light_energy = 2.8
	light.omni_range = 19.0
	add_child(light)


func _sign(value: String, at: Vector3, scale_factor: float) -> Label3D:
	var sign := Label3D.new()
	sign.text = value
	sign.position = at
	sign.font_size = 96
	sign.pixel_size = scale_factor
	sign.modulate = Color("#eedaba")
	sign.outline_size = 0
	add_child(sign)
	return sign
