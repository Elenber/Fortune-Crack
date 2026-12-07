extends Node3D

const CONTROL_POINT := Vector3(-8.3, 0.0, 2.5)
const LOCATION := Vector3(-9.45, 0.0, 2.5)
const SLIDE_INTAKE := Vector3(-7.55, 0.24, 0.40)

var build := Node3D.new()
var press_unit := Node3D.new()
var feeder := Node3D.new()
var sorter := Node3D.new()
var wide_intake := Node3D.new()
var sorted_sample := MeshInstance3D.new()
var rollers: Array[MeshInstance3D] = []
var samples: Array[MeshInstance3D] = []
var plaque: Label3D
var flow := 0.0
var active := false
var visible_stage := -1
var press_sound := AudioStreamPlayer3D.new()


func _ready() -> void:
	position = LOCATION
	var paint := _material("#dfb566")
	_box(self, Vector3(1.2, 0.025, 0.96), Vector3(0.52, 0.015, 0), paint)
	add_child(build)
	build.add_child(press_unit)
	add_child(feeder)
	add_child(sorter)
	add_child(wide_intake)
	var steel := _material("#465b55")
	var rubber := _material("#2d3732")
	var brass := _material("#ad8150")
	var stripe := _material("#59675e")
	_box(build, Vector3(5.40, 0.24, 1.2), Vector3(-3.16, 0.66, 0), steel)
	_box(build, Vector3(5.20, 0.039, 0.93), Vector3(-3.16, 0.792, 0), rubber)
	for index in range(17):
		var slat := _box(build, Vector3(0.023, 0.022, 0.91), Vector3(0, 0.819, 0), stripe)
		rollers.append(slat)
	for x in [-0.9, -3.15, -5.48]:
		for z in [-0.46, 0.46]:
			_box(build, Vector3(0.13, 0.63, 0.14), Vector3(x, 0.32, z), steel)
	_box(build, Vector3(1.24, 0.12, 1.30), Vector3(-1, 1.13, 0), brass)
	_box(wide_intake, Vector3(1.55, 0.13, 2.42), Vector3(-0.52, 0.89, 0), brass)
	var chute := _box(wide_intake, Vector3(1.32, 0.12, 2.88), Vector3(0.70, 0.54, -1.05), steel)
	chute.rotation = Vector3(0.18, 2.29, 0)
	for side in [-1.0, 1.0]:
		var panel := _box(wide_intake, Vector3(1.59, 0.09, 0.64), Vector3(-0.52, 1.04, side * 1.43), steel)
		panel.rotation.x = side * 0.26
	for z in [-0.58, 0.58]:
		_box(build, Vector3(0.97, 0.35, 0.11), Vector3(-1, 1.31, z), brass)
		_box(press_unit, Vector3(1.15, 0.86, 0.19), Vector3(-4.22, 1.12, z), steel)
	_box(press_unit, Vector3(1.22, 0.24, 1.37), Vector3(-4.22, 1.65, 0), brass)
	_box(build, Vector3(0.84, 0.43, 1.03), Vector3(-6.16, 0.24, 0), brass)
	_box(feeder, Vector3(0.24, 1.64, 0.69), Vector3(-1.78, 0.84, -0.90), steel)
	_box(feeder, Vector3(0.35, 0.22, 1.0), Vector3(-1.54, 1.61, -0.47), brass)
	_box(feeder, Vector3(0.59, 0.28, 0.55), Vector3(-1.52, 1.46, -0.03), steel)
	var tray_tint := _material("#917d52")
	_box(sorter, Vector3(0.91, 0.12, 0.76), Vector3(-1.36, 0.71, 0.83), tray_tint)
	_box(sorter, Vector3(0.94, 0.15, 0.07), Vector3(-1.36, 0.80, 1.18), brass)
	_box(sorter, Vector3(0.08, 0.15, 0.72), Vector3(-0.94, 0.80, 0.83), brass)
	_box(sorter, Vector3(0.08, 0.15, 0.72), Vector3(-1.78, 0.80, 0.83), brass)
	sorter.add_child(sorted_sample)
	sorted_sample.position = Vector3(-1.37, 0.82, 0.88)
	sorted_sample.scale = Vector3.ONE * 0.32
	for x in [-1.2, -3.15, -5.13]:
		var collision := StaticBody3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(1.8, 1.12, 1.14)
		var collider := CollisionShape3D.new()
		collider.shape = shape
		collision.position = Vector3(x, 0.56, 0)
		collision.add_child(collider)
		build.add_child(collision)
		collision.process_mode = Node.PROCESS_MODE_DISABLED
	plaque = Label3D.new()
	plaque.position = Vector3(-1.70, 1.95, 0)
	plaque.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	plaque.font_size = 54
	plaque.pixel_size = 0.0035
	plaque.modulate = Color("#ffe9bc")
	add_child(plaque)
	press_sound.position = Vector3(-4.22, 1.15, 0)
	press_sound.max_distance = 12.0
	press_sound.volume_db = -12.0
	add_child(press_sound)
	_update_belt()


func add_samples(cookie_mesh: Mesh) -> void:
	var dough := cookie_mesh.surface_get_material(0)
	sorted_sample.mesh = cookie_mesh
	sorted_sample.material_override = dough
	for index in range(5):
		var piece := MeshInstance3D.new()
		piece.mesh = cookie_mesh
		piece.material_override = dough
		piece.scale = Vector3.ONE * 0.27
		piece.rotation.y = index * 1.7
		build.add_child(piece)
		samples.append(piece)


func nearby(point: Vector3) -> bool:
	return point.distance_squared_to(CONTROL_POINT) < 2.6 * 2.6


func sync(stage: int, text: String, is_active: bool, has_sorter: bool, tray_loaded: bool, widened: bool, press_installed: bool = true) -> void:
	if stage != visible_stage:
		visible_stage = stage
		build.visible = stage > 0
		feeder.visible = stage > 1
		for child in build.get_children():
			if child is StaticBody3D:
				child.process_mode = Node.PROCESS_MODE_INHERIT if stage > 0 else Node.PROCESS_MODE_DISABLED
	plaque.text = text
	press_unit.visible = press_installed
	sorter.visible = has_sorter and stage > 0
	wide_intake.visible = widened and stage > 0
	sorted_sample.visible = tray_loaded
	active = is_active
	for sample in samples:
		sample.visible = is_active


func play_press(stream: AudioStream) -> void:
	press_sound.stream = stream
	press_sound.play()


func _process(delta: float) -> void:
	if not active:
		return
	flow += delta * 1.2
	_update_belt()


func _update_belt() -> void:
	for index in range(rollers.size()):
		rollers[index].position.x = -0.61 - fposmod(index * 0.30 + flow, 5.11)
	for index in range(samples.size()):
		samples[index].position = Vector3(-0.93 - fposmod(index * 1.02 + flow, 5.10), 0.89, 0.08)


func _box(parent: Node3D, size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = size
	var part := MeshInstance3D.new()
	part.mesh = shape
	part.material_override = material
	part.position = at
	parent.add_child(part)
	return part


func _material(tint: String) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = Color(tint)
	result.roughness = 0.81
	return result
