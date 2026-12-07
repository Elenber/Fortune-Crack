extends Node3D

const Catalog = preload("res://workshop_knowledge.gd")
const Line = preload("res://conveyor_line.gd")
var hammer := Node3D.new()
var ghost := MeshInstance3D.new()
var marker := Label3D.new()
var arrow := Label3D.new()
var material := StandardMaterial3D.new()
var selected := Catalog.Id.CONVEYOR
var swing := 0.0

func attach(view_camera: Camera3D) -> void:
	camera = view_camera
	camera.add_child(hammer)
	hammer.position = Vector3(0.39, -0.33, -0.69)
	hammer.rotation = Vector3(-0.2, 0.1, -0.23)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("#965d35")
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color("#829ba5")
	steel.metallic = 0.7
	steel.roughness = 0.3
	var grip := StandardMaterial3D.new()
	grip.albedo_color = Color("#d08b49")
	_box(hammer, Vector3(0.045, 0.43, 0.045), Vector3.ZERO, wood)
	_box(hammer, Vector3(0.065, 0.20, 0.063), Vector3(0, -0.12, 0), grip)
	_box(hammer, Vector3(0.30, 0.105, 0.115), Vector3(0, 0.21, 0), steel)
	_box(hammer, Vector3(0.075, 0.14, 0.14), Vector3(-0.13, 0.21, 0), steel)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.no_depth_test = false
	ghost.material_override = material
	ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ghost)
	arrow.text = "↑"
	arrow.font_size = 140
	arrow.pixel_size = 0.006
	arrow.rotation.x = -PI * 0.5
	arrow.position.y = 0.72
	arrow.no_depth_test = true
	ghost.add_child(arrow)
	marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	marker.font_size = 40
	marker.pixel_size = 0.004
	marker.position = Line.CONTROL_POINT + Vector3(0, 1.55, 0)
	add_child(marker)
	set_active(false)

func _box(parent: Node3D, size: Vector3, at: Vector3, surface: Material) -> void:
	var part := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	part.mesh = mesh
	part.material_override = surface
	part.position = at
	parent.add_child(part)

func set_active(active: bool) -> void:
	hammer.visible = active
	ghost.visible = active
	marker.visible = active

var turn := 0
var target := Vector3.ZERO
var target_valid := false
var camera: Camera3D
var network

func select(id: int) -> void:
	selected = id
	var mesh := BoxMesh.new()
	mesh.size = Vector3(1.8, 0.16 if id == Catalog.Id.CONVEYOR else 1.4, 1.8)
	arrow.position.y = mesh.size.y * 0.5 + 0.03
	ghost.mesh = mesh

func update_target() -> void:
	var ray := -camera.global_basis.z
	var point = Plane(Vector3.UP, 0).intersects_ray(camera.global_position, ray)
	target_valid = point != null
	if target_valid:
		target = network.snap(point)
	ghost.position = target + Vector3.UP * (0.8 if selected == Catalog.Id.CONVEYOR else 0.7)
	ghost.rotation.y = turn * PI * 0.5
	marker.position = target + Vector3.UP * 2.1

func blocked_reason(progress, total: int, player_position: Vector3) -> String:
	if not progress.knows(selected):
		return "Неизвестно · найди предсказание"
	if not target_valid:
		return "Наведи прицел на пол"
	if progress.balance(total) < network.COSTS[selected]:
		return "Нужно %d крошек" % network.COSTS[selected]
	return network.placement_reason(target, player_position)

func refresh(progress, total: int, player_position: Vector3) -> String:
	update_target()
	var reason := blocked_reason(progress, total, player_position)
	var color := Color("#6ce4b5") if reason.is_empty() else Color("#e89975")
	material.albedo_color = Color(color, 0.32)
	marker.modulate = color
	ghost.visible = target_valid
	marker.visible = false
	marker.text = "%s · %s\n%s" % [network.NAMES[selected], ["↑ Север", "← Запад", "↓ Юг", "→ Восток"][turn], "ЛКМ установить · R повернуть" if reason.is_empty() else reason]
	return "ЛКМ · %s · %d кр. · R поворот" % [network.NAMES[selected], network.COSTS[selected]] if reason.is_empty() else reason

func hit() -> void:
	swing = 1.0

func _process(delta: float) -> void:
	swing = maxf(0.0, swing - delta * 4.0)
	hammer.rotation.x = -0.2 - sin(swing * PI) * 0.9
