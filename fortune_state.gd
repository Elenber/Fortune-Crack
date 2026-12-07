extends RefCounted

const Content = preload("res://fortunes.gd")
const WorkshopProgress = preload("res://workshop_progress.gd")
const SAVE_PATH = "user://fortune_crack_v1.cfg"
const BATCH_GOLD_COUNT := 3
const EFFECT_LENGTH = 5
const GOLD_COUNT = 6
const EFFECT_NOTE_START := 40
const GOLD_NOTE_START := 46
const EXTRA_NOTE_START := 52
const EXTRA_NOTE_COUNT := 160
const NOTE_COUNT := EXTRA_NOTE_START + EXTRA_NOTE_COUNT
const SORTED_GOLD_ID := -2
const SORT_GOLD_AT := 48
const RARITY_NAMES: Array[String] = ["Обычное", "Необычное", "Редкое", "Золотое"]
const RARITY_COUNTS: Array[int] = [120, 64, 16]
const NOTE_ROLL_LIMIT := 0.30 # 13% effects + 17% predictions; 70% have no note.

enum Kind { NORMAL, BUFF, CURSE, GOLD, EMPTY, KNOWLEDGE }

static var development_session := false
var factory_modules: Array = []
var factory_scanned := {}
var debug_crumbs := 0

static func save_path() -> String:
	return SAVE_PATH.get_basename() + "_dev.cfg" if OS.is_debug_build() and development_session else SAVE_PATH

var total: int = 0
var gold: int = 0
var effect: int = -1
var effect_left: int = 0
var first_gold_at: int = 0
var carried: int = 0
var batch := 1
var batch_size := 275000
var stock_target := 275000
var batch_cracks := 0
var batch_gold := 0
var gold_sources := 0
var batch_treasures := PackedInt32Array()
var carried_ids := PackedInt32Array()
var remaining_ids := PackedInt32Array()
var has_layout := false
var line_queue := 0
var sorting := false
var inspected := 0
var sort_tray := 0
var sort_gold_emitted := false
var sort_gold_in_tray := false
var sort_blueprint := false
var research_find := ""
var research_seed := 0
var line_ids := PackedInt32Array()
var sort_tray_ids := PackedInt32Array()
var cookie_rolls := {}
var permit_cookie := -1
var discovered := PackedInt32Array()
var mounted := PackedInt32Array()
var findings_log := PackedStringArray()
var first_gold_cookie := -1
var gold_note_ids := PackedInt32Array()
var rng := RandomNumberGenerator.new()
var workshop := WorkshopProgress.new()


func _init() -> void:
	research_seed = randi_range(1, 2000000000)


func variety() -> int:
	if gold >= 3:
		return 2
	return 1 if gold >= 1 else 0


func crack(treasure_slot: int = -1, apply_effects: bool = true, cookie_id: int = -1) -> Dictionary:
	total += 1
	var identity := cookie_id if cookie_id >= 0 else 1000000000 + total
	var contents := RandomNumberGenerator.new()
	contents.seed = research_seed + identity * 32452843 + 9973
	var roll := contents.randf()
	research_find = workshop.find_parts(identity, research_seed)
	batch_cracks += 1
	if apply_effects and effect_left > 0:
		effect_left -= 1
		if effect_left == 0:
			effect = -1

	var site := treasure_slot
	if site >= 0 and not has_gold_source(site):
		_prepare_gold_notes()
		gold_sources |= 1 << site
		batch_gold += 1
		if first_gold_at == 0:
			first_gold_at = total
		var id := gold_note_ids[site]
		if not discovered.has(id):
			gold = mini(GOLD_COUNT, gold + 1)
		return _record_note(id)

	if workshop.last_knowledge >= 0:
		return knowledge_note(workshop.last_knowledge)

	if roll < 0.08:
		return _effect_note(contents.randi_range(EFFECT_NOTE_START, EFFECT_NOTE_START + 2), apply_effects)
	if roll < 0.084:
		return _effect_note(EFFECT_NOTE_START + 4, apply_effects, contents.randi_range(24, 48))
	if roll < 0.107:
		return _effect_note(EFFECT_NOTE_START + 3, apply_effects)
	if roll < 0.13:
		return _effect_note(EFFECT_NOTE_START + 5, apply_effects)
	if roll < NOTE_ROLL_LIMIT:
		return _record_note(_pick_normal_note(contents))
	return {"kind": Kind.EMPTY, "title": "", "body": ""}


static func knowledge_note(id: int) -> Dictionary:
	var catalog = WorkshopProgress.Knowledge
	return {"kind": Kind.KNOWLEDGE, "title": catalog.NAMES[id], "body": catalog.PREDICTIONS[id] + "\n\nTab — эффект и создание", "knowledge_id": id, "new": true, "rarity": 2}


func _prepare_gold_notes() -> void:
	if gold_note_ids.size() == BATCH_GOLD_COUNT:
		return
	# Assign every remaining quest note together, so searching in a
	# different order cannot change the contents of a golden cookie.
	var missing := PackedInt32Array()
	for id in range(GOLD_NOTE_START, EXTRA_NOTE_START):
		if not discovered.has(id):
			missing.append(id)
	var contents := RandomNumberGenerator.new()
	contents.seed = research_seed + batch * 7919
	for site in range(BATCH_GOLD_COUNT):
		if has_gold_source(site):
			gold_note_ids.append(-1)
		elif not missing.is_empty():
			gold_note_ids.append(missing[0])
			missing.remove_at(0)
		else:
			gold_note_ids.append(contents.randi_range(GOLD_NOTE_START, EXTRA_NOTE_START - 1))


func has_gold_source(site: int) -> bool:
	return (gold_sources & (1 << site)) != 0


func _effect_note(id: int, apply_effects: bool, supplied: int = 36) -> Dictionary:
	if id == EFFECT_NOTE_START + 4:
		var reward := _record_note(id)
		reward["added_cookies"] = supplied
		return reward
	if apply_effects:
		effect = id - EFFECT_NOTE_START
		effect_left = EFFECT_LENGTH
	return _record_note(id)


func _pick_normal_note(contents: RandomNumberGenerator) -> int:
	# No preference for missing collection entries. Rare notes remain rare
	# until the player opens a cookie which actually contains one.
	var roll := contents.randf()
	var index := 0
	if roll < 0.80:
		index = contents.randi_range(0, 119)
	elif roll < 0.985:
		index = contents.randi_range(120, 183)
	else:
		index = contents.randi_range(184, 199)
	return index if index < EFFECT_NOTE_START else index + EXTRA_NOTE_START - EFFECT_NOTE_START


static func note_rarity(id: int) -> int:
	if id >= GOLD_NOTE_START and id < EXTRA_NOTE_START:
		return 3
	if id >= 196:
		return 2
	if id >= 132:
		return 1
	return 0


func rarity_found(rarity: int) -> int:
	var count := 0
	for id in discovered:
		if (id < EFFECT_NOTE_START or id >= EXTRA_NOTE_START) and note_rarity(id) == rarity:
			count += 1
	return count


static func note_details(id: int) -> Dictionary:
	if id < EFFECT_NOTE_START:
		return {"kind": Kind.NORMAL, "title": "", "body": Content.NOTES[id]}
	if id < GOLD_NOTE_START:
		var index := id - EFFECT_NOTE_START
		return {"kind": Kind.BUFF if index < 3 else Kind.CURSE, "title": Content.EFFECT_NAMES[index],
			"body": Content.EFFECT_NOTES[index]}
	if id < EXTRA_NOTE_START:
		var index := id - GOLD_NOTE_START
		return {"kind": Kind.GOLD, "title": Content.GOLD_TITLES[index], "body": Content.GOLD_NOTES[index]}
	return {"kind": Kind.NORMAL, "title": "", "body": Content.EXTRA_NOTES[id - EXTRA_NOTE_START]}


func _record_note(id: int) -> Dictionary:
	var reward := note_details(id)
	reward["id"] = id
	reward["rarity"] = note_rarity(id)
	reward["new"] = not discovered.has(id)
	if reward["new"]:
		discovered.append(id)

	return reward


func mount_discovered_notes() -> int:
	var count := discovered.size() - mounted.size()
	mounted = discovered.duplicate()
	return count


func record_finding(text: String) -> void:
	findings_log.append(text)
	if findings_log.size() > 80:
		findings_log.remove_at(0)


func load_progress() -> void:
	var config := ConfigFile.new()
	if config.load(save_path()) != OK:
		return
	factory_modules = config.get_value("factory", "modules", [])
	factory_scanned = config.get_value("factory", "scanned", {})
	total = maxi(0, int(config.get_value("progress", "total", 0)))
	workshop.debug_crumbs = int(config.get_value("development", "crumbs", 0)) if development_session and OS.is_debug_build() else 0
	carried = maxi(0, int(config.get_value("progress", "carried", 0)))
	gold = clampi(int(config.get_value("progress", "gold", 0)), 0, GOLD_COUNT)
	first_gold_at = clampi(int(config.get_value("progress", "first_gold_at", 0)), 0, total)
	has_layout = config.has_section_key("batch", "remaining_ids")
	batch = maxi(1, int(config.get_value("batch", "number", 1)))
	batch_size = int(config.get_value("batch", "size", 720))
	stock_target = int(config.get_value("batch", "stock_target", 300000 if batch_size >= 300000 else 275000))
	batch_cracks = maxi(0, int(config.get_value("batch", "cracks", 0)))
	batch_gold = clampi(int(config.get_value("batch", "gold", mini(gold, 1))), 0, BATCH_GOLD_COUNT)
	gold_sources = int(config.get_value("batch", "gold_sources", (1 << batch_gold) - 1))
	batch_treasures = config.get_value("batch", "treasures", PackedInt32Array())
	carried_ids = config.get_value("batch", "carried_ids", PackedInt32Array())
	remaining_ids = config.get_value("batch", "remaining_ids", PackedInt32Array())
	line_queue = maxi(0, int(config.get_value("batch", "line_queue", 0)))
	line_ids = config.get_value("batch", "line_ids", PackedInt32Array())
	while line_ids.size() < line_queue:
		line_ids.append(-1)
	line_queue = line_ids.size()
	research_seed = int(config.get_value("progress", "research_seed", research_seed))
	var old_stock: PackedInt32Array = config.get_value("slides", "stock", PackedInt32Array())
	remaining_ids.append_array(old_stock)
	# Old roll destinations refer to a different support grid. Repack the
	# remaining cookies once, retaining IDs, discoveries and progression.
	if int(config.get_value("slides", "layout_version", 1)) == preload("res://cookie_support.gd").LAYOUT_VERSION:
		cookie_rolls = config.get_value("slides", "rolls", {})
	permit_cookie = int(config.get_value("slides", "permit_cookie", -1))
	first_gold_cookie = int(config.get_value("batch", "first_gold_cookie", -1))
	gold_note_ids = config.get_value("batch", "gold_note_ids", PackedInt32Array())
	sorting = bool(config.get_value("sorting", "enabled", false))
	inspected = maxi(0, int(config.get_value("sorting", "inspected", 0)))
	sort_tray = clampi(int(config.get_value("sorting", "tray", 0)), 0, 24)
	sort_tray_ids = config.get_value("sorting", "tray_ids", PackedInt32Array())
	while sort_tray_ids.size() < sort_tray:
		sort_tray_ids.append(-1)
	sort_tray = sort_tray_ids.size()
	sort_gold_emitted = bool(config.get_value("sorting", "gold_emitted", false))
	sort_gold_in_tray = bool(config.get_value("sorting", "gold_in_tray", false))
	sort_blueprint = bool(config.get_value("sorting", "blueprint", batch >= 3 or (batch == 2 and batch_gold >= 1)))
	effect_left = clampi(int(config.get_value("progress", "effect_left", 0)), 0, EFFECT_LENGTH)
	effect = clampi(int(config.get_value("progress", "effect", -1)), -1, Content.EFFECT_NAMES.size() - 1)
	if effect_left == 0 or effect == -1 or effect == 4:
		effect = -1
		effect_left = 0
	workshop.load_config(config, total)
	discovered = config.get_value("collection", "discovered", PackedInt32Array())
	mounted = config.get_value("collection", "mounted", PackedInt32Array())
	findings_log = config.get_value("collection", "findings_log", PackedStringArray())
	if findings_log.size() > 80:
		findings_log = findings_log.slice(findings_log.size() - 80)
	if not config.has_section_key("collection", "discovered"):
		for index in range(gold):
			var id := GOLD_NOTE_START + index
			if not discovered.has(id):
				discovered.append(id)



func save_progress() -> Error:
	var config := ConfigFile.new()
	config.set_value("factory", "modules", factory_modules)
	config.set_value("factory", "scanned", factory_scanned)
	if development_session and OS.is_debug_build():
		config.set_value("development", "crumbs", workshop.debug_crumbs)
	config.set_value("progress", "research_seed", research_seed)
	config.set_value("progress", "total", total)
	config.set_value("progress", "carried", carried)
	config.set_value("progress", "gold", gold)
	config.set_value("progress", "effect", effect)
	config.set_value("progress", "effect_left", effect_left)
	config.set_value("progress", "first_gold_at", first_gold_at)
	config.set_value("batch", "number", batch)
	config.set_value("batch", "size", batch_size)
	config.set_value("batch", "stock_target", stock_target)
	config.set_value("batch", "cracks", batch_cracks)
	config.set_value("batch", "gold", batch_gold)
	config.set_value("batch", "gold_sources", gold_sources)
	config.set_value("batch", "treasures", batch_treasures)
	config.set_value("batch", "first_gold_cookie", first_gold_cookie)
	config.set_value("batch", "gold_note_ids", gold_note_ids)
	config.set_value("batch", "carried_ids", carried_ids)
	config.set_value("batch", "remaining_ids", remaining_ids)
	config.set_value("batch", "line_ids", line_ids)
	config.set_value("batch", "line_queue", line_queue)
	config.set_value("slides", "layout_version", preload("res://cookie_support.gd").LAYOUT_VERSION)
	config.set_value("slides", "rolls", cookie_rolls)
	config.set_value("slides", "permit_cookie", permit_cookie)
	config.set_value("sorting", "enabled", sorting)
	config.set_value("sorting", "inspected", inspected)
	config.set_value("sorting", "tray_ids", sort_tray_ids)
	config.set_value("sorting", "tray", sort_tray)
	config.set_value("sorting", "gold_emitted", sort_gold_emitted)
	config.set_value("sorting", "gold_in_tray", sort_gold_in_tray)
	config.set_value("sorting", "blueprint", sort_blueprint)
	config.set_value("collection", "discovered", discovered)
	config.set_value("collection", "mounted", mounted)
	config.set_value("collection", "findings_log", findings_log)
	workshop.save_config(config)
	return config.save(save_path())


# Read-only scanner: same seeds/thresholds as crack; never discovers or rolls loot.
func contents_kind(id: int) -> int:
	if id == SORTED_GOLD_ID or id == first_gold_cookie or batch_treasures.has(id):
		return Kind.GOLD
	if id == permit_cookie and id >= 0:
		return Kind.KNOWLEDGE
	var research := RandomNumberGenerator.new()
	research.seed = research_seed + id * 104729
	var chance := research.randf()
	for probability in WorkshopProgress.Knowledge.CHANCES:
		chance -= probability
		if chance < 0:
			return Kind.KNOWLEDGE
	var contents := RandomNumberGenerator.new()
	contents.seed = research_seed + id * 32452843 + 9973
	var roll := contents.randf()
	if roll < 0.08:
		return Kind.BUFF
	if roll < 0.13:
		return Kind.CURSE
	return Kind.NORMAL if roll < NOTE_ROLL_LIMIT else Kind.EMPTY
