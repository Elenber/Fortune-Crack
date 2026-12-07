extends Control

signal action_requested(id: int)
signal closed
signal tool_selected(index: int)
signal sound_toggled

const Factory = preload("res://factory_network.gd")
const State = preload("res://fortune_state.gd")
const Catalog = preload("res://workshop_knowledge.gd")
var rows := VBoxContainer.new()
var scroll := ScrollContainer.new()
var summary := Label.new()
var page_font := SystemFont.new()
var current_tab := 0
var tabs: Array[Button] = []
var journal: RichTextLabel
var _progress
var _total := 0
var _session

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 30
	page_font.font_names = PackedStringArray(["Segoe UI", "Noto Sans", "Arial"])
	var shade := ColorRect.new()
	shade.color = Color("#111b21ed")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var panel := Panel.new()
	panel.position = Vector2(45, 26)
	panel.size = Vector2(1010, 648)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#25333c")
	style.border_color = Color("#7597a7")
	style.set_border_width_all(1)
	style.set_corner_radius_all(14)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)
	var title := _label("МАСТЕРСКАЯ", 27, Color("#f8e7cb"))
	title.position = Vector2(72, 48)
	title.size = Vector2(650, 38)
	add_child(title)
	summary.position = Vector2(74, 139)
	summary.size = Vector2(950, 32)
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	summary.add_theme_font_size_override("font_size", 14)
	summary.add_theme_font_override("font", page_font)
	summary.add_theme_color_override("font_color", Color("#b6cbd6"))
	add_child(summary)
	var close := Button.new()
	close.text = "Назад · Esc / Tab"
	close.position = Vector2(865, 53)
	close.size = Vector2(164, 36)
	close.pressed.connect(func(): closed.emit())
	add_child(close)
	var sound := Button.new()
	sound.text = "Звук ♪"
	sound.position = Vector2(760, 53)
	sound.size = Vector2(90, 36)
	sound.pressed.connect(func(): sound_toggled.emit())
	add_child(sound)
	var names := ["Развитие", "Постройки", "Журнал"]
	for index in range(names.size()):
		var tab := Button.new()
		tab.text = names[index]
		tab.position = Vector2(72 + index * 164, 96)
		tab.size = Vector2(154, 34)
		tab.pressed.connect(set_current_tab.bind(index))
		add_child(tab)
		tabs.append(tab)

	scroll.position = Vector2(72, 176)
	scroll.size = Vector2(956, 474)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 12)
	scroll.add_child(rows)

func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", page_font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

func set_current_tab(index: int) -> void:
	current_tab = clampi(index, 0, 2)
	scroll.scroll_vertical = 0
	if _progress != null:
		refresh(_progress, _total, _session)


func refresh(progress, total: int, session = null) -> void:
	if not is_inside_tree():
		return
	_progress = progress
	_total = total
	if session != null:
		_session = session
	var offset := scroll.scroll_vertical
	for child in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	for index in range(tabs.size()):
		tabs[index].disabled = index == current_tab
	summary.text = "Знания %d/%d · Крошки %d · В руках: %s" % [progress.knowledge_count(), Catalog.NAMES.size(), progress.balance(total), progress.TOOLS[progress.tool]]
	if current_tab == 2:
		journal = RichTextLabel.new()
		journal.custom_minimum_size = Vector2(0, 430)
		journal.fit_content = true
		journal.scroll_active = false
		journal.add_theme_font_override("normal_font", page_font)
		journal.add_theme_font_size_override("normal_font_size", 17)
		journal.selection_enabled = true
		rows.add_child(journal)
		var text := PackedStringArray()
		if _session != null:
			var history: PackedStringArray = _session.findings_log.duplicate()
			history.reverse()
			text.append("ПОСЛЕДНИЕ НАХОДКИ\n\n" + "\n\n".join(history))
			text.append("СОБРАННЫЕ ПРЕДСКАЗАНИЯ")
			for id in _session.discovered:
				var note := State.note_details(id)
				text.append(str(note["title"]) + "\n" + str(note["body"]))
		journal.text = "\n\n──────────\n\n".join(text) if text.size() > 1 else "Здесь появятся найденные предсказания и знания."
		return
	if current_tab == 0:
		var hands := Button.new()
		hands.text = "Взять руками · 1 печенье без улучшений" if progress.tool != 0 else "Сейчас в руках: Руки"
		hands.disabled = progress.tool == 0
		hands.custom_minimum_size.y = 36
		hands.pressed.connect(func(): tool_selected.emit(0))
		rows.add_child(hands)
	else:
		rows.add_child(_label("Выбери устройство. Установка на свободном полу · ЛКМ ставить · R поворот · Delete разобрать. Выходы соединяются соседними клетками.", 16, Color("#b7d1df")))

	for id in range(Catalog.NAMES.size()):
		if (current_tab == 0 and id >= 6) or (current_tab == 1 and id < 6):
			continue
		var data: Dictionary = progress.recipe_status(id, total)
		if id >= 6:
			data = {"known": progress.knows(id), "built": false, "cost": Factory.COSTS[id], "available": progress.knows(id) and progress.balance(total) >= Factory.COSTS[id], "status": "Можно строить несколько · %d кр./шт." % Factory.COSTS[id] if progress.knows(id) else "Найди предсказание"}
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#344650") if data["known"] else Color("#273039")
		style.set_corner_radius_all(9)
		style.content_margin_left = 16
		style.content_margin_right = 16
		style.content_margin_top = 13
		style.content_margin_bottom = 13
		card.add_theme_stylebox_override("panel", style)
		rows.add_child(card)
		var content := VBoxContainer.new()
		content.add_theme_constant_override("separation", 7)
		card.add_child(content)
		var group := "Инструмент" if id < 3 else "Навык" if id < 6 else "Устройство"
		content.add_child(_label("%s · %s" % [(Factory.NAMES[id] if id >= 6 else Catalog.NAMES[id]) if data["known"] else "???", group], 21, Color("#f4d49b")))
		content.add_child(_label("«%s»" % Catalog.PREDICTIONS[id] if data["known"] else "Это знание запечено в одном из печений. Продолжай поиск.", 17, Color("#ebeadb") if data["known"] else Color("#97a8b3")))
		if data["known"]:
			content.add_child(_label(Catalog.EFFECTS[id], 15, Color("#b7d1df")))
		var footer := HBoxContainer.new()
		content.add_child(footer)
		var status := _label(data["status"], 15, Color("#a4d9c0") if data["available"] else Color("#bac0bd"))
		status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		footer.add_child(status)
		var action := Button.new()
		action.custom_minimum_size = Vector2(185, 34)
		if id < 3 and data["built"]:
			action.text = "В руках" if progress.tool == id + 1 else "Взять"
			action.disabled = progress.tool == id + 1
		elif id >= 6:
			action.text = "Установлено" if data["built"] else "Найди предсказание" if not data["known"] else "Выбрать · %d кр." % data["cost"]
			action.disabled = data["built"] or not data["known"]
		else:
			action.text = "Изучено" if data["built"] else "Найди предсказание" if not data["known"] else "%s · %d кр." % ["Улучшить" if id >= 3 else "Создать", data["cost"]]
			action.disabled = not data["available"]
		action.pressed.connect(func(): action_requested.emit(id))
		footer.add_child(action)
	scroll.set_deferred("scroll_vertical", offset)
