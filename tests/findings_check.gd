extends SceneTree

# Run in a copy with application/config/name="Fortune Crack Checks".
# The guard prevents these save roundtrips from touching a player's progress.
const State = preload("res://fortune_state.gd")
const Kitchen = preload("res://kitchen.gd")
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func _run() -> void:
	if ProjectSettings.get_setting("application/config/name") != "Fortune Crack Checks" or State.SAVE_PATH != "res://verification-save.cfg":
		push_error("Use the isolated verification project; player saves must not be modified.")
		quit(2)
		return
	_check_progression()
	_check_knowledge()
	_check_rarity()
	var fresh := ConfigFile.new()
	fresh.set_value("progress", "total", 0)
	_check(fresh.save(State.SAVE_PATH) == OK, "Could not initialize isolated save")
	var main := Kitchen.new() as Node3D
	var started := Time.get_ticks_usec()
	root.add_child(main)
	var startup_ms := (Time.get_ticks_usec() - started) / 1000.0
	_check_cookie_assets(main)

	var shore_height := 0.0
	for slot in range(26, main.world.support.positions.size()):
		var point: Vector3 = main.world.support.positions[slot]
		if main.world.support._clearance(Vector2(point.x, point.z)) < 0.65:
			shore_height = maxf(shore_height, main.world.support._surface(slot))
	_check(shore_height < 1.0, "Pile forms a tall wall next to a cleared aisle")
	print("SHORE_CHECK ", JSON.stringify({"highest_near_clear_area": shore_height}))
	main.state = State.new()
	main.state.research_seed = 123456
	main.world.treasure_ids.clear()
	main.world.first_gold_id = -1
	var batch := PackedInt32Array()
	var parts := 0
	var supplies := 0
	var notes := 0
	for id in range(1, 5000):
		var probe := State.new()
		probe.research_seed = 123456
		var reward := probe.crack(-1, true, id)
		if parts < 3 and not probe.research_find.is_empty():
			batch.append(id)
			parts += 1
		elif supplies == 0 and reward.get("added_cookies", 0) > 0:
			batch.append(id)
			supplies += 1
		elif notes < 2 and reward["kind"] == State.Kind.NORMAL and reward.get("rarity", 0) > 0:
			batch.append(id)
			notes += 1
		if parts == 3 and supplies == 1 and notes == 2:
			break
	_check(parts == 3 and supplies == 1 and notes == 2, "Mixed batch fixture not found")
	var expected := State.new()
	expected.research_seed = 123456
	var expected_parts := PackedStringArray()
	var supplied := 0
	var expected_notes := PackedStringArray()
	var expected_empty := 0
	for id in batch:
		var reward := expected.crack(-1, true, id)
		if reward["kind"] == State.Kind.EMPTY:
			expected_empty += 1
		if not expected.research_find.is_empty():
			expected_parts.append(expected.research_find)
		supplied += int(reward.get("added_cookies", 0))
		if reward.get("new", false) and reward["kind"] == State.Kind.NORMAL and reward.get("rarity", 0) > 0:
			expected_notes.append(reward["body"])
	var result: Dictionary = main._crack_stock(batch)
	_check(result["research_finds"] == expected_parts, "Grouped strike lost a blueprint/skill finding")
	_check(result["empty_count"] == expected_empty, "Grouped strike counted blank cookies incorrectly")
	_check(result["supplied"] == supplied and supplied > 0, "Mixed strike lost its supply")
	var history := "\n".join(main.state.findings_log)
	for finding in expected_parts:
		_check(history.contains(finding), "Journal lost a part/page finding")
	for body in expected_notes:
		_check(history.contains(body), "Journal lost a full note text")
	_check(history.contains("+%d" % supplied), "Supply was overwritten by another notification")
	_check(main.research_queue.size() >= expected_parts.size() + 1, "Mixed findings did not enter separate notifications")
	main._set_main_menu(false)
	main._set_workshop(true)
	main.knowledge_page.set_current_tab(2)
	_check(main.knowledge_page.journal.text.contains(expected_parts[0]), "Unified workshop journal did not receive the finding")
	main._save()
	var restored := State.new()
	restored.load_progress()
	_check(restored.findings_log == main.state.findings_log, "Findings did not survive save/load")
	_check(restored.workshop.fragment_masks == main.state.workshop.fragment_masks, "Blueprint parts changed on save/load")
	_check(restored.workshop.skill_pages == main.state.workshop.skill_pages, "Skill pages changed on save/load")
	_check(restored.remaining_ids == main.world.cookie_ids, "Remaining cookie IDs changed on save/load")
	_check(restored.cookie_rolls == main.world.support.relocations, "Supply placements changed on save/load")
	var timings: Array[float] = []
	for attempt in range(5):
		started = Time.get_ticks_usec()
		_check(main.state.save_progress() == OK, "Save failed")
		timings.append((Time.get_ticks_usec() - started) / 1000.0)
	var pickup_timings: Array[float] = []
	for attempt in range(5):
		started = Time.get_ticks_usec()
		main._pick_cookie(0)
		pickup_timings.append((Time.get_ticks_usec() - started) / 1000.0)
	_check(main.save_pending, "Rapid pickups must queue a save")
	main._set_main_menu(true)
	_check(not main.save_pending, "Opening the menu must flush the pending save")
	main._set_main_menu(false)
	var picked := State.new()
	picked.load_progress()
	_check(picked.carried_ids == main.state.carried_ids, "Picked cookie IDs did not survive reload")
	_check(picked.remaining_ids == main.world.cookie_ids, "Picked cookies returned to the pile on reload")
	var old_save := ConfigFile.new()
	_check(old_save.load(State.SAVE_PATH) == OK, "Could not read verification save")
	old_save.erase_section_key("collection", "findings_log")
	_check(old_save.save(State.SAVE_PATH) == OK, "Could not write legacy fixture")
	var legacy := State.new()
	legacy.load_progress()
	_check(legacy.findings_log.is_empty(), "Old save must load with an empty journal")
	_check(legacy.total == main.state.total, "Old-save progress changed")
	# Check the actual loot distribution, not just the threshold constant.
	var loot_check := State.new()
	loot_check.research_seed = 771234
	var kinds := PackedInt32Array([0, 0, 0, 0, 0, 0])
	var blank_with_part := false
	for id in range(20000):
		var reward := loot_check.crack(-1, false, id)
		kinds[int(reward["kind"])] += 1
		if reward["kind"] == State.Kind.EMPTY and not loot_check.research_find.is_empty():
			blank_with_part = true
	_check(kinds[State.Kind.EMPTY] > 13700 and kinds[State.Kind.EMPTY] < 14300, "Blank-cookie frequency is outside 70% tolerance")
	_check(kinds[State.Kind.NORMAL] > 3100 and kinds[State.Kind.NORMAL] < 3700, "Prediction frequency is outside 17% tolerance")
	_check(blank_with_part, "A missing note must not prevent blueprint/skill finds")
	_check(loot_check.total == 20000 and loot_check.workshop.balance(loot_check.total) == 20000, "Blank cookies stopped rewarding crumbs")
	for site in range(State.BATCH_GOLD_COUNT):
		_check(loot_check.crack(site, false, 30000 + site)["kind"] == State.Kind.GOLD, "Quest gold became a blank cookie")
	print("LOOT_CHECK ", JSON.stringify({"sample": 20000, "kinds": kinds, "blank_with_part": blank_with_part}))
	var highest := 0.0
	var west := INF
	var east := -INF
	for index in range(main.world.poses.size()):
		var pose: Transform3D = main.world.poses[index]
		var cookie: int = main.world.cookie_ids[index]
		highest = maxf(highest, pose.origin.y + main.world.support.upper[cookie])
		west = minf(west, pose.origin.x)
		east = maxf(east, pose.origin.x)
	_check(highest < main.Room.ROOM_HEIGHT - 0.2, "Expanded pile intersects the ceiling")
	_check(west < -30.0 and east > 39.0, "Pile does not span the room")
	print("ROOM_PILE_CHECK ", JSON.stringify({"west": west, "east": east, "highest": highest}))
	for button in main.tools:
		button.tooltip_text = ""
	await process_frame
	await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		_check(image.save_png("res://findings-workshop.png") == OK, "Screenshot failed")
		main._set_workshop(false)
		main._show_reward({"kind": State.Kind.EMPTY})
		await process_frame
		await RenderingServer.frame_post_draw
		image = root.get_texture().get_image()
		_check(image.save_png("res://blank-cookie.png") == OK, "Blank-cookie screenshot failed")
		main.player.position = Vector3(-8.3, 0.05, 2.5)
		main.player.rotation = Vector3.ZERO
		main.player.view.look_at(Vector3(-16, 1.7, -4))
		await process_frame
		await RenderingServer.frame_post_draw
		image = root.get_texture().get_image()
		_check(image.save_png("res://conveyor-shore.png") == OK, "Conveyor-shore screenshot failed")
		main.player.position = Vector3(-2.3, 0.05, -15.8)
		main.player.view.look_at(Vector3(10, 2.0, 0))
		await process_frame
		await RenderingServer.frame_post_draw
		image = root.get_texture().get_image()
		_check(image.save_png("res://rear-shore.png") == OK, "Rear-shore screenshot failed")
	print("FINDINGS_CHECK ", JSON.stringify({"failures": failures, "batch": batch, "parts": expected_parts.size(), "notes": expected_notes.size(), "supplied": supplied, "startup_ms": startup_ms, "save_ms": timings, "pickup_ms": pickup_timings, "remaining": main.world.cookie_ids.size()}))
	await _check_factory(main)
	await _check_development(main)
	main._set_knowledge(false)
	main._set_mode(false)
	_check_repeated_predictions(main)
	# Exercise the real pickup/strike path with a larger upgraded handful.
	main.state.carried_ids.clear()
	main.state.carried = 0
	main.state.workshop.tool = 1
	main.state.workshop.unlocked = 1
	main.state.workshop.levels[0] = 1
	var group_target := -1
	for stack in main.world.support.stacks:
		if stack.size() >= 8 and main.world.present.has(stack.back()) and not main.world.settling.has(stack.back()):
			group_target = int(main.world.present[stack.back()])
			break
	_check(group_target >= 0, "No dense pickup target found")
	if group_target >= 0:
		main.player.position = main.world.poses[group_target].origin + Vector3(0, 0, 1.2)
		main._pick_cookie(group_target)
		_check(main.state.carried == 4, "Upgraded grip/tool did not actually collect four cookies")
		main._pick_cookie(0)
		_check(main.state.carried == 4, "Repeated pickup bypassed upgraded carrying limit")
		var before: int = main.state.total
		main._strike()
		_check(main.state.carried == 0 and main.state.total == before + 4, "Upgraded strike did not process the entire handful")
	main._save()
	# Load an actual 72000-cookie layout through the scene's upgrade path.
	var migration := ConfigFile.new()
	migration.set_value("progress", "total", 123)
	migration.set_value("batch", "size", 72000)
	migration.set_value("batch", "remaining_ids", PackedInt32Array(range(5, 72000)))
	migration.set_value("batch", "carried_ids", PackedInt32Array([0, 1, 2, 3, 4]))
	migration.set_value("slides", "layout_version", 2)
	migration.set_value("slides", "rolls", {28: Vector2i(1, 0)})
	_check(migration.save(State.SAVE_PATH) == OK, "Could not create old-layout fixture")
	var expanded := Kitchen.new() as Node3D
	root.add_child(expanded)
	_check(expanded.state.batch_size == 275000, "Old stock did not expand")
	_check(expanded.world.cookie_ids.size() == 274995, "Upgrade duplicated or lost cookie IDs")
	_check(expanded.state.carried_ids == PackedInt32Array([0, 1, 2, 3, 4]), "Upgrade lost carried cookies")
	_check(expanded.state.total == 123, "Upgrade reset progression")
	expanded._pick_cookie(0)
	_check(expanded.state.carried == 5, "Legacy overflow must be retained without allowing extra pickups")
	_check(expanded.state.cookie_rolls.is_empty(), "Old support-grid coordinates were reused")
	expanded._save()
	var expanded_save := State.new()
	expanded_save.load_progress()
	_check(expanded_save.batch_size == 275000 and expanded_save.remaining_ids.size() == 274995, "Expanded stock did not survive reload")
	expanded.free()
	migration.set_value("batch", "size", 300000)
	migration.set_value("batch", "remaining_ids", PackedInt32Array(range(5, 300000)))
	migration.set_value("batch", "first_gold_cookie", 299999)
	migration.set_value("batch", "treasures", PackedInt32Array([299998, 299997]))
	migration.set_value("slides", "permit_cookie", 299996)
	_check(migration.save(State.SAVE_PATH) == OK, "Could not create 300000-stock fixture")
	var reduced := Kitchen.new() as Node3D
	root.add_child(reduced)
	_check(reduced.world.cookie_ids.size() == 274995, "Old 300000 stock was not reduced by 25000")
	for id in [299999, 299998, 299997, 299996]:
		_check(reduced.world.present.has(id), "Stock reduction removed a quest cookie")
	_check(reduced.state.carried_ids == PackedInt32Array([0, 1, 2, 3, 4]) and reduced.state.total == 123, "Stock reduction changed player progression")
	reduced._save()
	var reduced_save := State.new()
	reduced_save.load_progress()
	_check(reduced_save.stock_target == 275000 and reduced_save.remaining_ids.size() == 274995, "Stock reduction was not persisted")
	reduced.free()
	main.free()
	print("STOCK_MIGRATION_CHECK ", JSON.stringify({"failures": failures}))
	quit(0 if failures == 0 else 1)


func _check_progression() -> void:
	var progress := State.new().workshop
	_check(progress.capacity() == 1, "A new player must hold only one cookie")
	_check(is_equal_approx(progress.cycle_time(0), 0.90), "Starting crack cycle must be 0.90 seconds")
	var previous_capacity := 0
	var previous_cycle := INF
	for tier in range(progress.TOOLS.size()):
		progress.tool = tier
		_check(progress.capacity() > previous_capacity, "A better tool must increase pickup capacity")
		_check(progress.cycle_time(tier) < previous_cycle, "A better tool must crack faster")
		previous_capacity = progress.capacity()
		previous_cycle = progress.cycle_time(tier)
	progress.tool = 0
	_check(not progress.buy_skill(0, 10000), "Grip must require a found skill page")
	progress.learn(progress.Knowledge.Id.GRIP)
	var hand_cycle := progress.cycle_time(0)
	for step in range(3):
		var old_capacity := progress.capacity()
		_check(progress.buy_skill(0, 10000), "Found grip knowledge must unlock purchased capacity upgrades")
		_check(progress.capacity() > old_capacity, "Grip purchase must increase actual capacity")
		_check(is_equal_approx(progress.cycle_time(0), hand_cycle), "Grip must not silently change cracking speed")
	progress.learn(progress.Knowledge.Id.RHYTHM)
	for step in range(3):
		var before := progress.cycle_time(0)
		var old_capacity := progress.capacity()
		_check(progress.buy_skill(1, 10000), "Found rhythm knowledge must unlock speed upgrades")
		_check(progress.cycle_time(0) < before, "Rhythm purchase must reduce the whole crack cycle")
		_check(progress.capacity() == old_capacity, "Rhythm must not change carrying capacity")
	progress.tool = 3
	progress.unlocked = 3
	var config := ConfigFile.new()
	progress.save_config(config)
	var restored := State.new().workshop
	restored.load_config(config, 10000)
	_check(restored.capacity() == 18, "Max progression must carry and crack 18 cookies")
	_check(restored.levels == progress.levels and restored.tool == progress.tool, "Purchased progression did not survive save/load")
	_check(restored.upgrade_spent == progress.upgrade_spent, "Progression migration changed spent currency")
	print("PROGRESSION_CHECK ", JSON.stringify({"start_capacity": 1, "start_cycle": hand_cycle, "max_capacity": restored.capacity(), "max_cycle": restored.cycle_time(3)}))


func _check_knowledge() -> void:
	var progress := State.new().workshop
	var catalog = progress.Knowledge
	_check(not progress.buy_tool(1, 100000), "Tool purchase bypassed missing knowledge")
	_check(progress.learn(catalog.Id.HAMMER), "Future knowledge must be discoverable early")
	_check(not progress.buy_tool(2, 100000), "Future knowledge bypassed tool prerequisites")
	progress.learn(catalog.Id.TONGS)
	_check(progress.buy_tool(1, 100000), "One knowledge must unlock the entire tool recipe")
	_check(not progress.learn(catalog.Id.TONGS), "Duplicate prediction unlocked something twice")
	_check(progress.buy_tool(2, 100000), "Known next recipe could not be purchased")
	_check(not progress.build_line(100000), "Conveyor bypassed missing knowledge")
	progress.learn(catalog.Id.CONVEYOR)
	_check(progress.build_line(100000), "Conveyor recipe did not unlock construction")
	progress.learn(catalog.Id.AUTOFEED)
	_check(not progress.build_line(100000), "Autofeed bypassed machinery prerequisites")
	progress.learn(catalog.Id.MACHINE_PRESS)
	_check(progress.build_press(100000), "Automatic press could not be built")
	progress.learn(catalog.Id.SORTER)
	_check(progress.build_sorter(100000), "Sorter could not be built")
	_check(progress.build_line(100000), "Known autofeed did not become available after prerequisites")
	var legacy := ConfigFile.new()
	legacy.set_value("workshop", "balance_version", 2)
	legacy.set_value("workshop", "fragment_masks", PackedInt32Array([0, 1, 32, 0]))
	legacy.set_value("workshop", "skill_pages", PackedInt32Array([1, 0, 0]))
	legacy.set_value("workshop", "line_stage", 1)
	legacy.set_value("workshop", "upgrade_spent", 777)
	legacy.set_value("batch", "number", 2)
	legacy.set_value("sorting", "blueprint", true)
	var migrated := State.new().workshop
	migrated.load_config(legacy, 100000)
	_check(migrated.knows(catalog.Id.TONGS) and migrated.knows(catalog.Id.HAMMER), "Partial old blueprints were not converted to whole knowledge")
	_check(migrated.knows(catalog.Id.GRIP), "Old skill page did not unlock the branch")
	_check(migrated.press_built and migrated.sorter_built and migrated.knows(catalog.Id.AUTOFEED), "Old conveyor abilities were lost")
	_check(migrated.upgrade_spent == 777, "Migration changed historical spending")
	var saved := ConfigFile.new()
	migrated.save_config(saved)
	var loaded := State.new().workshop
	loaded.load_config(saved, 100000)
	_check(loaded.knowledge == migrated.knowledge and loaded.press_built and loaded.sorter_built, "Knowledge did not survive save/load")
	var blank := State.new().workshop
	blank.load_config(ConfigFile.new(), 0)
	_check(blank.knowledge == 0 and not blank.press_built, "New game received free knowledge")
	print("KNOWLEDGE_CHECK ", JSON.stringify({"failures": failures, "legacy_known": loaded.knowledge_count()}))


func _check_rarity() -> void:
	var discoveries := 0
	var early_late_recipes := 0
	for sample in range(128):
		var progress := State.new().workshop
		for cookie in range(200):
			progress.find_parts(cookie, 90013 + sample * 7919)
		discoveries += progress.knowledge_count()
		if progress.knows(progress.Knowledge.Id.PRESS_TOOL) or progress.knows(progress.Knowledge.Id.SORTER) or progress.knows(progress.Knowledge.Id.AUTOFEED):
			early_late_recipes += 1
	var average := float(discoveries) / 128.0
	_check(average > 0.8 and average < 2.0, "Early knowledge progression is outside the intended 1–2 discoveries")
	_check(early_late_recipes < 16, "Late machines remain too common in the first 200 cookies")
	print("RARITY_CHECK ", JSON.stringify({"average_unique_after_200": average, "samples": 128, "samples_with_late_recipe": early_late_recipes}))


func _check_repeated_predictions(main: Node3D) -> void:
	var first_by_note := {}
	var first := -1
	var duplicate := -1
	var other := -1
	var effect_cookie := -1
	var effect_note := -1
	for cookie in range(1, 3000):
		var probe := State.new()
		probe.research_seed = 123456
		var reward := probe.crack(-1, true, cookie)
		if not probe.research_find.is_empty():
			continue
		if effect_cookie < 0 and reward["kind"] == State.Kind.BUFF:
			effect_cookie = cookie
			effect_note = reward["id"]
		if reward["kind"] != State.Kind.NORMAL:
			continue
		var note: int = reward["id"]
		if first < 0 and first_by_note.has(note):
			first = first_by_note[note]
			duplicate = cookie
		elif first >= 0 and not first_by_note.has(note):
			other = cookie
		first_by_note[note] = cookie
		if first >= 0 and other >= 0 and effect_cookie >= 0:
			break
	_check(first >= 0 and duplicate >= 0 and other >= 0 and effect_cookie >= 0, "Could not prepare duplicate prediction fixture")
	main.state = State.new()
	main.state.research_seed = 123456
	var fresh: Dictionary = main._crack_stock(PackedInt32Array([first]))
	main._show_reward(fresh["best"])
	var text: String = main.note_body.text
	var duration: float = main.note_timer
	var repeated: Dictionary = main._crack_stock(PackedInt32Array([duplicate]))
	main._show_reward(repeated["best"])
	_check(repeated["best"]["kind"] == State.Kind.EMPTY and repeated["discoveries"] == 0, "Repeated prediction was selected for display")
	_check(main.note_body.text == text and main.note_timer == duration, "Repeated prediction interrupted the current card")
	main.state.discovered.append(effect_note)
	var mixed: Dictionary = main._crack_stock(PackedInt32Array([effect_cookie, other]))
	_check(mixed["best"]["kind"] == State.Kind.NORMAL and mixed["best"].get("new", false), "Repeated effect displaced a new prediction")
	_check(main.state.effect >= 0 and main.state.effect_left > 0, "Hiding a repeated buff disabled its effect")
	for id in range(State.GOLD_NOTE_START, State.EXTRA_NOTE_START):
		if not main.state.discovered.has(id):
			main.state.discovered.append(id)
	main.state.gold = State.GOLD_COUNT
	var golden: Dictionary = main._crack_stock(PackedInt32Array([State.SORTED_GOLD_ID]))
	_check(golden["has_gold"] and main.state.batch_gold == 1, "Hiding a repeated golden prediction lost quest progress")
	_check(golden["best"]["kind"] == State.Kind.EMPTY, "Repeated golden prediction was selected for display")
	print("DUPLICATE_CHECK ", JSON.stringify({"failures": failures, "repeat_cookie": duplicate}))

func _check_factory(main) -> void:
	main._set_workshop(false)
	main.state.total = 10000
	for id in range(6, 11):
		main.state.workshop.learn(id)
	main._create_from_knowledge(6)
	_check(main.factory.modules.is_empty(), "Selecting a recipe must not build remotely")
	main.player.position = Vector3(0, 0.05, 18)
	main.player.view.look_at(Vector3(0, 0, 14))
	await physics_frame
	_check(main._try_construct(), "Free placement failed through hammer action")
	_check(main.factory.modules.size() == 1 and main.factory.modules[0]["position"] == Vector3(0, 0, 14), "Hammer used a fixed installation site")
	_check(not main._try_construct(), "Overlapping construction succeeded")
	_check(main.state.workshop.line_stage == 0, "Free construction modified the legacy production line")
	main.set_process(false)
	var factory = main.factory
	var progress = main.state.workshop
	_check(factory.place(8, Vector3(0, 0, 12), 0, progress, main.state.total, main.player.position), "Sorter placement failed")
	main.player.position = Vector3(0, 0.05, 14)
	_check(factory.place(7, Vector3(0, 0, 10), 0, progress, main.state.total, main.player.position), "Destroyer placement failed")
	main.player.position = Vector3(4, 0.05, 16)
	_check(factory.place(10, Vector3(2, 0, 12), 0, progress, main.state.total, main.player.position), "Storage placement failed")
	_check(not factory.place(6, Vector3(42, 0, 14), 0, progress, main.state.total, main.player.position), "Construction outside the room succeeded")
	_check(not factory.placement_reason(Vector3(4, 0, 8), Vector3(0, 0, 8)).is_empty(), "Workbench overlap was accepted")
	_check(not factory.placement_reason(Vector3(10, 0, -6), Vector3(10, 0, -2)).is_empty(), "Pile overlap was accepted")
	# Scanner must agree with real, newly discovered contents and leave progression untouched.
	var scan := State.new()
	scan.research_seed = main.state.research_seed
	for id in range(100):
		var probe := State.new()
		probe.research_seed = scan.research_seed
		_check(scan.contents_kind(id) == probe.crack(-1, false, id)["kind"], "Sorter scanner disagrees with contents")
	_check(scan.total == 0 and scan.workshop.knowledge_count() == 0, "Scanning awarded discoveries")
	var stock: PackedInt32Array = main.world.take_for_line(2)
	_check(stock.size() == 2, "Factory fixture could not obtain physical cookies")
	var first_kind: int = main.state.contents_kind(stock[0])
	factory.modules[1]["filter"] = factory.KIND_ORDER.find(first_kind)
	factory.load_cookies(0, stock)
	var before: int = main.state.total
	factory.step(main)
	_check(factory.modules[1]["ids"].size() == 1 and factory.modules[2]["ids"].is_empty(), "Cookie moved more than one edge per tick")
	for tick in range(5):
		factory.step(main)
	var matched := 0
	for id in stock:
		if main.state.contents_kind(id) == first_kind:
			matched += 1
	_check(factory.modules[3]["ids"].size() == matched, "Sorter failed to route selected contents to side storage")
	_check(main.state.total == before + 2 - matched, "Destroyer failed to reward exactly its own cookies")
	_check(factory.count_cookies() + main.state.total - before == 2, "Network duplicated or lost a physical cookie")
	_check(not factory.dismantle(3, progress), "Dismantling erased stored cookies")
	main._save()
	var restored := State.new()
	restored.load_progress()
	_check(restored.factory_modules == factory.modules, "Module positions/rotation/filter/queues changed on save/load")
	var restored_network = main.Factory.new()
	root.add_child(restored_network)
	restored_network.restore(restored.factory_modules)
	_check(restored_network.count_cookies() == matched, "Reloaded network lost stored physical cookies")
	restored_network.free()
	var restored_stock: PackedInt32Array = factory.take_cookies(3, 128)
	main.state.carried_ids.append_array(restored_stock)
	main.state.carried = main.state.carried_ids.size()
	# Backpressure: a sorter never drops a cookie when its filtered branch is full.
	factory.modules[1]["ids"] = stock.slice(0, 1)
	factory.modules[3]["ids"] = PackedInt32Array(range(128))
	factory.step(main)
	_check(factory.modules[1]["ids"].size() == 1, "Full storage lost a sorted cookie")
	factory.modules[1]["ids"] = PackedInt32Array()
	factory.modules[3]["ids"] = PackedInt32Array()
	# The modular sorter must also support the second case's golden-cookie objective.
	main.state.batch = 2
	main.state.inspected = State.SORT_GOLD_AT - 1
	main.state.gold_sources = 0
	main.state.first_gold_cookie = -1
	main.state.sort_gold_emitted = false
	var quest_stock: PackedInt32Array = main.world.take_for_line(1)
	var quest_id: int = quest_stock[0]
	factory.modules[1]["ids"] = quest_stock.duplicate()
	factory.modules[1]["filter"] = factory.KIND_ORDER.find(State.Kind.GOLD)
	factory.step(main)
	_check(main.state.first_gold_cookie == quest_id and factory.modules[3]["ids"] == quest_stock, "Modular sorter did not reveal the actual golden cookie for case 2")
	var inspected_before: int = main.state.inspected
	factory.modules[1]["ids"] = factory.take_cookies(3, 1)
	factory.step(main)
	_check(main.state.inspected == inspected_before, "Repeated sorting counted the same physical cookie twice")
	var golden: PackedInt32Array = factory.take_cookies(3, 1)
	_check(main._crack_stock(golden)["has_gold"], "Golden cookie from modular sorter did not advance the case")
	main.state.batch = 1
	main.state.first_gold_cookie = -1
	main.world.first_gold_id = -1
	main._set_workshop(true)
	main.knowledge_page.set_current_tab(1)
	await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://knowledge-page.png")
	main._set_workshop(false)
	main._set_mode(false)
	main.player.position = Vector3(6, 0.05, 19)
	main.player.view.look_at(Vector3(0, 0.9, 12))
	await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://free-factory.png")
	main.player.position = Vector3(6, 0.05, 19)
	main._set_mode(true)
	main.player.view.look_at(Vector3(6, 0, 15))
	await physics_frame
	await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://construction-preview.png")
	main._set_mode(false)
	main.set_process(true)
	if DisplayServer.get_name() != "headless":
		main.paper.hide()
		main.research_queue.clear()
		main.research_timer = 0.0
		main.research_toast.hide()
		main._refresh_interface()
		main.player.position = Vector3(-3.3, 0.05, 7.5)
		main.player.view.look_at(Vector3(2, 1.1, -1))
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://cozy-cookie-gameplay.png")
		var view: Transform3D = main.player.view.global_transform
		main.world.break_held(Transform3D(view.basis, view * Vector3(0.15, -0.18, -0.85)), 1, 0, false, false)
		_check(main.world.fragments.size() >= 2, "Cracking did not spawn two fracture shells")
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://cozy-cookie-fracture.png")
	print("FACTORY_CHECK ", JSON.stringify({"failures": failures, "modules": factory.modules.size(), "sorted": matched}))

func _check_development(main) -> void:
	main._save()
	var ordinary := FileAccess.get_file_as_bytes(State.SAVE_PATH)
	main._debug_command("crumbs")
	main._debug_command("knowledge")
	main._debug_command("tools")
	_check(State.development_session, "Cheats did not switch to a development slot")
	_check(main.state.workshop.debug_crumbs == 10000 and main.state.workshop.knowledge_count() == 11, "Development grants failed")
	_check(main.state.workshop.capacity() == 18, "Max progression cheat failed")
	_check(FileAccess.get_file_as_bytes(State.SAVE_PATH) == ordinary, "Cheats overwrote the ordinary save")
	var dev := State.new()
	dev.load_progress()
	_check(dev.workshop.debug_crumbs == 10000 and dev.factory_modules == main.factory.modules, "Development save did not retain cheats/modules")
	main._set_debug(true)
	_check(not main.player.controls_enabled, "Debug panel left gameplay input active")
	await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://development-panel.png")
	main._set_debug(false)
	State.development_session = false
	main.state.workshop.debug_crumbs = 0
	var normal := State.new()
	normal.load_progress()
	_check(normal.workshop.debug_crumbs == 0, "Debug currency leaked into normal progression")
	print("DEVELOPMENT_CHECK ", JSON.stringify({"failures": failures}))

func _check_cookie_assets(main) -> void:
	var assets: Dictionary = main.world.CookieAssets.meshes()
	var pile: ArrayMesh = assets["pile"]
	var hero: ArrayMesh = assets["whole"]
	var triangles: int = pile.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() / 3
	var hero_triangles: int = hero.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() / 3
	_check(triangles == 40, "Heap accidentally uses a heavy cookie mesh")
	_check(hero_triangles == 1500, "Held cookie lost the detailed Tripo model")
	_check(main.carry_model.mesh == hero, "Hand still displays the old procedural cookie")
	_check(main.world.heap.mesh == pile, "Heap does not use the shared low-poly mesh")
	_check((main.carry_material as StandardMaterial3D).albedo_texture != null, "Held-cookie texture disappeared during mesh conversion")
	_check((assets["left"].surface_get_material(0) as StandardMaterial3D).albedo_texture != null, "Fracture shell lost its texture")
	var whole_bounds: AABB = hero.get_aabb()
	_check(absf(whole_bounds.size.x - 1.24) < 0.005 and absf(whole_bounds.size.z - 0.72) < 0.005, "Imported units changed gameplay cookie size")
	_check(absf(whole_bounds.position.y + 0.085) < 0.005, "Imported cookie pivot changed floor contact")
	for half in ["left", "right"]:
		var bounds: AABB = assets[half].get_aabb()
		_check(bounds.position.x >= whole_bounds.position.x - 0.01 and bounds.end.x <= whole_bounds.end.x + 0.01, "Fracture half has a different coordinate frame")
	var old := SurfaceTool.new()
	old.begin(Mesh.PRIMITIVE_TRIANGLES)
	main.world._add_dough(old, main.world.LEFT, false)
	main.world._add_dough(old, main.world.RIGHT, false)
	var old_mesh := old.commit()
	print("COOKIE_ASSET_CHECK ", JSON.stringify({"failures": failures, "heap_triangles": triangles, "held_triangles": hero_triangles, "previous_heap_triangles": old_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size() / 3}))
