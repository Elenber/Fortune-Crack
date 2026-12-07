extends Node3D

const Factory = preload("res://factory_network.gd")
const DevPanel = preload("res://development_panel.gd")
const ConstructionTool = preload("res://construction_tool.gd")
const KnowledgePage = preload("res://knowledge_page.gd")
const Catalog = preload("res://workshop_knowledge.gd")
const Content = preload("res://fortunes.gd")
const State = preload("res://fortune_state.gd")
const Audio = preload("res://crack_audio.gd")
const World = preload("res://cookie_pile.gd")
const Progress = preload("res://workshop_progress.gd")
const Player = preload("res://workshop_player.gd")
const Room = preload("res://workshop_room.gd")
const FortuneWall = preload("res://fortune_wall.gd")
const ConveyorLine = preload("res://conveyor_line.gd")


const LEGACY_CARRY_LIMIT := 30
const TRAY_LIMIT := 24
const BATCH_TARGETS: Array[int] = [90, 1600, 3600]
const PICK_INTERVAL := 0.14
const HELD_POINT := Vector3(0.30, -0.27, -0.77)
const CREAM := Color("#f8e7cb")
const MUTED := Color("#dbb895")
const GOLD := Color("#efbc5c")
const INK := Color("#38281d")
const DECREE := "Мастерскую закрывают задним числом. Отменить приказ можно предсказанием, выпущенным до вчера. Все доказательства запекли в печенье. В печенье спрятаны предсказания о твоих умениях. Найди знание, затем создай инструмент за крошки. Tab — мастерская."
const BATCH_BRIEFS: Array[String] = ["Опись будущего", "Проверка подлинности", "Обжалование закрытия"]

var state := State.new()
var world := World.new()
var player := Player.new()
var note_wall := FortuneWall.new()
var line := ConveyorLine.new()

var carry_model := MeshInstance3D.new()
var carry_material := StandardMaterial3D.new()
var audio := Audio.new()
var ui := CanvasLayer.new()
var font := SystemFont.new()
var serif := SystemFont.new()
var note_type: Label
var note_title: Label
var note_body: Label
var paper: Panel
var batch_label: Label
var batch_bar: ColorRect
var count_label: Label
var inventory: Label
var collection_label: Label
var guide: Label
var status: Label
var charge_bar: ColorRect
var crosshair: Label
var prompt: Label
var objective: Label
var collection_hud: Label
var workshop_controls: Array[Node] = []
var sound: Button
var tools: Array[Button] = []
var blueprint_labels: Array[Label] = []
var blueprint_tiles: Array[Array] = []
var research_goal: Label
var research_bar: ColorRect
var research_toast: Panel
var research_message: Label
var research_timer := 0.0
var research_queue: Array[String] = []
var findings_journal: RichTextLabel
var receiver_button: Button
var receiver_label: Label
var part_summary: Label
var skills: Array[Button] = []
var cards: Array[Button] = []
var held := false
var pending := false
var picking := false
var pick_pending := false
var pick_timer := 0.0
var workshop_open := false
var note_timer := 0.0
var windup := 0.0
var cooldown := 0.0
var impact_flash := 0.0
var muted := false
var save_warning := false
var save_pending := false
var save_timer := 0.0
var started_at := 0
var session_id := ""
var session_cracks := 0
var first_gold_session_crack := 0
var ten_logged := false
var line_timer := 0.0
var line_running := false
var main_menu := false
var run_started := false
var confirm_new := false
var menu_nodes: Array[Node] = []
var menu_message: Label
var continue_button: Button
var new_button: Button
var ending_shown := false
var knowledge_open := false
var construction_mode := false
var selected_build := Catalog.Id.CONVEYOR
var factory := Factory.new()
var dev_panel := DevPanel.new()
var debug_open := false
var debug_line_speed := 1.0
var builder := ConstructionTool.new()
var mode_label: Label
var knowledge_page := KnowledgePage.new()


func _ready() -> void:
	state.load_progress()
	started_at = Time.get_ticks_msec()
	session_id = str(Time.get_unix_time_from_system())
	add_child(Room.new())
	add_child(world)
	add_child(player)
	add_child(factory)
	factory.restore(state.factory_modules)
	builder.network = factory
	add_child(builder)
	builder.attach(player.view)
	builder.select(selected_build)
	add_child(note_wall)
	add_child(line)
	line.add_samples(world.hero_mesh)
	add_child(audio)
	if not state.has_layout:
		state.carried = mini(state.carried, LEGACY_CARRY_LIMIT)
		var layout := world.fresh_layout(World.PRODUCTION_PILE)
		# The old format stored a count, so restore those cookies from the floor.
		state.carried_ids = layout.slice(0, state.carried)
		state.remaining_ids = layout.slice(state.carried)
	elif state.stock_target > World.PRODUCTION_PILE:
		# Reduce the old base stock once, without touching carried/queued cookies
		# or quest items. Retain the ID allocation for existing high-numbered IDs.
		var remove := state.stock_target - World.PRODUCTION_PILE
		var kept := PackedInt32Array()
		for index in range(state.remaining_ids.size() - 1, -1, -1):
			var id := state.remaining_ids[index]
			var protected := state.batch_treasures.has(id) or id == state.first_gold_cookie or id == state.permit_cookie
			if remove > 0 and not protected:
				remove -= 1
			else:
				kept.append(id)
		kept.reverse()
		state.remaining_ids = kept
	elif state.batch_size < World.PRODUCTION_PILE:
		state.remaining_ids.append_array(PackedInt32Array(range(state.batch_size, World.PRODUCTION_PILE)))
	state.stock_target = World.PRODUCTION_PILE
	state.batch_size = maxi(state.batch_size, World.PRODUCTION_PILE)
	state.carried = state.carried_ids.size()
	world.load_batch(state.remaining_ids, state.variety(), state.batch_size, state.batch, state.batch_treasures, state.carried_ids, state.cookie_rolls)
	state.batch_treasures = world.treasure_ids.duplicate()
	world.permit_id = state.permit_cookie
	_place_first_gold()
	_setup_carry_model()
	_make_interface()
	_make_main_menu()
	ui.add_child(dev_panel)
	dev_panel.hide()
	dev_panel.closed.connect(func(): _set_debug(false))
	dev_panel.command.connect(_debug_command)
	ui.add_child(knowledge_page)
	knowledge_page.hide()
	knowledge_page.closed.connect(func(): _set_knowledge(false))
	knowledge_page.action_requested.connect(_create_from_knowledge)
	knowledge_page.tool_selected.connect(_select_tool)
	knowledge_page.sound_toggled.connect(_toggle_sound)
	_set_workshop(false)
	_refresh_interface()
	if get_tree().has_meta("fortune_start_new"):
		get_tree().remove_meta("fortune_start_new")
		_set_main_menu(false)
		_show_note("УПРАВЛЕНИЕ УЧЁТА БУДУЩЕГО", "Приказ № 0", DECREE)
		note_timer = 11.0
	else:
		_set_main_menu(true)
	_log("session_start")


func _place_first_gold() -> void:
	if state.has_gold_source(0) or state.batch == 2:
		world.first_gold_id = -1
		return
	if state.first_gold_cookie < 0 or (not world.present.has(state.first_gold_cookie) and not state.carried_ids.has(state.first_gold_cookie) and not factory.contains_cookie(state.first_gold_cookie)):
		var best := INF
		for id in world.cookie_ids:
			if world.treasure_ids.has(id) or id == state.permit_cookie:
				continue
			var point: Vector3 = world.support.pose(id).origin
			var distance := point.distance_squared_to(Player.SPAWN) + point.y * 30.0
			if distance < best:
				best = distance
				state.first_gold_cookie = id
	world.first_gold_id = state.first_gold_cookie


func _make_interface() -> void:
	add_child(ui)
	font.font_names = PackedStringArray(["Segoe UI", "Noto Sans", "Arial"])
	serif.font_names = PackedStringArray(["Georgia", "DejaVu Serif", "Times New Roman"])
	_panel(Rect2(22, 20, 351, 103), Color("#29221ef2"), Color("#675344"), 11)
	count_label = _label(Rect2(37, 29, 333, 27), "", 18, CREAM)
	batch_label = _label(Rect2(37, 58, 333, 23), "", 15, MUTED)
	batch_bar = _bar(Rect2(37, 83, 321, 4), Color("#b88b55"))
	collection_hud = _label(Rect2(37, 93, 325, 22), "", 14, MUTED)
	_panel(Rect2(700, 20, 380, 99), Color("#29221ef2"), Color("#675344"), 11)
	objective = _label(Rect2(716, 33, 345, 78), "", 16, CREAM)
	objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	_panel(Rect2(390, 20, 292, 103), Color("#213440f2"), Color("#588597"), 11)
	research_goal = _label(Rect2(405, 30, 262, 64), "", 16, CREAM)
	research_goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	research_bar = _bar(Rect2(405, 102, 262, 5), Color("#78bed4"))
	research_toast = _panel(Rect2(390, 139, 292, 112), Color("#203b48f5"), Color("#78bed4"), 11)
	research_toast.z_index = 4
	research_message = _label(Rect2(14, 10, 264, 92), "", 17, CREAM)
	research_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	research_message.reparent(research_toast, false)
	research_toast.hide()
	paper = _panel(Rect2(724, 331, 344, 205), Color("#f1ddba"), Color("#ae875b"), 13)
	paper.z_index = 3
	note_type = _label(Rect2(16, 13, 310, 22), "", 13, Color("#79533c"))
	note_title = _label(Rect2(16, 40, 310, 42), "", 25, INK, serif)
	note_body = _label(Rect2(16, 85, 310, 104), "", 19, INK)
	for label in [note_type, note_title, note_body]:
		label.reparent(paper, false)
	note_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	crosshair = _label(Rect2(535, 335, 30, 30), "+", 24, CREAM)
	crosshair.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crosshair.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	prompt = _label(Rect2(337, 367, 426, 31), "", 17, CREAM)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_panel(Rect2(22, 612, 677, 69), Color("#29221ef2"), Color("#675344"), 11)
	guide = _label(Rect2(37, 622, 648, 24), "", 15, CREAM)
	status = _label(Rect2(37, 651, 648, 23), "Наведи прицел на печенье у края кучи", 15, MUTED)
	charge_bar = _bar(Rect2(37, 646, 646, 3), Color("#e8b365"))
	_panel(Rect2(724, 565, 354, 116), Color("#213440ef"), Color("#588597"), 10)
	mode_label = _label(Rect2(740, 580, 324, 86), "", 16, CREAM)
	mode_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _style(fill: Color, edge: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	return style


func _panel(bounds: Rect2, fill: Color, edge: Color, radius: int) -> Panel:
	var panel := Panel.new()
	panel.position = bounds.position
	panel.size = bounds.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _style(fill, edge, radius))
	ui.add_child(panel)
	return panel


func _label(bounds: Rect2, value: String, size: int, color: Color, face: Font = null) -> Label:
	var label := Label.new()
	label.position = bounds.position
	label.size = bounds.size
	label.text = value
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", font if face == null else face)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	ui.add_child(label)
	return label


func _button(bounds: Rect2, value: String) -> Button:
	var button := Button.new()
	button.text = value
	button.position = bounds.position
	button.size = bounds.size
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", font)
	button.add_theme_font_size_override("font_size", 13)
	button.add_theme_color_override("font_color", CREAM)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_disabled_color", Color("#ac907d"))
	button.add_theme_stylebox_override("normal", _style(Color("#5a4032"), Color("#78523d"), 7))
	button.add_theme_stylebox_override("hover", _style(Color("#74543b"), Color("#d5a666"), 7))
	button.add_theme_stylebox_override("pressed", _style(Color("#80613b"), GOLD, 7))
	button.add_theme_stylebox_override("disabled", _style(Color("#3c2f29"), Color("#594639"), 7))
	ui.add_child(button)
	return button


func _bar(bounds: Rect2, tint: Color) -> ColorRect:
	var track := _panel(bounds, Color("#47352c"), Color.TRANSPARENT, 2)
	var fill := ColorRect.new()
	fill.color = tint
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_child(fill)
	fill.anchor_bottom = 1.0
	return fill


func _setup_carry_model() -> void:
	carry_model.mesh = world.hero_mesh
	carry_material = world.hero_mesh.surface_get_material(0).duplicate() as StandardMaterial3D
	carry_model.material_override = carry_material
	carry_model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	carry_material.vertex_color_use_as_albedo = true
	carry_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	carry_material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	carry_model.position = HELD_POINT
	carry_model.scale = Vector3.ONE * 0.17
	carry_model.rotation = Vector3(0.45, -0.27, 0.22)
	player.view.add_child(carry_model)


func _make_main_menu() -> void:
	var start := ui.get_child_count()
	_panel(Rect2(0, 0, 1100, 700), Color("#1e1813d9"), Color.TRANSPARENT, 0)
	_panel(Rect2(329, 175, 442, 350), Color("#322820"), Color("#aa7d49"), 19)
	var title := _label(Rect2(357, 215, 386, 66), "Fortune Crack", 41, CREAM, serif)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var subtitle := _label(Rect2(357, 279, 386, 25), "Мастерская закрывается вчера", 16, MUTED)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	continue_button = _button(Rect2(422, 310, 256, 47), "Продолжить")
	new_button = _button(Rect2(422, 369, 256, 47), "Новая игра")
	menu_message = _label(Rect2(365, 435, 370, 65), "", 15, MUTED)
	menu_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	continue_button.pressed.connect(_set_main_menu.bind(false))
	new_button.pressed.connect(_new_game)
	for index in range(start, ui.get_child_count()):
		menu_nodes.append(ui.get_child(index))


func _set_main_menu(open: bool) -> void:
	if open and knowledge_open:
		_set_knowledge(false)
	if open and save_pending:
		_save()
	main_menu = open
	if not open:
		run_started = true
	confirm_new = false
	for node in menu_nodes:
		node.visible = open
	new_button.text = "Новая игра"
	menu_message.text = ""
	continue_button.disabled = open and not run_started and not FileAccess.file_exists(State.save_path())
	if open:
		paper.hide()
	_set_capture(not open)


func _new_game() -> void:
	if FileAccess.file_exists(State.save_path()):
		if not confirm_new:
			confirm_new = true
			new_button.text = "Подтвердить новую игру"
			menu_message.text = "Текущее прохождение будет заменено. Резервная копия сохранится."
			return
		if save_pending:
			_save()
		var source := ProjectSettings.globalize_path(State.save_path())
		var backup := ProjectSettings.globalize_path(State.save_path().get_basename() + "_previous.cfg")
		if DirAccess.copy_absolute(source, backup) != OK:
			menu_message.text = "Не удалось сохранить резервную копию."
			return
	var fresh := ConfigFile.new()
	fresh.set_value("progress", "total", 0)
	if fresh.save(State.save_path()) != OK:
		menu_message.text = "Не удалось создать новое прохождение."
		return
	get_tree().set_meta("fortune_start_new", true)
	get_tree().reload_current_scene()


func _input(event: InputEvent) -> void:
	if OS.is_debug_build() and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F9:
		_set_debug(not debug_open)
		get_viewport().set_input_as_handled()
		return
	if debug_open:
		if event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE:
			_set_debug(false)
		return
	if knowledge_open:
		if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_ESCAPE, KEY_TAB]:
			_set_knowledge(false)
			get_viewport().set_input_as_handled()
		return
	if main_menu:
		if event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE and not continue_button.disabled:
			_set_main_menu(false)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_TAB:
				if construction_mode:
					knowledge_page.set_current_tab(1)
				_set_workshop(true)
				get_viewport().set_input_as_handled()
			KEY_ESCAPE:
				if workshop_open:
					_set_workshop(false)
				else:
					_set_main_menu(true)
			KEY_E:
				_interact()
			KEY_F:
				if player.controls_enabled and not construction_mode and line.nearby(player.position) and state.workshop.line_stage >= 2:
					_configure_line()
			KEY_G:
				if construction_mode:
					return
				var machine := factory.nearby(player.position)
				if machine >= 0:
					factory.cycle_filter(machine)
					_save()
					_refresh_interface()
				elif player.controls_enabled and line.nearby(player.position):
					_toggle_sorting()
			KEY_R:
				if construction_mode:
					builder.turn = posmod(builder.turn + 1, 4)
					_refresh_interface()
					return
				var machine := factory.nearby(player.position)
				if machine >= 0:
					var taken := factory.take_cookies(machine, maxi(0, state.workshop.capacity() - state.carried))
					state.carried_ids.append_array(taken)
					state.carried = state.carried_ids.size()
					_save()
					_refresh_interface()
				elif player.controls_enabled and line.nearby(player.position):
					_take_sorted()
			KEY_DELETE:
				if construction_mode:
					var machine := factory.nearby(builder.target)
					if machine >= 0 and factory.modules[machine]["position"].distance_to(builder.target) < 0.2:
						status.text = "Устройство разобрано · крошки возвращены" if factory.dismantle(machine, state.workshop) else "Сначала забери печенье: 1 → R"
						_save()
						_refresh_interface()
			KEY_1:
				_set_mode(false)
			KEY_2:
				_set_mode(true)
			KEY_N:
				if player.controls_enabled and state.batch_gold == State.BATCH_GOLD_COUNT:
					_next_batch()
	if workshop_open:
		return
	if event is InputEventMouseMotion and player.controls_enabled:
		player.look(event.screen_relative)
	elif event is InputEventMouseButton:
		if not player.controls_enabled:
			if event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				_set_capture(true)
				get_viewport().set_input_as_handled()
			return
		if construction_mode:
			if event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				_try_construct()
			elif event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
				_set_mode(false)
			return
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				picking = event.pressed and state.workshop.tool > 0
				if event.pressed:
					pick_pending = true
			MOUSE_BUTTON_RIGHT:
				held = event.pressed and state.carried > 0
				if event.pressed:
					pending = held
					if not held:
						status.text = "Сначала подбери печенье левой кнопкой"
				elif not pending:
					windup = 0.0


func _set_knowledge(open: bool) -> void:
	knowledge_open = open
	workshop_open = open
	knowledge_page.visible = open
	if open:
		note_timer = 0.0
		knowledge_page.refresh(state.workshop, state.total, state)
	_set_capture(not open and not main_menu)


func _set_mode(building: bool) -> void:
	_cancel_actions()
	construction_mode = building
	builder.select(selected_build)
	builder.set_active(building and player.controls_enabled)
	_refresh_interface()


func _try_construct() -> bool:
	if not construction_mode or not player.controls_enabled or knowledge_open or main_menu:
		return false
	builder.update_target()
	var reason := builder.blocked_reason(state.workshop, state.total, player.position)
	if not reason.is_empty():
		status.text = reason
		return false
	var purchased := factory.place(selected_build, builder.target, builder.turn, state.workshop, state.total, player.position)
	if purchased:
		builder.hit()
		if not muted:
			audio.crack(state.variety(), 0.55, false)
		_save()
		_refresh_interface()
		_log("construction", Catalog.NAMES[selected_build])
		status.text = "Построено: %s" % Catalog.NAMES[selected_build]
	return purchased


func _create_from_knowledge(id: int) -> void:
	if id >= Catalog.Id.CONVEYOR:
		if state.workshop.knows(id):
			selected_build = id
			_set_knowledge(false)
			_set_mode(true)
		return
	if id < 3 and state.workshop.unlocked >= id + 1:
		_select_tool(id + 1)
		return
	var workshop := state.workshop
	if not workshop.recipe_status(id, state.total)["available"]:
		return
	var purchased := false
	if id < 3:
		purchased = workshop.buy_tool(id + 1, state.total)
	elif id < 6:
		purchased = workshop.buy_skill(id - 3, state.total)

	if purchased:
		windup = 0.0
		_save()
		_refresh_interface()
		_log("knowledge_purchase", Catalog.NAMES[id])
		status.text = "Создано / улучшено: %s" % Catalog.NAMES[id]


func _set_workshop(open: bool) -> void:
	_set_knowledge(open)


func _set_capture(enabled: bool) -> void:
	player.controls_enabled = enabled
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if enabled else Input.MOUSE_MODE_VISIBLE
	crosshair.visible = enabled
	builder.set_active(construction_mode and enabled)
	prompt.visible = enabled or not workshop_open
	if not enabled:
		_cancel_actions()
		world.show_target(-1)
		world.show_hint(-1, Vector3.ZERO, 0.0, false)
		prompt.text = "" if workshop_open else "ЛКМ  ·  вернуться в игру"


func _cancel_actions() -> void:
	held = false
	pending = false
	picking = false
	pick_pending = false
	windup = 0.0


func _interact() -> void:
	if not player.controls_enabled:
		return
	if construction_mode:
		return
	var machine := factory.nearby(player.position)
	if machine >= 0:
		state.carried_ids = factory.load_cookies(machine, state.carried_ids)
		state.carried = state.carried_ids.size()
		_save()
		_refresh_interface()
		status.text = factory.label(machine)
		return
	if player.position.distance_to(Room.BENCH_POSITION) <= 2.1:
		_set_workshop(not workshop_open)
		return
	if not player.controls_enabled:
		return
	if line.nearby(player.position) and state.workshop.line_stage > 0:
		_load_line()
		return
	if player.position.distance_to(Vector3(-2.3, 0, -15.8)) < 1.8:
		_show_note("УПРАВЛЕНИЕ УЧЁТА БУДУЩЕГО", "Приказ № 0", DECREE)
		return
	if not note_wall.nearby(player.view):
		return
	var mounted := state.mount_discovered_notes()
	if mounted > 0:
		_save()
		_refresh_interface()
		_log("notes_mounted", str(mounted))
		status.text = "На стене ещё %d предсказаний" % mounted
		if state.mounted.size() == State.NOTE_COUNT:
			status.text = "Коллекция собрана  ·  На стене %d/%d" % [State.NOTE_COUNT, State.NOTE_COUNT]
			if not muted:
				audio.gold()
		return
	var id := note_wall.aimed_card(player.view, state.mounted)
	if id >= 0:
		var note := State.note_details(id)
		_show_note("СО СТЕНЫ ПРЕДСКАЗАНИЙ", note["title"], note["body"], note["kind"] == State.Kind.GOLD)


func _configure_line() -> void:
	if state.workshop.line_stage >= 2 and not construction_mode:
		state.workshop.automatic_feed = not state.workshop.automatic_feed
		_save()
		_refresh_interface()


func _load_line() -> void:
	if state.carried == 0:
		status.text = "Подбери обычное печенье для конвейера"
		return
	var keep := PackedInt32Array()
	var added := 0
	for id in state.carried_ids:
		if world.treasure_ids.has(id) or (id >= 0 and id == world.first_gold_id) or id == State.SORTED_GOLD_ID or (id >= 0 and id == state.permit_cookie):
			keep.append(id)
		else:
			state.line_ids.append(id)
			added += 1
	state.carried_ids = keep
	state.carried = keep.size()
	state.line_queue += added
	_cancel_actions()
	_save()
	_refresh_interface()
	status.text = "Загружено печений: %d" % added if added > 0 else "Золотое печенье разламывается вручную"


func _toggle_sorting() -> void:
	if not state.workshop.sorter_built:
		status.text = "Найди знание и создай сортировщик · Tab"
		return
	state.sorting = not state.sorting
	line_timer = 0.0
	_save()
	_refresh_interface()
	_log("line_mode", "sort" if state.sorting else "press")
	status.text = "Линия сортирует печенье  ·  R забрать из лотка" if state.sorting else "Линия работает в режиме пресса"


func _take_sorted() -> void:
	if state.carried >= state.workshop.capacity():
		status.text = "Освободи место в запасе"
		return
	var taken := PackedInt32Array()
	if state.sort_gold_in_tray:
		taken.append(State.SORTED_GOLD_ID)
		state.sort_gold_in_tray = false
	var count := mini(state.workshop.capacity() - state.carried - taken.size(), state.sort_tray)
	taken.append_array(state.sort_tray_ids.slice(0, count))
	state.sort_tray_ids = state.sort_tray_ids.slice(count)
	if taken.is_empty():
		status.text = "Сортировочный лоток пуст"
		return
	state.sort_tray -= count
	state.carried_ids.append_array(taken)
	state.carried = state.carried_ids.size()
	_save()
	_refresh_interface()
	status.text = "Из лотка подобрано: %d  ·  ПКМ сломать" % taken.size()


func _sort_feed(cookies: PackedInt32Array) -> PackedInt32Array:
	var pressed := PackedInt32Array()
	for id in cookies:
		state.inspected += 1
		var awaiting_gold := state.batch == 2 and not state.has_gold_source(0) and not state.sort_gold_emitted
		if awaiting_gold and state.inspected >= State.SORT_GOLD_AT:
			state.sort_gold_in_tray = true
			state.sort_gold_emitted = true
			_log("sorter_gold_found")
		elif state.inspected % 8 == 0:
			state.sort_tray_ids.append(id)
			state.sort_tray += 1
		else:
			pressed.append(id)
	return pressed


func _tick_line(delta: float) -> void:
	var workshop := state.workshop
	if workshop.line_stage == 0 or not workshop.press_built:
		return
	line_timer = maxf(0.0, line_timer - delta)
	if line_timer > 0.0:
		return
	var capacity := 2 if state.sorting or workshop.line_stage == 2 else 1
	if state.sorting:
		capacity = mini(capacity, TRAY_LIMIT - state.sort_tray)
	line_timer = 1.1 if workshop.line_stage == 1 else 0.8
	var cookies := state.line_ids.slice(0, capacity)
	state.line_ids = state.line_ids.slice(cookies.size())
	state.line_queue = state.line_ids.size()
	if workshop.line_stage == 2 and workshop.automatic_feed and cookies.size() < capacity:
		cookies.append_array(world.take_for_line(capacity - cookies.size()))
		_resolve_falls()
	var count := cookies.size()
	var recover_gold := state.batch == 2 and not state.has_gold_source(0) and not state.sort_gold_emitted
	if state.sorting and count == 0 and recover_gold and state.carried == 0 and world.poses.size() <= 2:
		state.sort_gold_in_tray = true
		state.sort_gold_emitted = true
		_save()
		_refresh_interface()
	var running := count > 0
	if running:
		var pressed_ids := _sort_feed(cookies) if state.sorting else cookies
		var pressed := pressed_ids.size()
		var completed := workshop.completed_contracts()
		workshop.line_processed += pressed
		var result := _crack_stock(pressed_ids, false)
		if not muted:
			line.play_press(audio.cracks[state.variety() * 3 + randi_range(0, 2)])
		if pressed > 0 and result["has_gold"]:
			world.recolor(state.variety())
			_show_reward(result["best"])
			if not muted:
				audio.gold()
		elif pressed > 0 and result["best"]["kind"] == State.Kind.KNOWLEDGE:
			_show_reward(result["best"])
			if not muted:
				audio.knowledge()
		elif pressed > 0 and result["best"].get("new", false) and result["best"].get("rarity", 0) == 2:
			_show_reward(result["best"])
		elif not str(result["research"]).is_empty():
			status.text = "Линия обнаружила · %s" % result["research"]
		if workshop.completed_contracts() > completed:
			var bonus: int = Progress.CONTRACT_BONUSES[completed]
			status.text = "Заказ выполнен  ·  +%d крошек" % bonus
			_log("production_contract", str(completed + 1))
		_request_save()
		line_running = true
		_refresh_interface()
		_show_delivery_ending()
	elif line_running:
		line_running = false
		_sync_line()


func _physics_process(delta: float) -> void:
	factory.show_focus(factory.nearby(player.position) if player.controls_enabled and not construction_mode else -1)
	if not player.controls_enabled:
		return
	if construction_mode:
		world.show_target(-1)
		world.show_hint(-1, Vector3.ZERO, 0.0, false)
		prompt.text = builder.refresh(state.workshop, state.total, player.position)
		return
	var site := _missing_spatial_gold()
	var exposed := site >= 0 and world.cover_remaining(site) == 0
	var hint_range := state.workshop.hint_range() + (1.7 if state.effect == 1 else 0.0)
	world.show_hint(site, player.view.global_position, hint_range, exposed)
	var target := world.pick_target(player.view, player.get_rid())
	world.show_target(target)
	if target >= 0:
		var golden := world.treasure_ids.has(world.cookie_ids[target]) or world.cookie_ids[target] == world.first_gold_id
		prompt.text = "ЛКМ  ·  подобрать%s" % (" золотое печенье" if golden else "")
		if state.carried >= state.workshop.capacity():
			prompt.text = "Руки заняты · ПКМ сломать · Tab улучшить хват"
	elif factory.nearby(player.position) >= 0:
		prompt.text = "E загрузить · R забрать · G фильтр"
		status.text = factory.label(factory.nearby(player.position))
	elif player.position.distance_to(Room.BENCH_POSITION) <= 2.1:
		prompt.text = "E  ·  мастерская"
	elif line.nearby(player.position):
		prompt.text = "2 · Строительство · Tab — постройки" if state.workshop.line_stage == 0 else "E загрузить · G сортировать · R лоток · 2 строить"
	elif note_wall.nearby(player.view):
		if state.discovered.size() > state.mounted.size():
			prompt.text = "E  ·  повесить новые предсказания"
		elif note_wall.aimed_card(player.view, state.mounted) >= 0:
			prompt.text = "E  ·  прочитать предсказание"
		else:
			prompt.text = "Стена предсказаний"
	elif player.position.distance_to(Vector3(-2.3, 0, -15.8)) < 1.8:
		prompt.text = "E  ·  прочитать приказ о закрытии"
	else:
		prompt.text = ""
	pick_timer = maxf(0.0, pick_timer - delta)
	if (pick_pending or picking) and pick_timer == 0.0:
		pick_pending = false
		if target >= 0 and state.carried < state.workshop.capacity():
			_pick_cookie(target)
			pick_timer = PICK_INTERVAL


func _pick_cookie(index: int) -> void:
	if construction_mode:
		return
	if state.carried >= state.workshop.capacity():
		return
	var capacity := mini(state.workshop.capacity(), state.workshop.capacity() - state.carried)
	var group := world.take_group(index, capacity, state.workshop.pickup_radius(), player.view.global_position)
	state.carried_ids.append_array(group)
	world.show_target(-1)
	state.carried = state.carried_ids.size()
	status.text = "Подобрано: %d  ·  ПКМ сломать" % group.size()
	_resolve_falls()
	_request_save()
	_refresh_interface()
	_log("pickup", str(group.size()))
	carry_model.position = HELD_POINT + Vector3.DOWN * 0.12


func _resolve_falls() -> void:
	var candidates := world.recent_rolls if not world.recent_rolls.is_empty() else world.recent_falls
	if state.workshop.line_stage > 0 and not state.workshop.receiver_permit and state.permit_cookie < 0:
		for id in candidates:
			if not world.treasure_ids.has(id) and id != world.first_gold_id:
				state.permit_cookie = id
				world.permit_id = id
				break
	var caught := 0
	if state.workshop.wide_receiver:
		for id in world.recent_rolls:
			var at := world.support.pose(id).origin
			if at.distance_squared_to(ConveyorLine.SLIDE_INTAKE) <= 1.05 * 1.05 and world.catch_cookie(id):
				state.line_ids.append(id)
				caught += 1
	if caught > 0:
		state.line_queue += caught
		status.text = "Конвейер поймал печений: %d" % caught
	elif not world.recent_rolls.is_empty():
		status.text = "Скатилось печений: %d" % world.recent_rolls.size()
	world.recent_falls.clear()
	world.recent_rolls.clear()


func _buy_receiver() -> void:
	if state.workshop.build_receiver(state.total):
		_save()
		_refresh_interface()
		_log("wide_receiver")
		status.text = "Широкий приёмник установлен"


func _next_batch() -> void:
	if _remaining_work() <= 2:
		status.text = "Закрой последний остаток по описи"
		return
	if state.batch >= 3:
		return
	if not _batch_ready():
		status.text = "Для новой партии нужны три золотые записки и %d разломов" % _batch_target()
		return
	var remaining := world.cookie_ids.duplicate()
	state.batch += 1
	state.batch_cracks = 0
	state.batch_gold = 0
	state.gold_sources = 0
	state.inspected = 0
	state.factory_scanned.clear()
	state.sort_gold_emitted = false
	state.sort_gold_in_tray = false
	state.sorting = false
	state.first_gold_cookie = -1
	state.gold_note_ids.clear()
	world.load_batch(remaining, state.variety(), state.batch_size, state.batch, PackedInt32Array(), state.carried_ids, state.cookie_rolls)
	state.batch_treasures = world.treasure_ids.duplicate()
	_place_first_gold()
	_save()
	_refresh_interface()
	_log("batch_start")
	status.text = "Дело № %d · %s" % [state.batch, BATCH_BRIEFS[mini(state.batch - 1, 2)]]


func _batch_target() -> int:
	return mini(state.batch_size, BATCH_TARGETS[mini(state.batch - 1, BATCH_TARGETS.size() - 1)])


func _batch_ready() -> bool:
	return state.batch_gold == State.BATCH_GOLD_COUNT and state.batch_cracks >= _batch_target()


func _remaining_work() -> int:
	return world.poses.size() + state.carried + state.line_queue + state.sort_tray + int(state.sort_gold_in_tray) + factory.count_cookies()


func _missing_spatial_gold() -> int:
	for slot in range(world.treasure_ids.size()):
		if not state.has_gold_source(slot + 1) and (world.present.has(world.treasure_ids[slot]) or state.carried_ids.has(world.treasure_ids[slot])):
			return slot
	return -1


func _process(delta: float) -> void:
	if save_pending:
		save_timer = maxf(0.0, save_timer - delta)
		if save_timer == 0.0:
			_save()
	if not main_menu and not workshop_open and not knowledge_open:
		research_timer = maxf(0.0, research_timer - delta)
		if research_timer == 0.0 and not research_queue.is_empty():
			research_message.text = research_queue.pop_front()
			research_timer = 4.0
	research_toast.visible = research_timer > 0.0 and not main_menu and not workshop_open and not knowledge_open
	if main_menu or knowledge_open or debug_open:
		return
	_tick_line(delta * debug_line_speed)
	factory.tick(delta * debug_line_speed, self)
	var active_time := maxf(0.0, delta - cooldown)
	cooldown = maxf(0.0, cooldown - delta)
	if not construction_mode and player.controls_enabled and state.carried > 0 and (pending or held):
		var duration := state.workshop.windup(state.effect == 0)
		windup += active_time
		charge_bar.anchor_right = minf(1.0, windup / duration)
		if windup >= duration:
			windup = 0.0
			pending = false
			cooldown = state.workshop.recovery()
			_strike()
	else:
		charge_bar.anchor_right = 0.0
		if state.carried == 0:
			pending = false
			windup = 0.0
	var moved := player.velocity.length() > 0.5
	var bob := sin(Time.get_ticks_msec() * 0.014) * 0.023 if moved else 0.0
	var lean := charge_bar.anchor_right * 0.09
	var slip := sin(Time.get_ticks_msec() * 0.05) * lean * 0.42 if state.effect == 5 else 0.0
	carry_model.position = carry_model.position.lerp(HELD_POINT + Vector3(slip, bob - lean, 0),
		1.0 - exp(-delta * 15.0))
	note_timer = maxf(0.0, note_timer - delta)
	paper.visible = note_timer > 0.0
	if impact_flash > 0.0:
		impact_flash = maxf(impact_flash - delta, 0.0)
		paper.self_modulate = Color.WHITE.lerp(Color("#fff1a3"), impact_flash * 2.0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if save_pending:
			_save()
		if is_instance_valid(crosshair) and not workshop_open:
			_set_capture(false)
	elif what == NOTIFICATION_WM_CLOSE_REQUEST and not session_id.is_empty():
		if save_pending:
			_save()
		_log("session_end")
		audio.crack_player.stop()
		audio.chime_player.stop()
		line.press_sound.stop()


func _strike() -> void:
	if construction_mode:
		return
	if state.carried == 0:
		return
	var variety := state.variety()
	var used_tool := state.workshop.tool
	var count := mini(state.workshop.capacity(), state.carried)
	var breaking := state.carried_ids.slice(0, count)
	state.carried_ids = state.carried_ids.slice(count)
	state.carried -= count
	if state.carried == 0:
		held = false
	var previous_effect := state.effect
	var result := _crack_stock(breaking)
	var best: Dictionary = result["best"]
	var discoveries: int = result["discoveries"]
	var golden: bool = result["has_gold"]
	var view := player.view.global_transform
	var impact_pose := Transform3D(view.basis, view * Vector3(0.25, -0.28, -1.10))
	world.break_held(impact_pose, count, used_tool, golden, false)
	world.recolor(state.variety())
	if not muted:
		audio.crack(variety, 0.4 + used_tool * 0.15, previous_effect == 3)
		if golden:
			audio.gold()
		elif best["kind"] == State.Kind.KNOWLEDGE:
			audio.knowledge()
	if golden:
		cooldown = maxf(cooldown, 0.76)
	_request_save()
	_log("strike", "%s:%d" % [Progress.TOOLS[used_tool], count])
	_refresh_interface()
	if not _show_delivery_ending():
		if result["permit"]:
			_show_note("ПРЕДСКАЗАНИЕ-ЗНАНИЕ", "Широкий приёмник",
				Catalog.PREDICTIONS[Catalog.Id.RECEIVER] + "\nTab — эффект и создание", true)
		else:
			_show_reward(best)
	var outcome := "Разломано за удар: %d" % count
	if result["empty_count"] == count:
		outcome = "Без записки: %d · +%d крошек" % [count, count]
	elif result["empty_count"] > 0:
		outcome += " · Без записок: %d/%d" % [result["empty_count"], count]
	if golden and state.batch_gold == State.BATCH_GOLD_COUNT:
		outcome += "    ·    Партия пройдена"
	elif world.poses.is_empty() and state.carried > 0:
		outcome += "    ·    Заверши партию печеньем из запаса"
	elif state.effect != -1:
		outcome += "    ·    %s (%d)" % [Content.EFFECT_NAMES[state.effect], state.effect_left]
	if discoveries > 0:
		outcome += "    ·    Новых записок: %d" % discoveries
	if not str(result["research"]).is_empty():
		outcome = result["research"]
	if result["permit"]:
		outcome = "Найдено знание о приёмнике · Tab"
	if result["supplied"] > 0:
		outcome += " · Поставка +%d печенек" % result["supplied"]
	status.text = outcome


func _show_delivery_ending() -> bool:
	if ending_shown or _remaining_work() != 0:
		return false
	ending_shown = true
	_show_note("УПРАВЛЕНИЕ УЧЁТА БУДУЩЕГО", "Решение по делу",
		"Вы открыли всё печенье. Отменяем закрытие мастерской официально. Дата открытия — вчера. Просьба явиться позавчера.", true)
	note_timer = 14.0
	_log("warehouse_cleared")
	return true


func _crack_stock(breaking: PackedInt32Array, apply_effects: bool = true) -> Dictionary:
	var best: Dictionary = {"kind": State.Kind.EMPTY, "title": "", "body": "", "new": false}
	var rank := -1
	var gold_found := false
	var discoveries := 0
	var empty_count := 0
	var research := ""
	var research_finds := PackedStringArray()
	var new_notes: Array[Dictionary] = []
	var permit := false
	var supplied := 0
	for id in breaking:
		var slot := world.treasure_ids.find(id)
		var reward := state.crack(0 if id == State.SORTED_GOLD_ID or (id >= 0 and id == state.first_gold_cookie) else (slot + 1 if slot >= 0 else -1), apply_effects, id)
		if id >= 0 and id == state.permit_cookie:
			state.workshop.receiver_permit = true
			state.permit_cookie = -1
			world.permit_id = -1
			permit = true
			_log("slide_permit")
			if state.workshop.learn(Catalog.Id.RECEIVER):
				research_finds.append(Catalog.discovery_text(Catalog.Id.RECEIVER))
				if reward["kind"] != State.Kind.GOLD and reward["kind"] != State.Kind.KNOWLEDGE:
					reward = State.knowledge_note(Catalog.Id.RECEIVER)
		if not state.research_find.is_empty():
			research_finds.append(state.research_find)
			_log("cookie_research", state.research_find)
		if id == State.SORTED_GOLD_ID and reward["kind"] == State.Kind.GOLD:
			state.sort_blueprint = true
			reward["body"] += "\nПроверка сортировщиком пройдена."
			_log("autofeed_blueprint")
		supplied += int(reward.get("added_cookies", 0))
		var new_note: bool = reward.get("new", false)
		gold_found = gold_found or reward["kind"] == State.Kind.GOLD
		if reward["kind"] == State.Kind.EMPTY:
			empty_count += 1
		var rarity_bonus := int(reward.get("rarity", 0)) * 2 if new_note and reward["kind"] == State.Kind.NORMAL else 0
		var reward_rank: int = [1, 2, 2, 8, 0, 10][reward["kind"]] + 3 + rarity_bonus if new_note else -1
		if new_note:
			discoveries += 1
			if reward["kind"] == State.Kind.GOLD or (reward["kind"] == State.Kind.NORMAL and reward.get("rarity", 0) > 0):
				new_notes.append(reward)
		if reward_rank > rank:
			best = reward
			rank = reward_rank
		session_cracks += 1
		if state.first_gold_at == state.total:
			first_gold_session_crack = session_cracks
			_log("first_gold")
		if reward["kind"] == State.Kind.GOLD:
			_log("treasure_found", str(state.batch_gold))
		if not ten_logged and first_gold_session_crack > 0 and session_cracks >= first_gold_session_crack + 10:
			ten_logged = true
			_log("ten_after_first_gold")
	if supplied > 0:
		supplied = world.add_supply(supplied)
		state.batch_size = world.heap.instance_count
		_log("curse_supply", str(supplied))
	for finding in research_finds:
		var short_text := "НОВОЕ ЗНАНИЕ\n" + finding.split("\n")[0].trim_prefix("ПРЕДСКАЗАНИЕ-ЗНАНИЕ · ") if finding.begins_with("ПРЕДСКАЗАНИЕ-ЗНАНИЕ") else finding
		_add_finding(finding, short_text)
	if not research_finds.is_empty():
		research = research_finds[0].split("\n")[0] + " · Tab" if research_finds.size() == 1 else "Находок: %d · Tab — знания" % research_finds.size()
	for reward in new_notes:
		var category := "ЗОЛОТАЯ ЗАПИСКА" if reward["kind"] == State.Kind.GOLD else "%s ПРЕДСКАЗАНИЕ" % State.RARITY_NAMES[int(reward["rarity"])].to_upper()
		var heading := str(reward["title"])
		var body := str(reward["body"])
		_add_finding("%s\n%s%s" % [category, heading + "\n" if not heading.is_empty() else "", body], "%s\n%s" % [category, body.left(65)])
	if supplied > 0:
		_add_finding("ВНЕПЛАНОВАЯ ПОСТАВКА\n+%d печенек в кучу" % supplied)
	if not research_finds.is_empty() or not new_notes.is_empty() or permit or supplied > 0:
		_refresh_findings()
	return {"best": best, "has_gold": gold_found, "discoveries": discoveries, "empty_count": empty_count, "research": research, "research_finds": research_finds, "permit": permit, "supplied": supplied}


func _add_finding(text: String, toast: String = "") -> void:
	state.record_finding(text)
	# Keep the feed short during automation; the journal retains full texts.
	if research_queue.size() < 8:
		research_queue.append((toast if not toast.is_empty() else text) + "\nTab — мастерская")


func _refresh_findings() -> void:
	if knowledge_open and knowledge_page.current_tab == 2:
		knowledge_page.refresh(state.workshop, state.total, state)


func _refresh_interface() -> void:
	var workshop := state.workshop
	var available := workshop.unlocked
	research_goal.text = workshop.knowledge_goal(state.total)
	research_bar.anchor_right = float(workshop.knowledge_count()) / Catalog.NAMES.size()
	var remaining := world.poses.size()
	batch_label.text = "Партия %d   ·   В комнате %d   ·   Золото %d/%d" % [
		state.batch, remaining, state.batch_gold, State.BATCH_GOLD_COUNT]
	objective.text = [
		"Разломи печенье и найди первую золотую записку",
		"Вторая записка под верхним слоем со стороны окна",
		"Третья записка у основания со стороны верстака",
		"Норма партии %d/%d" % [state.batch_cracks, _batch_target()]
	][state.batch_gold]
	if state.batch == 2 and not state.has_gold_source(0):
		objective.text = "Возьми золотое печенье из лотка и разломи его" if state.sort_gold_in_tray or state.carried_ids.has(State.SORTED_GOLD_ID) else "G у конвейера · сортировка %d/%d" % [mini(state.inspected, State.SORT_GOLD_AT), State.SORT_GOLD_AT]
		if not factory.modules.is_empty():
			objective.text = "Золотое печенье прошло сортировку · найди его в линии" if state.first_gold_cookie >= 0 else "Пропусти через сортировщик: %d/%d" % [mini(state.inspected, State.SORT_GOLD_AT), State.SORT_GOLD_AT]
	elif not state.has_gold_source(0):
		objective.text = "Золотое печенье в запасе. ПКМ — разломить" if state.carried_ids.has(state.first_gold_cookie) else "Ищи первую золотую записку в печенье у входа"
	var site := _missing_spatial_gold()
	if site >= 0 and state.batch_gold > 0 and state.has_gold_source(0):
		if state.batch == 2 and state.batch_size > World.PILE_SIZE:
			objective.text = ["Тайник под верхним слоем со стороны линии", "Тайник у основания со стороны входа"][site]
		elif state.batch >= 3 and state.batch_size > World.PILE_SIZE:
			objective.text = ["Тайник под верхним слоем со стороны верстака", "Тайник у основания со стороны окна"][site]
		if state.carried_ids.has(world.treasure_ids[site]):
			objective.text = "Золотое печенье в запасе. ПКМ — разломить"
		elif state.effect == 2:
			objective.text += "\nЗакрывают тайник: %d" % world.cover_remaining(site)
	if _batch_ready() and state.batch < 3:
		objective.text = "Дело закрыто. N — следующее дело"
	elif _batch_ready():
		objective.text = "Все разрешения получены. Закрой остаток по описи."
	var outstanding := _remaining_work()
	objective.text = "К открытию: %d\n%s" % [outstanding, objective.text] if outstanding > 0 else "Опись закрыта. Мастерская официально открыта вчера."
	batch_bar.anchor_right = float(outstanding) / state.batch_size
	count_label.text = "С собой %d/%d   ·   Разломано %d" % [state.carried, workshop.capacity(), state.total]
	collection_hud.text = "Записки %d/%d · Редкие %d/%d" % [state.discovered.size(), State.NOTE_COUNT, state.rarity_found(2), State.RARITY_COUNTS[2]]
	note_wall.sync(state.discovered, state.mounted)
	_sync_line()
	carry_model.visible = state.carried > 0 and not construction_mode
	carry_material.albedo_color = World.CookieAssets.tint(state.variety())
	guide.text = "WASD ходить · ЛКМ действие · ПКМ раскол/назад · 1 руки · 2 стройка · Tab меню"
	mode_label.text = "СТРОИТЕЛЬСТВО · МОЛОТОК\n%s\nЛКМ ставить · R поворот · Delete разобрать" % (Factory.NAMES[selected_build] + " · Выход: " + ["↑", "←", "↓", "→"][builder.turn] if workshop.knows(selected_build) else "Выбери знание: Tab → Постройки") if construction_mode else "РУКИ · %s\nДо %d печений · %.2f с/цикл\n1 Руки · 2 Строительство · Tab Меню" % [Progress.TOOLS[workshop.tool], workshop.capacity(), workshop.cycle_time(workshop.tool)]
	if knowledge_open:
		knowledge_page.refresh(workshop, state.total, state)


func _sync_line() -> void:
	var workshop := state.workshop
	var text := "2 · Молоток · Tab → Постройки"
	if workshop.line_stage > 0:
		text = "%s · Очередь %d · Лоток %d" % ["Сортировка" if state.sorting else "Пресс", state.line_queue, state.sort_tray + int(state.sort_gold_in_tray)]
		var contract := workshop.completed_contracts()
		if contract < Progress.CONTRACT_TARGETS.size():
			text += "\nЗаказ %d/%d · Награда %d крошек" % [
				workshop.line_processed, Progress.CONTRACT_TARGETS[contract], Progress.CONTRACT_BONUSES[contract]]
		else:
			text += "\nВсе производственные заказы выполнены"
		if workshop.line_stage == 1:
			text += "\n2 · Молоток · Tab → Постройки"
		else:
			text += "\nF · Автоподача %s" % ("вкл." if workshop.automatic_feed else "выкл.")
	if workshop.line_stage > 0 and not workshop.press_built:
		text = "Линия построена · нужен автоматический пресс\nTab — найти знание и установить пресс"
	line.visible = workshop.line_stage > 0
	line.sync(workshop.line_stage, text, line_running, workshop.sorter_built, state.sort_tray > 0 or state.sort_gold_in_tray, workshop.wide_receiver, workshop.press_built)


func _show_reward(reward: Dictionary) -> void:
	var kind: int = reward["kind"]
	if kind == State.Kind.EMPTY or not reward.get("new", false):
		# Blank/duplicate results never replace a prediction being read.
		return
	else:
		var category: String = ["ПРЕДСКАЗАНИЕ", "БАФ", "МЯГКОЕ ПРОКЛЯТИЕ", "ЗОЛОТАЯ ЗАПИСКА", "", "ПРЕДСКАЗАНИЕ-ЗНАНИЕ"][kind]
		if kind == State.Kind.NORMAL:
			category = "%s ПРЕДСКАЗАНИЕ" % State.RARITY_NAMES[int(reward.get("rarity", 0))].to_upper()
		category += " · НОВОЕ"
		_show_note(category, reward["title"], reward["body"], kind == State.Kind.GOLD)
		if kind == State.Kind.NORMAL and reward.get("rarity", 0) > 0:
			var tint := Color("#d5c3ef") if reward["rarity"] == 2 else Color("#c9e0d4")
			paper.add_theme_stylebox_override("panel", _style(tint, Color("#8b70ba") if reward["rarity"] == 2 else Color("#6f9a85"), 13))
	if kind == State.Kind.GOLD:
		impact_flash = 0.45


func _show_note(category: String, title: String, body: String, golden: bool = false) -> void:
	paper.add_theme_stylebox_override("panel",
		_style(Color("#f7dd95") if golden else Color("#f1ddba"), GOLD if golden else Color("#ae875b"), 13))
	note_type.text = category
	note_title.text = title
	note_title.add_theme_font_size_override("font_size", 21 if title.length() > 22 else 25)
	note_body.position.y = 48 if title.is_empty() else 85
	note_body.text = body
	note_timer = 6.0 if golden else 4.0


func _show_card(index: int) -> void:
	if state.discovered.has(State.GOLD_NOTE_START + index):
		_show_note("ИЗ КОЛЛЕКЦИИ", Content.GOLD_TITLES[index], Content.GOLD_NOTES[index], true)


func _select_tool(index: int) -> void:
	if index < 0 or index > state.workshop.unlocked:
		return
	state.workshop.tool = index
	_set_mode(false)
	_save()
	_refresh_interface()


func _buy_skill(index: int) -> void:
	if state.workshop.buy_skill(index, state.total):
		_save()
		_log("skill_upgrade", Progress.SKILLS[index])
		_refresh_interface()
		status.text = "%s · уровень %d" % [Progress.SKILLS[index], state.workshop.levels[index]]


func _toggle_sound() -> void:
	muted = not muted
	if is_instance_valid(sound):
		sound.text = "×" if muted else "♪"
	if muted:
		audio.crack_player.stop()
		audio.chime_player.stop()
		line.press_sound.stop()


func _request_save() -> void:
	# At most one full stock serialization per second during continuous work.
	if not save_pending:
		save_timer = 1.0
	save_pending = true


func _save() -> void:
	state.factory_modules = factory.modules
	state.remaining_ids = world.cookie_ids
	state.cookie_rolls = world.support.relocations
	var error := state.save_progress()
	save_pending = error != OK
	save_timer = 1.0 if save_pending else 0.0
	if error != OK and not save_warning:
		save_warning = true
		push_warning("Не удалось записать прогресс Fortune Crack.")


func _log(event: String, detail: String = "") -> void:
	var path := "user://playtest_3d.csv"
	var file := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	if file == null:
		return
	file.seek_end()
	if file.get_length() == 0:
		file.store_csv_line(PackedStringArray(["session", "elapsed_ms", "event", "detail",
			"session_cracks", "total_cracks", "collected_gold"]))
	file.store_csv_line(PackedStringArray([session_id, str(Time.get_ticks_msec() - started_at),
		event, detail, str(session_cracks), str(state.total), str(state.gold)]))

func _set_debug(open: bool) -> void:
	if not OS.is_debug_build():
		return
	if open and knowledge_open:
		_set_knowledge(false)
	debug_open = open
	dev_panel.visible = open
	dev_panel.refresh(State.development_session, _debug_status())
	_set_capture(not open and not main_menu)

func _debug_command(action: String) -> void:
	if not OS.is_debug_build():
		return
	if action == "return":
		if State.development_session:
			_save()
			State.development_session = false
			save_pending = false
			get_tree().reload_current_scene()
		return
	if not State.development_session:
		_save()
		State.development_session = true
	var progress := state.workshop
	match action:
		"crumbs":
			progress.debug_crumbs += 10000
		"knowledge":
			for id in range(Catalog.NAMES.size()):
				progress.learn(id)
		"tools":
			for id in range(6):
				progress.learn(id)
			progress.unlocked = 3
			progress.tool = 3
			progress.levels = [3, 3, 3]
		"fill":
			state.carried_ids.append_array(world.take_for_line(maxi(0, progress.capacity() - state.carried)))
			state.carried = state.carried_ids.size()
			_resolve_falls()
		"supply", "curse":
			world.add_supply(200 if action == "supply" else 36)
			state.batch_size = world.heap.instance_count
		"clear":
			state.effect = -1
			state.effect_left = 0
		"buff":
			state.effect = 0
			state.effect_left = 5
		"floor":
			player.position = Vector3(0, 0.05, 16)
			player.velocity = Vector3.ZERO
		"spawn":
			player.position = Player.SPAWN
			player.velocity = Vector3.ZERO
		"fly":
			player.debug_fly = not player.debug_fly
		"speed":
			debug_line_speed = 10.0 if debug_line_speed == 1.0 else 1.0
	_save()
	_refresh_interface()
	dev_panel.refresh(true, _debug_status())

func _debug_status() -> String:
	return "Крошки: %d · Знания: %d/11 · Линии: ×%d · Полёт: %s" % [state.workshop.balance(state.total), state.workshop.knowledge_count(), debug_line_speed, "вкл." if player.debug_fly else "выкл."]
