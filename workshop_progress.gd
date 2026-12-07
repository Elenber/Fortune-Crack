extends RefCounted

const Knowledge = preload("res://workshop_knowledge.gd")

const TOOLS: Array[String] = ["Руки", "Щипцы", "Молоток", "Пресс"]
const TOOL_PRICES: Array[int] = [0, 60, 450, 1800]
const TOOL_CAPACITY: Array[int] = [1, 3, 6, 12]
const TOOL_WINDUP: Array[float] = [0.65, 0.56, 0.48, 0.40]
const TOOL_RECOVERY: Array[float] = [0.25, 0.23, 0.20, 0.17]
const GRIP_BONUS: Array[int] = [0, 1, 3, 6]
const SKILLS: Array[String] = ["Хват", "Ритм", "Чутьё"]
const SKILL_HINTS: Array[String] = [
	"Вместимость: +1 / +3 / +6 печений; шире зона подбора",
	"−15% ко времени раскола и паузе между ударами за уровень",
	"+1 м к дальности подсказки за уровень"
]
const COSTS: Array[int] = [80, 260, 800]
const LINE_COSTS: Array[int] = [200, 1400]
const BLUEPRINT_COUNTS: Array[int] = [0, 4, 6, 8]
const BALANCE_VERSION := 2
const RECEIVER_PRICE := 45
const PRESS_PRICE := 350
const SORTER_PRICE := 600
const PARTS: Array[String] = ["Пружина щипцов", "Бронзовый подшипник", "Усиленный привод", "Линза для поиска"]
const CONTRACT_TARGETS: Array[int] = [30, 100, 240, 480, 1200, 3000, 6000, 10000]
const CONTRACT_BONUSES: Array[int] = [12, 25, 50, 90, 140, 220, 360, 600]

var debug_crumbs := 0
var knowledge := 0
var press_built := false
var sorter_built := false
var last_knowledge := -1
var tool := 0
var unlocked := 0
var tool_spent := 0
var levels: Array[int] = [0, 0, 0]
var line_stage := 0
var line_processed := 0
var automatic_feed := true
var blueprints := 0
var blueprint_fragments := PackedInt32Array([0, 0, 0, 0])
var fragment_masks := PackedInt32Array([0, 0, 0, 0])
var skill_pages := PackedInt32Array([0, 0, 0])
var upgrade_spent := 0
var parts := 0
var receiver_permit := false
var wide_receiver := false


func buy_tool(index: int, total: int) -> bool:
	if index != unlocked + 1 or index >= TOOLS.size() or not knows(index - 1) or balance(total) < TOOL_PRICES[index]:
		return false
	tool_spent += TOOL_PRICES[index]
	unlocked = index
	tool = index
	return true


func knows(id: int) -> bool:
	return id >= 0 and id < Knowledge.NAMES.size() and (knowledge & (1 << id)) != 0


func learn(id: int) -> bool:
	if id < 0 or id >= Knowledge.NAMES.size() or knows(id):
		return false
	knowledge |= 1 << id
	if id == Knowledge.Id.RECEIVER:
		receiver_permit = true
	return true


func find_parts(cookie_id: int, seed_value: int) -> String:
	# One physical cookie holds one fixed opportunity; no missing-item reroll.
	last_knowledge = -1
	var loot := RandomNumberGenerator.new()
	loot.seed = seed_value + cookie_id * 104729
	var roll := loot.randf()
	for id in range(Knowledge.NAMES.size()):
		roll -= Knowledge.CHANCES[id]
		if roll < 0.0:
			if learn(id):
				last_knowledge = id
				return Knowledge.discovery_text(id)
			return ""
	if roll < 0.0035 and parts < PARTS.size():
		var found := PARTS[parts]
		parts += 1
		return "Деталь: %s" % found
	return ""


func _update_blueprints() -> void:
	blueprints = 0
	for index in range(1, TOOLS.size()):
		if blueprint_fragments[index] < BLUEPRINT_COUNTS[index]:
			break
		blueprints = index


func pages_found(index: int) -> int:
	var count := 0
	for page in range(COSTS.size()):
		if skill_pages[index] & (1 << page):
			count += 1
	return count


func knowledge_count() -> int:
	var count := 0
	for id in range(Knowledge.NAMES.size()):
		count += int(knows(id))
	return count


func knowledge_goal(total: int) -> String:
	if unlocked >= TOOLS.size() - 1:
		return "Знания %d/%d\nTab — открытия и устройства" % [knowledge_count(), Knowledge.NAMES.size()]
	var index := unlocked + 1
	if not knows(index - 1):
		return "%s · знание не найдено\nИщи предсказания · Tab — знания" % TOOLS[index]
	var missing := maxi(0, TOOL_PRICES[index] - balance(total))
	return "%s · знание найдено\n%s" % [TOOLS[index], "Tab — создать инструмент" if missing == 0 else "Ещё %d крошек" % missing]


func balance(total: int) -> int:
	var spent := tool_spent + upgrade_spent
	var earned := total + debug_crumbs
	for index in range(completed_contracts()):
		earned += CONTRACT_BONUSES[index]
	return maxi(0, earned - spent)


func build_line(total: int) -> bool:
	if line_stage >= LINE_COSTS.size() or not knows(Knowledge.Id.CONVEYOR if line_stage == 0 else Knowledge.Id.AUTOFEED) or (line_stage == 1 and not sorter_built) or balance(total) < LINE_COSTS[line_stage]:
		return false
	upgrade_spent += LINE_COSTS[line_stage]
	line_stage += 1
	return true


func build_receiver(total: int) -> bool:
	if not knows(Knowledge.Id.RECEIVER) or line_stage == 0 or wide_receiver or balance(total) < RECEIVER_PRICE:
		return false
	upgrade_spent += RECEIVER_PRICE
	wide_receiver = true
	return true


func build_press(total: int) -> bool:
	if press_built or line_stage == 0 or not knows(Knowledge.Id.MACHINE_PRESS) or balance(total) < PRESS_PRICE:
		return false
	upgrade_spent += PRESS_PRICE
	press_built = true
	return true


func build_sorter(total: int) -> bool:
	if sorter_built or not press_built or not knows(Knowledge.Id.SORTER) or balance(total) < SORTER_PRICE:
		return false
	upgrade_spent += SORTER_PRICE
	sorter_built = true
	return true


func recipe_status(id: int, total: int) -> Dictionary:
	var built := false
	var cost := 0
	var prerequisite := ""
	if id < 3:
		built = unlocked >= id + 1
		cost = TOOL_PRICES[id + 1]
		if unlocked < id:
			prerequisite = "Сначала создай: %s" % TOOLS[id]
	elif id < 6:
		var level := levels[id - 3]
		built = level >= COSTS.size()
		cost = 0 if built else COSTS[level]
	elif id == Knowledge.Id.CONVEYOR:
		built = line_stage > 0
		cost = LINE_COSTS[0]
	elif id == Knowledge.Id.MACHINE_PRESS:
		built = press_built
		cost = PRESS_PRICE
		if line_stage == 0:
			prerequisite = "Сначала построй конвейер"
	elif id == Knowledge.Id.SORTER:
		built = sorter_built
		cost = SORTER_PRICE
		if not press_built:
			prerequisite = "Сначала установи автоматический пресс"
	elif id == Knowledge.Id.AUTOFEED:
		built = line_stage >= 2
		cost = LINE_COSTS[1]
		if not sorter_built:
			prerequisite = "Сначала установи сортировщик"
	else:
		built = wide_receiver
		cost = RECEIVER_PRICE
		if line_stage == 0:
			prerequisite = "Сначала построй конвейер"
	var available := knows(id) and not built and prerequisite.is_empty() and balance(total) >= cost
	var status := "Неизвестно · найди предсказание"
	if knows(id):
		status = "Создано" if built else prerequisite if not prerequisite.is_empty() else "Доступно создание" if available else "Знание найдено · нужно %d крошек" % cost
		if id >= 3 and id < 6:
			status = "Уровень %d/3 · %s" % [levels[id - 3], status]
	return {"known": knows(id), "built": built, "available": available, "cost": cost, "status": status}


func completed_contracts() -> int:
	var count := 0
	for target in CONTRACT_TARGETS:
		if line_processed >= target:
			count += 1
	return count


func buy_skill(index: int, total: int) -> bool:
	if index < 0 or index >= levels.size():
		return false
	var level := levels[index]
	if level >= COSTS.size() or not knows(Knowledge.Id.GRIP + index) or COSTS[level] > balance(total):
		return false
	upgrade_spent += COSTS[level]
	levels[index] += 1
	return true


func capacity() -> int:
	return capacity_for(tool)


func capacity_for(index: int) -> int:
	return TOOL_CAPACITY[index] + GRIP_BONUS[levels[0]]


func pickup_radius() -> float:
	return 0.20 + tool * 0.27 + levels[0] * 0.16 + (0.10 if parts >= 1 else 0.0)


func hint_range() -> float:
	return 4.6 + levels[2] + (1.0 if parts >= 4 else 0.0)


func windup(fast_effect: bool, for_tool: int = -1) -> float:
	var index := tool if for_tool < 0 else for_tool
	var duration := TOOL_WINDUP[index] * (1.0 - 0.15 * levels[1]) * (0.90 if parts >= 3 else 1.0)
	return duration * 0.70 if fast_effect else duration


func recovery(for_tool: int = -1) -> float:
	var index := tool if for_tool < 0 else for_tool
	return TOOL_RECOVERY[index] * (1.0 - 0.15 * levels[1]) * (0.92 if parts >= 2 else 1.0)


func cycle_time(index: int) -> float:
	return windup(false, index) + recovery(index)


func load_config(config: ConfigFile, total: int) -> void:
	unlocked = clampi(int(config.get_value("workshop", "unlocked", 0)), 0, TOOLS.size() - 1)
	tool_spent = maxi(0, int(config.get_value("workshop", "tool_spent", 0)))

	tool = clampi(int(config.get_value("workshop", "tool", unlocked)), 0, unlocked)
	for index in range(levels.size()):
		levels[index] = clampi(int(config.get_value("workshop", "skill_%d" % index, 0)), 0, COSTS.size())
	line_stage = clampi(int(config.get_value("workshop", "line_stage", 0)), 0, LINE_COSTS.size())
	line_processed = maxi(0, int(config.get_value("workshop", "line_processed", 0)))
	automatic_feed = bool(config.get_value("workshop", "automatic_feed", true))
	receiver_permit = bool(config.get_value("workshop", "receiver_permit", false))
	wide_receiver = bool(config.get_value("workshop", "wide_receiver", false))
	parts = clampi(int(config.get_value("workshop", "parts", 0)), 0, PARTS.size())
	var version := int(config.get_value("workshop", "balance_version", 1))
	var saved: PackedInt32Array = config.get_value("workshop", "blueprint_fragments", PackedInt32Array())
	var saved_masks: PackedInt32Array = config.get_value("workshop", "fragment_masks", PackedInt32Array())
	var saved_pages: PackedInt32Array = config.get_value("workshop", "skill_pages", PackedInt32Array())
	var old_complete := clampi(int(config.get_value("workshop", "blueprints", unlocked)), unlocked, TOOLS.size() - 1)
	for index in range(1, TOOLS.size()):
		var needed := BLUEPRINT_COUNTS[index]
		if version >= BALANCE_VERSION and index < saved_masks.size():
			fragment_masks[index] = saved_masks[index] & ((1 << needed) - 1)
		else:
			var found := needed if index <= old_complete else (mini(saved[index], needed) if index < saved.size() else 0)
			fragment_masks[index] = (1 << found) - 1
		blueprint_fragments[index] = 0
		for piece in range(needed):
			if fragment_masks[index] & (1 << piece):
				blueprint_fragments[index] += 1
	for index in range(levels.size()):
		skill_pages[index] = saved_pages[index] & 7 if index < saved_pages.size() else (1 << levels[index]) - 1
	_update_blueprints()
	# Keep old purchases at their historical prices when migrating saves.
	upgrade_spent = maxi(0, int(config.get_value("workshop", "upgrade_spent", 0)))
	if not config.has_section_key("workshop", "upgrade_spent"):
		var old_costs := [10, 26, 55]
		for level in levels:
			for step in range(level):
				upgrade_spent += old_costs[step]
		if wide_receiver:
			upgrade_spent += RECEIVER_PRICE
		for step in range(line_stage):
			upgrade_spent += [35, 80][step]

	press_built = bool(config.get_value("workshop", "press_built", line_stage > 0))
	sorter_built = bool(config.get_value("workshop", "sorter_built", int(config.get_value("batch", "number", 1)) >= 2 and line_stage > 0))
	knowledge = int(config.get_value("workshop", "knowledge", 0)) & ((1 << Knowledge.NAMES.size()) - 1)
	if not config.has_section_key("workshop", "knowledge"):
		for index in range(1, TOOLS.size()):
			if blueprint_fragments[index] > 0 or unlocked >= index:
				learn(index - 1)
		for index in range(SKILLS.size()):
			if skill_pages[index] != 0 or levels[index] > 0:
				learn(Knowledge.Id.GRIP + index)
		if line_stage > 0 or int(config.get_value("progress", "gold", 0)) > 0:
			learn(Knowledge.Id.CONVEYOR)
		if press_built:
			learn(Knowledge.Id.MACHINE_PRESS)
		if sorter_built:
			learn(Knowledge.Id.SORTER)
		if line_stage >= 2 or bool(config.get_value("sorting", "blueprint", false)):
			learn(Knowledge.Id.AUTOFEED)
		if receiver_permit or wide_receiver:
			learn(Knowledge.Id.RECEIVER)


func save_config(config: ConfigFile) -> void:
	config.set_value("workshop", "knowledge", knowledge)
	config.set_value("workshop", "press_built", press_built)
	config.set_value("workshop", "sorter_built", sorter_built)
	config.set_value("workshop", "balance_version", BALANCE_VERSION)
	config.set_value("workshop", "fragment_masks", fragment_masks)
	config.set_value("workshop", "skill_pages", skill_pages)
	config.set_value("workshop", "upgrade_spent", upgrade_spent)
	config.set_value("workshop", "tool", tool)
	config.set_value("workshop", "unlocked", unlocked)
	config.set_value("workshop", "tool_spent", tool_spent)
	for index in range(levels.size()):
		config.set_value("workshop", "skill_%d" % index, levels[index])
	config.set_value("workshop", "line_stage", line_stage)
	config.set_value("workshop", "line_processed", line_processed)
	config.set_value("workshop", "automatic_feed", automatic_feed)
	config.set_value("workshop", "blueprints", blueprints)
	config.set_value("workshop", "blueprint_fragments", blueprint_fragments)
	config.set_value("workshop", "parts", parts)
	config.set_value("workshop", "receiver_permit", receiver_permit)
	config.set_value("workshop", "wide_receiver", wide_receiver)
