extends Node3D

const Catalog = preload("res://workshop_knowledge.gd")
const State = preload("res://fortune_state.gd")
const TYPES := [6, 7, 8, 9, 10]
const FILTERS := ["Пустышки", "Предсказания", "Бафы", "Проклятия", "Золото", "Знания"]
const KIND_ORDER := [4, 0, 1, 2, 3, 5]
const COSTS := {6: 40, 7: 350, 8: 600, 9: 1400, 10: 45}
const NAMES := {6: "Конвейер", 7: "Разрушитель", 8: "Сортировщик", 9: "Заборщик", 10: "Накопитель"}
var modules: Array = []
var visuals: Array[Node3D] = []
var timer := 0.0

static func direction(turn: int) -> Vector3:
	return [Vector3.FORWARD, Vector3.LEFT, Vector3.BACK, Vector3.RIGHT][posmod(turn, 4)]

static func snap(at: Vector3) -> Vector3:
	return Vector3(snappedf(at.x, 2.0), 0, snappedf(at.z, 2.0))

func at_position(at: Vector3) -> int:
	for index in range(modules.size()):
		if modules[index]["position"].distance_squared_to(at) < 0.04:
			return index
	return -1

func nearby(at: Vector3) -> int:
	var closest := -1
	var distance := 2.8 * 2.8
	for index in range(modules.size()):
		var d: float = modules[index]["position"].distance_squared_to(at)
		if d < distance:
			distance = d
			closest = index
	return closest

func placement_reason(at: Vector3, player_position: Vector3) -> String:
	if at.x < -31 or at.x > 40 or at.z < -16 or at.z > 20:
		return "За пределами склада"
	if at.distance_to(player_position) > 7.0:
		return "Подойди ближе к месту установки"
	if Vector2(at.x - player_position.x, at.z - player_position.z).length() < 1.45:
		return "Отойди от места установки"
	if at_position(at) >= 0:
		return "Место занято устройством"
	if is_inside_tree():
		var shape := BoxShape3D.new()
		shape.size = Vector3(1.82, 1.7, 1.82)
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = shape
		query.transform.origin = at + Vector3.UP * 0.94
		query.collision_mask = 3
		if not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
			return "Освободи место: печенье или препятствие"
	return ""

func place(type: int, at: Vector3, turn: int, progress, total: int, player_position: Vector3) -> bool:
	if not TYPES.has(type) or not progress.knows(type) or progress.balance(total) < COSTS[type]:
		return false
	at = snap(at)
	if not placement_reason(at, player_position).is_empty():
		return false
	progress.upgrade_spent += COSTS[type]
	modules.append({"type": type, "position": at, "turn": posmod(turn, 4), "filter": 0, "ids": PackedInt32Array()})
	_make_visual(modules.back())
	return true

func restore(data: Array) -> void:
	modules = data.duplicate(true)
	for node in visuals:
		node.free()
	visuals.clear()
	for module in modules:
		_make_visual(module)

func capacity(index: int) -> int:
	return 128 if modules[index]["type"] == Catalog.Id.RECEIVER else 8

func contains_cookie(id: int) -> bool:
	for module in modules:
		if module["ids"].has(id):
			return true
	return false

func count_cookies() -> int:
	var count := 0
	for module in modules:
		count += module["ids"].size()
	return count

func label(index: int) -> String:
	var module: Dictionary = modules[index]
	var text := "%s · %d/%d" % [NAMES[module["type"]], module["ids"].size(), capacity(index)]
	if module["type"] == Catalog.Id.SORTER:
		text += " · направо: " + FILTERS[module["filter"]]
	return text

func cycle_filter(index: int) -> void:
	if modules[index]["type"] == Catalog.Id.SORTER:
		modules[index]["filter"] = (int(modules[index]["filter"]) + 1) % FILTERS.size()
	_sync_labels()

func load_cookies(index: int, ids: PackedInt32Array) -> PackedInt32Array:
	var room := maxi(0, capacity(index) - modules[index]["ids"].size())
	modules[index]["ids"].append_array(ids.slice(0, room))
	_sync_labels()
	return ids.slice(room)

func take_cookies(index: int, count: int) -> PackedInt32Array:
	var ids: PackedInt32Array = modules[index]["ids"].slice(0, count)
	modules[index]["ids"] = modules[index]["ids"].slice(ids.size())
	_sync_labels()
	return ids

func dismantle(index: int, progress) -> bool:
	if not modules[index]["ids"].is_empty():
		return false
	progress.upgrade_spent = maxi(0, progress.upgrade_spent - int(COSTS[modules[index]["type"]]))
	modules.remove_at(index)
	visuals[index].free()
	visuals.remove_at(index)
	return true

# Each tick moves at most one cell. Full/disconnected outputs retain their cookie.
func step(game) -> void:
	var ready: Array = []
	for module in modules:
		ready.append(module["ids"].duplicate())
	var changed := false
	for index in range(modules.size()):
		var module: Dictionary = modules[index]
		if module["type"] == Catalog.Id.AUTOFEED and module["ids"].size() < capacity(index):
			var pulled: PackedInt32Array = game.world.take_near(module["position"], 3.2, 1)
			module["ids"].append_array(pulled)
			changed = changed or not pulled.is_empty()
		if ready[index].is_empty():
			continue
		var id: int = ready[index][0]
		if module["type"] == Catalog.Id.SORTER and not game.state.factory_scanned.has(id):
			game.state.factory_scanned[id] = true
			game.state.inspected += 1
			changed = true
			if game.state.batch == 2 and not game.state.has_gold_source(0) and not game.state.sort_gold_emitted and game.state.inspected >= State.SORT_GOLD_AT:
				# Mark the inspected physical cookie; never conjure a second ID.
				game.state.first_gold_cookie = id
				game.world.first_gold_id = id
				game.state.sort_gold_emitted = true
		if module["type"] == Catalog.Id.MACHINE_PRESS:
			module["ids"].remove_at(0)
			game.state.workshop.line_processed += 1
			var result: Dictionary = game._crack_stock(PackedInt32Array([id]), false)
			game._show_reward(result["best"])
			changed = true
			continue
		var output := direction(module["turn"])
		if module["type"] == Catalog.Id.SORTER and game.state.contents_kind(id) == KIND_ORDER[module["filter"]]:
			output = output.rotated(Vector3.UP, -PI * 0.5)
		var destination := at_position(module["position"] + output * 2.0)
		if destination < 0 or destination == index or modules[destination]["ids"].size() >= capacity(destination):
			continue
		# Destination accepts from the rear or either side, never against its output.
		if direction(modules[destination]["turn"]).dot(output) < -0.5:
			continue
		module["ids"].remove_at(0)
		modules[destination]["ids"].append(id)
		changed = true
	if changed:
		game._resolve_falls()
		game._request_save()
		game._refresh_interface()
		game._show_delivery_ending()
	_sync_labels()

func tick(delta: float, game) -> void:
	timer -= delta
	if timer <= 0:
		timer = 0.65
		step(game)

func _box(parent: Node3D, size: Vector3, at: Vector3, color: String) -> void:
	var mesh := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = size
	mesh.mesh = shape
	mesh.position = at
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(color)
	mesh.material_override = material
	parent.add_child(mesh)

func _make_visual(module: Dictionary) -> void:
	var node := StaticBody3D.new()
	node.position = module["position"]
	node.rotation.y = module["turn"] * PI * 0.5
	add_child(node)
	visuals.append(node)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.78, 0.85, 1.78)
	collision.shape = shape
	collision.position.y = 0.48
	node.add_child(collision)
	_box(node, Vector3(1.78, 0.16, 1.78), Vector3(0, 0.72, 0), "#485d60")
	_box(node, Vector3(1.45, 0.08, 1.74), Vector3(0, 0.84, 0), "#334444")
	for x in [-0.7, 0.7]:
		_box(node, Vector3(0.10, 0.65, 0.12), Vector3(x, 0.35, 0.55), "#9c7950")
		_box(node, Vector3(0.10, 0.65, 0.12), Vector3(x, 0.35, -0.55), "#9c7950")
	for z in [-0.6, -0.2, 0.2, 0.6]:
		_box(node, Vector3(1.32, 0.025, 0.04), Vector3(0, 0.89, z), "#899c91")
	var type: int = module["type"]
	if type == Catalog.Id.MACHINE_PRESS:
		for x in [-0.64, 0.64]:
			_box(node, Vector3(0.16, 1.1, 0.24), Vector3(x, 1.34, 0), "#bd7546")
		_box(node, Vector3(1.4, 0.25, 0.78), Vector3(0, 1.85, 0), "#bd7546")
		_box(node, Vector3(1.03, 0.3, 0.65), Vector3(0, 1.2, 0), "#a4b2af")
	elif type == Catalog.Id.RECEIVER:
		for x in [-0.8, 0.8]:
			_box(node, Vector3(0.12, 0.65, 1.8), Vector3(x, 1.15, 0), "#ae8552")
		_box(node, Vector3(1.6, 0.65, 0.12), Vector3(0, 1.15, -0.8), "#ae8552")
	elif type == Catalog.Id.SORTER:
		_box(node, Vector3(0.13, 0.65, 1.3), Vector3(-0.76, 1.15, 0), "#5aa9b5")
		_box(node, Vector3(1.6, 0.10, 0.25), Vector3(0, 1.47, 0), "#5aa9b5")
	elif type == Catalog.Id.AUTOFEED:
		_box(node, Vector3(1.5, 0.4, 0.65), Vector3(0, 1.08, 0.6), "#c99a58")
	var arrow := Label3D.new()
	arrow.text = "↑"
	arrow.font_size = 100
	arrow.pixel_size = 0.006
	arrow.rotation.x = -PI * 0.5
	arrow.position = Vector3(0, 0.91, -0.35)
	node.add_child(arrow)
	if type == Catalog.Id.SORTER:
		var side_arrow := Label3D.new()
		side_arrow.text = "→"
		side_arrow.font_size = 100
		side_arrow.pixel_size = 0.006
		side_arrow.modulate = Color("#7cdddf")
		side_arrow.rotation.x = -PI * 0.5
		side_arrow.position = Vector3(0.48, 0.93, 0.28)
		node.add_child(side_arrow)
	var tag := Label3D.new()
	tag.name = "Status"
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position.y = 2.18
	tag.font_size = 30
	tag.pixel_size = 0.005
	tag.visible = false
	node.add_child(tag)
	var cookie := MeshInstance3D.new()
	cookie.name = "Cookie"
	cookie.mesh = preload("res://cookie_assets.gd").meshes()["whole"]
	cookie.scale = Vector3.ONE * 0.42
	cookie.position = Vector3(0.25, 0.98, 0.25)
	node.add_child(cookie)
	_sync_labels()

func _sync_labels() -> void:
	for index in range(visuals.size()):
		visuals[index].get_node("Status").text = label(index)
		visuals[index].get_node("Cookie").visible = not modules[index]["ids"].is_empty()


func _process(_delta: float) -> void:
	var phase := fmod(Time.get_ticks_msec() / 650.0, 1.0)
	for index in range(visuals.size()):
		var cookie := visuals[index].get_node("Cookie") as MeshInstance3D
		if modules[index]["type"] == Catalog.Id.CONVEYOR:
			cookie.position.z = 0.68 - phase * 1.36

func show_focus(index: int) -> void:
	for current in range(visuals.size()):
		visuals[current].get_node("Status").visible = current == index
