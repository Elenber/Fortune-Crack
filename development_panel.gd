extends Control

signal command(action: String)
signal closed
var info := Label.new()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 60
	var shade := ColorRect.new()
	shade.color = Color("#12212bf5")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var title := Label.new()
	title.text = "РАЗРАБОТКА · F9 / Esc"
	title.position = Vector2(100, 60)
	title.add_theme_font_size_override("font_size", 30)
	add_child(title)
	info.position = Vector2(100, 115)
	info.size = Vector2(900, 65)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(info)
	var actions := [
		["crumbs", "+10 000 крошек"], ["knowledge", "Все знания"],
		["tools", "Максимум инструментов и навыков"], ["fill", "Наполнить руки печеньем"],
		["supply", "+200 печений в кучу"], ["clear", "Убрать эффект"],
		["buff", "Баф скорости"], ["curse", "Проклятие: поставка печенья"],
		["floor", "Телепорт: свободная площадка"], ["spawn", "Телепорт: вход"],
		["fly", "Полёт: вкл. / выкл."], ["speed", "Скорость линий: ×1 / ×10"],
		["return", "Вернуться в обычное прохождение"], ["close", "Продолжить тестирование"]]
	for index in range(actions.size()):
		var button := Button.new()
		button.text = actions[index][1]
		button.position = Vector2(100 + (index % 2) * 450, 205 + (index / 2) * 57)
		button.size = Vector2(430, 45)
		var action: String = actions[index][0]
		button.pressed.connect(func(): closed.emit() if action == "close" else command.emit(action))
		add_child(button)

func refresh(active: bool, details: String = "") -> void:
	info.text = "Тестовый слот активен. Обычное прохождение сохранено. Полёт: WASD, Space вверх, Shift вниз." if active else "Первый чит создаст отдельный тестовый слот. Обычное прохождение сохранится. После перезапуска загрузится обычная игра."
	info.text += "\n" + details
