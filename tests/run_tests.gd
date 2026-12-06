extends SceneTree

const Expeditions = preload("res://scripts/expeditions.gd")
const Economy = preload("res://scripts/economy.gd")
const Items = preload("res://scripts/consumables.gd")
const Encounter = preload("res://scripts/dungeon_encounter.gd")
const RaidLoot = preload("res://scripts/raid_loot.gd")

const Achievements = preload("res://scripts/achievements.gd")
const AchievementRules = preload("res://scripts/achievement_rules.gd")
const Art = preload("res://scripts/rpg_art.gd")
const Equipment = preload("res://scripts/equipment.gd")
const Advance = preload("res://scripts/advancement.gd")
const Migration = preload("res://scripts/wearable_migration.gd")
const Rules = preload("res://scripts/rules.gd")
const Saves = preload("res://scripts/save_store.gd")
const GuildRules = preload("res://scripts/guild.gd")
const Maze = preload("res://scripts/maze.gd")
const MarketRules = preload("res://scripts/market.gd")
const HomeStorage = preload("res://scripts/home_storage.gd")

var total := 0
var failed := 0
var folder := "user://test-%d" % Time.get_ticks_usec()

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, name_text: String) -> void:
	total += 1
	if not condition:
		failed += 1
		printerr("FAIL: " + name_text)

func run() -> void:
	var content := Rules.load_content()
	check(content.classes.size() == 6 and content.levels.size() == 5 and content.buildings.size() == 6 and content.rarities.size() == 6, "Content counts")
	for job in content.classes:
		check(content.classes[job].size() == 2 and content.classes[job][0] != content.classes[job][1], "Two class skills: " + job)
	test_saves()
	test_raids()
	test_market(content)
	test_supply_prices(content)
	test_guild()
	test_achievement_catalog()
	test_achievement_groups()
	test_achievement_events(content)
	test_expedition_rules()
	test_home_storage()
	test_category_capacity()
	test_merchant_sales()
	test_reward_claims()
	test_maps()
	await test_scene()
	cleanup_tests()
	print("%d checks, %d failures" % [total, failed])
	quit(0 if failed == 0 else 1)

func cleanup_tests() -> void:
	var parent := DirAccess.open(folder)
	if parent == null:
		return
	for directory in parent.get_directories():
		var child_path := folder.path_join(directory)
		var child := DirAccess.open(child_path)
		for file in child.get_files():
			child.remove(file)
		parent.remove(directory)
	for file in parent.get_files():
		parent.remove(file)
	DirAccess.remove_absolute(folder)

func test_saves() -> void:
	var store := Saves.new(folder)
	for index in range(1, 4):
		var profile := Rules.new_slot(index, "Warrior", 1000)
		profile.bronze = index * 500
		check(store.write(profile), "Save slot %d" % index)
	for index in range(1, 4):
		check(store.read(index).get("bronze") == index * 500, "Independent slot %d" % index)
	check(store.read(4).is_empty(), "Reject fourth slot")
	var updated := store.read(1)
	updated.bronze = 161
	check(store.write(updated), "Update first slot")
	var file := FileAccess.open(folder.path_join("slot-1.sav"), FileAccess.WRITE)
	file.store_string("corrupted")
	file.close()
	var recovered := store.read(1)
	check(recovered.bronze == 500, "Read previous valid snapshot after corruption")
	recovered.bronze = 501
	check(store.write(recovered) and store.read(1).bronze == 501, "Write after backup recovery")
	var legacy := store.read(2)
	legacy.wearable_version = 1
	check(store.write(legacy), "Write pre-tierless fixture")
	var old_bytes := FileAccess.get_file_as_bytes(folder.path_join("slot-2.sav"))
	Migration.migrate(legacy)
	check(store.write(legacy) and
		FileAccess.get_file_as_bytes(folder.path_join("slot-2.sav.pre-tierless")) == old_bytes,
		"Migration archives the exact original save bytes")
	check(store.write(legacy) and store.read(2).wearable_version == Migration.VERSION
		and store.backup_wearable_migration(legacy)
		and FileAccess.get_file_as_bytes(folder.path_join("slot-2.sav.pre-tierless")) == old_bytes,
		"Save round trip leaves the pre-migration archive recoverable")

	var older := store.read(3)
	older.wearable_version = 1
	check(store.write(older) and store.write(older), "Stage both generations of an older character")
	var third_path := folder.path_join("slot-3.sav")
	var backup_bytes := FileAccess.get_file_as_bytes(third_path + ".bak")
	file = FileAccess.open(third_path, FileAccess.WRITE)
	file.store_string("corrupted")
	file.close()
	var restored := store.read(3)
	Migration.migrate(restored)
	check(store.write(restored) and FileAccess.get_file_as_bytes(third_path + ".pre-tierless") == backup_bytes
		and store.read(3).wearable_version == Migration.VERSION, "A migration write archives the valid backup when the primary is corrupt")

func test_raids() -> void:
	var slot := Rules.new_slot(1, "Cleric", 1000)
	check(Rules.start_raid(slot, 1000, 17), "Start raid")
	check(not Rules.start_raid(slot, 1000, 18), "Reject active raid restart")
	check(Rules.corruption(899) == 1.0 and Rules.corruption(900) == 1.0 and is_equal_approx(Rules.corruption(1200), 1.25), "Grace and linear corruption")
	check(Rules.corruption(1000000) > Rules.corruption(100000), "No gameplay corruption cap")
	check(Rules.party_factors(1) == Vector2.ONE and Rules.party_factors(5).is_equal_approx(Vector2(1.32, 1.10)), "Expedition monster scaling")
	slot.hp = 55
	slot.raid.elapsed = 1240.0
	slot.raid.cleared = true
	check(Rules.next_floor(slot) and slot.raid.elapsed == 0.0 and slot.raid.total == 1240.0 and slot.hp == 55, "Floor transition resets corruption without free HP")
	slot.raid.cleared = true
	slot.recover_on_stairs = true
	slot.items["Elixir of Recovery"] = 1
	check(Rules.next_floor(slot) and slot.hp == Rules.max_hp(slot) and not slot.items.has("Elixir of Recovery"), "Floor recovery consumes an elixir")
	slot.items["Seed Material"] = 8
	slot.items["Phoenix Feather"] = 2
	slot.raid.coins = 101
	slot.raid.materials["Seed Material"] = 11
	slot.contracts = [{"id": "A", "hp": 0.0, "down": 10.0}, {"id": "B", "hp": 0.0, "down": 10.0},
		{"id": "C", "hp": 0.0, "down": 10.0}]
	slot.raid.deployed_companions = ["A", "B", "C"]
	var result := Rules.finish(slot, "Defeat", 1400)
	check(result.bronze == Economy.STARTING_BRONZE + 71 and result.items["Seed Material"] == 16 and result.last_result.lost_coins == 30, "Defeat penalty applies to pending currency/materials only")
	check(result.available_at == 2000 and result.raid.is_empty() and result.unlocked == 0, "Defeat clears journal and starts cooldown")
	check(result.contracts.size() == 2 and result.contracts[0].id == "A" and result.contracts[0].hp == Rules.max_hp(result) and result.last_result.terminated == ["C"] and not result.items.has("Phoenix Feather"), "Deterministic two-of-three rescue with shared stock")
	check(Rules.finish(result, "Defeat", 1400) == result, "Raid outcome resolves once")
	check(not Rules.start_raid(result, 1999, 2) and Rules.start_raid(result, 2000, 2) and result.raid.floor == 0, "600-second cooldown and fresh floor one")
	result.items["Phoenix Feather"] = 2
	var ally: Dictionary = result.contracts[0]
	for attempt in 2:
		ally.down = 20.0
		ally.hp = 0.0
		check(Rules.rescue(result, ally) and ally.hp == Rules.max_hp(result), "Repeat rescue %d" % attempt)
	ally.down = 20.0
	check(not Rules.rescue(result, ally), "No free rescue")
	check(not Rules.finish(result, "Clear", 2000).raid.is_empty(), "Reject incomplete clear")
	var progress := Rules.new_slot(2, "Mage", 1000)
	Rules.gain_xp(progress, 10_000_000)
	check(progress.level > 100 and progress.points == (progress.level - 1) * 5, "Uncapped progression and exact points")
	check(Rules.allocate(progress, "INT") and not Rules.allocate(progress, "invalid"), "Attribute validation")

func test_market(content: Dictionary) -> void:
	var slot := Rules.new_slot(1, "Warrior", 1800)
	check(Rules.money(599) == "5 G  9 S  9 B" and Rules.spend(slot, Economy.STARTING_BRONZE) and slot.bronze == 0, "Denomination conversion and payment")
	slot.bronze = 500
	MarketRules.stock(slot, content, 1800)
	check(MarketRules.buy_supply(slot, content, "Small Healing Potion"), "Buy supply")
	check(MarketRules.stock(slot, content, 3599).supplies.get("Small Healing Potion") == 1, "Stock persists to 29:59")
	check(MarketRules.stock(slot, content, 3600).window == 2 and slot.merchant.supplies.is_empty(), "Refresh at 30:00")
	slot.last_seen = 3600
	check(MarketRules.stock(slot, content, 2000).window == 2, "Backwards device clock does not reroll stock")
	var seeded := RandomNumberGenerator.new()
	seeded.seed = 7814
	for rank in range(6):
		var piece := MarketRules.roll_gear(seeded, 1, rank, "Mage", str(rank))
		check(piece.modifiers.size() == rank, "Distinct inherent modifiers")
		for category in MarketRules.GEAR_SLOTS:
			piece.slot = category
			var stat: String = Equipment.PRIMARY[category]
			var fixed := Equipment.primary_value(piece)
			check(not piece.has("tier") and fixed > 0 and
				Equipment.contribution(piece, stat) == fixed + Equipment.substat(piece, stat), "Primary stat contributes once for " + category)
			if rank < 5:
				var stronger := piece.duplicate()
				stronger.rarity += 1
				check(Equipment.primary_value(stronger) > fixed, "Adjacent rarity bands separate")
	var item: Dictionary = slot.merchant.offers[0].gear
	slot.bronze = 0
	check(not MarketRules.buy_gear(slot, 0) and not slot.merchant.offers[0].bought, "No partial purchase without funds")
	for rank in range(6):
		var gear := {"rarity": rank, "price": 1_000_000}
		check(MarketRules.gear_resale(gear) < MarketRules.gear_price(gear), "Historic markup cannot enable a sale loop")
		if rank < 5:
			check(MarketRules.gear_price({"rarity": rank + 1}) > MarketRules.gear_price(gear)
				and MarketRules.gear_resale({"rarity": rank + 1}) > MarketRules.gear_resale(gear),
				"Higher rarity increases buy and resale prices")
	check(Economy.enemy_coins(112, 4, 1000) == 336 and Economy.enemy_coins(112, 4, 3.5) == 336,
		"Difficulty and corruption coin multipliers retain their ceilings")

	item.price = 1 # Old offers can carry a saved price.
	slot.bronze = MarketRules.gear_price(item)
	check(MarketRules.buy_gear(slot, 0) and not MarketRules.buy_gear(slot, 0), "One purchase per offer")
	item = item.duplicate()
	item.required = 300
	item.rarity = 5
	check(not MarketRules.equip(slot, item), "Higher-level mythic equip condition")

	test_advancement(seeded)

func test_advancement(rng: RandomNumberGenerator) -> void:
	var full_cost := [950, 1425, 1900, 2850, 3800, 5700]
	for rarity in 6:
		var gear := MarketRules.roll_gear(rng, 7, rarity, "Warrior", "advance-%d" % rarity)
		gear.favorite = true
		var base := gear.duplicate(true)
		var cost := Advance.quote(gear, 30)
		check(cost.bronze == full_cost[rarity] and cost.materials.values() == [60, 60], "Full-cycle cost requires both materials")
		var materials: Array = cost.materials.keys()
		var slot := Rules.new_slot(1, "Warrior", 0)
		slot.bronze = cost.bronze
		slot.items.merge(cost.trophies)
		slot.items[materials[0]] = 59
		slot.items[materials[1]] = 70
		var snapshot := slot.duplicate(true)
		check(not Advance.advance(slot, gear, 30, rng) and slot == snapshot and gear == base,
			"Surplus of one material cannot cover a shortage of the other")
		slot.items[materials[0]] = 60
		var sequential := slot.duplicate(true)
		var other := gear.duplicate(true)
		rng.seed = 17
		check(Advance.advance(slot, gear, 30, rng) and not slot.items.has(materials[0])
			and slot.items[materials[1]] == 10, "Bulk deducts 60 of each material")
		rng.seed = 17
		var fixed := []
		for step in range(1, 31):
			check(Advance.advance(sequential, other, step, rng), "Sequential advancement succeeds")
			if step == 5:
				fixed = other.advance_stats.duplicate()
		check(slot == sequential and gear == other and gear.advance_stats == fixed and fixed.size() == rarity + 1,
			"Bulk and sequential purchases match and retain the first rolled stats")
		check(not Advance.advance(slot, gear, 31, rng), "Advancement caps at +30")
		Advance.reset(gear)
		check(gear == base, "Reset restores the original item and lock")
	var legacy := Rules.new_slot(1, "Warrior", 0)
	legacy.erase("wearable_version")
	legacy["class"] = "Ranger"
	legacy.attributes = {"STR": 4, "END": 3, "DEF": 2}
	legacy.gear = [{"class": "Ranger", "upgrade": 9, "modifiers": {"STR": 2}, "favorite": true}]
	Migration.migrate(legacy)
	var migrated := legacy.duplicate(true)
	Migration.migrate(legacy)
	check(legacy == migrated and legacy["class"] == "Marksman" and legacy.attributes == {"ATK": 4, "DEF": 5}
		and legacy.gear[0].upgrade == 9 and MarketRules.sale_locked(legacy.gear[0]),
		"Legacy migration is idempotent and preserves locks")

func test_guild() -> void:
	var slot := Rules.new_slot(1, "Warrior", 0)
	check(GuildRules.accept(slot, "Kills", 0) and GuildRules.accept(slot, "Materials", 0) and GuildRules.accept(slot, "Bosses", 0), "Three active quests")
	check(not GuildRules.accept(slot, "Corruption", 1800), "Fourth active quest denied")
	check(GuildRules.offers(slot, 0).is_empty(), "All three accepted offers disappear from the available board")
	check(GuildRules.offers(slot, 1800) == ["Corruption"], "One remaining offer stays visible when the rotation advances")
	for kill in 6:
		GuildRules.advance(slot, "Kills")
	check(GuildRules.record(slot, "Kills").progress == 6, "Quest progress persists through board rotation")
	check(GuildRules.claim(slot, "Kills") and not GuildRules.claim(slot, "Kills") and slot.bronze == Economy.STARTING_BRONZE + 20, "Kill reward awarded once")
	slot.items["Goblin Ear"] = 8
	check(GuildRules.claim(slot, "Materials") and slot.items["Goblin Ear"] == 3 and slot.bronze == Economy.STARTING_BRONZE + 38, "Delivery consumes exactly the required items")
	check(not GuildRules.accept(slot, "Kills", 0) and GuildRules.accept(slot, "Kills", 7 * 1800), "Repeat quest only on a new board window")

func test_supply_prices(content: Dictionary) -> void:
	check(content.items == {
		"Small Healing Potion": 10, "Medium Healing Potion": 30, "Large Healing Potion": 70,
		Items.SUPERIOR: 205, Items.STAMINA: 10, Items.ANTIDOTE: 100, Items.RETURN: 705,
		Items.ELIXIR: 2500, Items.FEATHER: 3000}, "All nine authoritative supply prices")
	check(Rules.money(705) == "7 G  5 B" and Rules.money(2500) == "25 G" and Rules.money(0) == "0 B",
		"Currency rolls up and hides empty denominations")
	var item := "Small Healing Potion"
	var wallet := Rules.new_slot(1, "Warrior", 1800)
	wallet.bronze = 43
	var stock := MarketRules.stock(wallet, content, 1800)
	check(MarketRules.max_supply(wallet, stock, content, item) == 4, "Max uses wallet and stock")
	var old := wallet.duplicate(true)
	check(not MarketRules.buy_supply(wallet, content, item, 5) and wallet == old, "Unaffordable bulk purchase is atomic")
	check(not MarketRules.buy_supply(wallet, content, item, -2) and wallet == old, "Negative bulk purchase denied")
	check(MarketRules.buy_supply(wallet, content, item, 4) and wallet.bronze == 3 and wallet.items[item] == 9
		and MarketRules.supply_stock(stock, item) == 16, "Bulk purchase debits wallet, credits inventory and reserves stock")
	wallet.bronze = 1000
	check(not MarketRules.buy_supply(wallet, content, item, 17) and MarketRules.buy_supply(wallet, content, item, 16)
		and MarketRules.supply_stock(stock, item) == 0, "Bulk transaction cannot oversell")
	check(MarketRules.supply_stock(MarketRules.stock(wallet, content, 3600), item) == 20, "Shop refresh restores full stock")

func test_maps() -> void:
	# Sample room edges away from the entrance's east and south corridors.
	var profiles := {}
	for floor_index in range(5):
		for seed_value in range(100):
			var maze := Maze.new(seed_value, floor_index)
			if seed_value == 0:
				var outline := ""
				for y in range(-5, 6):
					for x in range(-5, 6):
						if (x > 3 and absi(y) <= 1) or (y > 3 and absi(x) <= 1):
							continue
						outline += "1" if maze.open.has(maze.entrance + Vector2i(x, y)) else "0"
				profiles[outline] = true
			var from_entrance := maze.grid.get_id_path(maze.entrance, maze.boss)
			var to_stairs := maze.grid.get_id_path(maze.boss, maze.stairs)
			check(not from_entrance.is_empty() and not to_stairs.is_empty() and maze.rooms.size() == Maze.ROOMS, "Connected seed %d floor %d" % [seed_value, floor_index + 1])
	check(profiles.size() == 5, "Each boss floor has a distinct room footprint")

func test_scene() -> void:
	var game = load("res://scenes/game.tscn").instantiate()
	game.saves = Saves.new(folder.path_join("scene"))
	root.add_child(game)
	await process_frame
	game.set_physics_process(false)
	game.select_slot(1, "Warrior")
	check(game.world == "Village" and game.slot["class"] == "Warrior", "New game opens village")
	game.ui.refresh()
	check(game.ui.portrait.texture.region == Art.region("Warrior") and game.ui.status.text == "Warrior  Lv 1", "HUD shows the selected class portrait and level")
	check(game.ui.health_text.text.ends_with(" HP") and game.ui.hud_money == game.slot.bronze and game.ui.place_text.text == "Village", "HUD labels independently show health, wallet, and location")
	await test_title_navigation(game)
	await test_presentation(game)
	await test_world_services(game)
	await test_guild_update(game)
	for index in range(6):
		game.pos = game.DOORS[index]
		game.interact()
		check(game.world == "Interior" and game.building == index and game.can_stand(game.pos), "Walkable interior %d" % index)
		game.pos = game.NPC
		game.interact()
		if index == 4:
			var services := game.ui.body.get_child(-1) as GridContainer
			check(game.blocked and services != null and services.columns == 5 and services.get_child_count() == 7,
				"Guild interaction opens all seven services in five columns")
		else:
			check(game.blocked and panel_button(game.ui.panel, "×") != null
				and not game.ui.rows.find_children("*", "Button", true, false).is_empty(), "Working service %d" % index)
		game.ui.close_panel()
		game.pos = game.EXIT
		game.interact()
		check(game.world == "Village", "Working exit %d" % index)
	var stick := InputEventScreenTouch.new()
	stick.index = 3
	stick.position = game.ui.joy_center + Vector2(40, 0)
	stick.pressed = true
	game.ui._input(stick)
	check(game.direction.x > 0.8 and game.ui.touch == 3, "Joystick tracks its own finger")
	var other := InputEventScreenTouch.new()
	other.index = 4
	other.position = game.ui.joy_center
	other.pressed = false
	game.ui._input(other)
	check(game.direction.x > 0.8, "Other finger release preserves joystick")
	stick.pressed = false
	game.ui._input(stick)
	check(game.direction == Vector2.ZERO, "Joystick releases cleanly")
	game.raid_entry()
	check(game.world == "Dungeon" and not game.saves.read(1).raid.is_empty(), "Raid journal exists before play")
	game.chests.append(game.pos)
	check(game.interaction_target().get("label") == "Open chest", "Closed chest offers its contextual action")
	var gear_before_chest: int = game.slot.gear.size() + game.slot.overflow.size()
	game.interact()
	var first_chest: Dictionary = game.saves.read(1).raid
	check(RaidLoot.current_floor(first_chest).get(RaidLoot.CHESTS, {}).get("gear", []).size() == 1,
		"Chest equipment is logged in the saved floor reward")
	check(first_chest.coins == Economy.chest_coins(0) and first_chest.materials.is_empty() and game.slot.gear.size() + game.slot.overflow.size() == gear_before_chest + 1, "Chest persists its coin and guaranteed equipment reward")
	check(game.pos in game.opened_chests and game.pos not in game.chests, "Opened chest remains visible after it stops being interactable")
	game.interact()
	check(game.slot.raid.coins == first_chest.coins, "Repeated interaction does not award extra chest loot")
	game.update_fog()
	check(game.revealed.size() > 0 and game.revealed.size() < game.maze.open.size(), "Fog begins with partial exploration")
	game.ui.show_map()
	game.ui.close_panel()
	# Exercise the real reward, stairs and exit paths with deterministic fight outcomes.
	for index in range(5):
		var boss: Dictionary = game.enemies[0]
		check(boss.boss and boss.species == game.content.levels[index][1], "Correct boss on floor %d" % (index + 1))
		game.pos = boss.pos + Vector2(20, 0)
		boss.ratio = 0.0001
		game.combat.action("Attack")
		game.active_time += 1.0
		var floor_loot := RaidLoot.current_floor(game.slot.raid)
		check(floor_loot.get(RaidLoot.BOSS, {}).get("items", {}).get(boss.material, 0) == 1
			and floor_loot.has(RaidLoot.CHESTS) == (index == 0), "Each floor logs its own boss material and chest drops")
		if index < 4:
			check(game.slot.raid.cleared and game.enemies.find(boss) < 0, "Combat awards boss loot once")
			game.pos = Maze.center_at(game.maze.stairs)
			game.interact()
			var loot_labels: Array = game.ui.rows.find_children("*", "Label", true, false).map(func(label): return label.text)
			check(game.slot.raid.floor == index and loot_labels.has("Floor loot") and loot_labels.has(boss.material)
				and loot_labels.has("Chests") == (index == 0), "Stairs review shows loot from the current floor")
			panel_button(game.ui.panel, "Descend to Floor %d" % (index + 2)).pressed.emit()
			check(game.world == "Dungeon" and game.slot.raid.floor == index + 1, "Interact advances one floor")
		else:
			check(game.world == "Dungeon" and game.slot.raid.cleared, "Last boss leaves the floor open for loot")
			game.pos = Maze.center_at(game.maze.stairs)
			check(game.interaction_target().get("action") == "clear_exit", "Final exit available after boss")
			game.interact()
			check(game.ui.heading_text == "Floor 5 cleared" and game.world == "Dungeon", "Final exit reviews Floor 5 loot before leaving")
			panel_button(game.ui.footer, "Exit dungeon").pressed.emit()
	check(game.world == "Village" and game.slot.raid.is_empty() and game.slot.last_result.outcome == "Clear" and game.slot.unlocked == 1 and game.slot.gear.size() >= 2, "Final reward, mode unlock and village teleport")
	var committed: Dictionary = game.saves.read(1)
	check(committed.raid.is_empty() and committed.last_result.id == game.slot.last_result.id, "Final clear persisted before teleport")
	var acquired: Dictionary = committed.last_result.loot
	var raid_labels: Array = game.ui.rows.find_children("*", "Label", true, false).map(func(label): return label.text)
	check(acquired.items.values().reduce(func(total, quantity): return total + quantity, 0) == 5
		and acquired.gear.size() == game.slot.gear.size() + game.slot.overflow.size() - gear_before_chest
		and raid_labels.has("Items and equipment acquired"), "Raid summary shows all five floors of saved items and equipment")
	game.select_slot(2, "Mage")
	game.raid_entry()
	game.slot.raid.coins = 101
	game.journal()
	game.select_slot(2)
	var recovered: Dictionary = game.saves.read(2)
	check(recovered.last_result.outcome == "Defeat" and recovered.bronze == Economy.STARTING_BRONZE + 71, "Unclean-exit recovery applied")
	game.select_slot(2)
	check(game.slot.bronze == Economy.STARTING_BRONZE + 71 and game.slot.raid.is_empty(), "Second load cannot apply defeat again")
	game.select_slot(3, "Cleric")
	game.raid_entry()
	game.slot.items.erase("Scroll of Return")
	game.combat.start_return()
	check(game.combat.casting.is_empty(), "No free extraction")
	game.slot.items["Scroll of Return"] = 1
	game.combat.start_return()
	game.combat.stop_casting()
	check(game.slot.items.get("Scroll of Return") == 1 and game.world == "Dungeon", "Interrupted return preserves scroll")
	game.slot.raid.materials["Slime Gel"] = 3
	game.combat.start_return()
	game.active_time += 5.1
	game.combat.tick(0.01, false)
	check(game.world == "Village" and game.slot.last_result.outcome == "Extracted" and not game.slot.items.has("Scroll of Return"), "Successful return spends scroll and exits")
	var summary: PanelContainer = game.ui.panel
	var summary_labels: Array = summary.find_children("*", "Label", true, false)
	check(game.ui.heading_text == "Extracted · Raid summary" and summary_labels.any(func(label): return label.text == "Slime Gel")
		and summary_labels.any(func(label): return label.text == "×3"), "Summary shows actual retained materials and extraction outcome")
	var exit_summary := panel_button(summary, "Back to village")
	var result_revision: int = game.slot.revision
	exit_summary.pressed.emit()
	exit_summary.pressed.emit()
	check(game.ui.panel == null and game.slot.revision == result_revision and game.saves.read(3).revision == result_revision,
		"Repeated dismissal preserves a single committed raid result")
	await test_companions(game)
	await test_expedition_scene(game)
	await test_sale_ui(game)
	await test_animation_scene(game)
	await test_combat_controls_and_frost(game)
	await test_profile_and_hotbar(game)
	test_encounters(game)
	await test_current_merchant(game)
	await test_general_shop(game)
	await test_equipment_shop(game)
	test_special_items(game)
	await test_home_and_parties(game)
	game.queue_free()
	await process_frame

func test_title_navigation(game) -> void:
	var saved: Dictionary = game.saves.read(1)
	var start: Control = game.ui.start_screen
	var continue_action := func() -> Button: return start.find_child("Continue", true, false)
	game.ui.title()
	await process_frame
	await process_frame
	check(start.page == "menu" and not continue_action.call().disabled, "Title enables Continue with valid progress")
	await tap_touch(start.find_child("StartGame", true, false).get_global_rect().get_center())
	check(start.page == "slots" and is_instance_valid(start.find_child("Slot3", true, false)),
		"Start Game displays three save slots")
	check(start.body.get_global_rect() == game.ui.safe_viewport(), "Save selection fills the landscape safe area")
	await tap_touch(start.find_child("Slot2", true, false).get_global_rect().get_center())
	check(start.page == "creation" and game.saves.read(2).is_empty() and start.class_buttons.size() == 6,
		"Touch opens character creation with six existing classes")
	check(start.body.get_global_rect() == game.ui.safe_viewport(), "Character creation matches save selection bounds")
	var close_creation := panel_button(start, "×")
	check(close_creation != null and panel_button(start, "Back") == null, "Character creation puts Back in the header X")
	await tap_touch(close_creation.get_global_rect().get_center())
	check(start.page == "slots" and panel_button(start, "×") != null, "Character creation X returns to save slots")
	await tap_touch(start.find_child("Slot2", true, false).get_global_rect().get_center())
	start.name_entry.text = "   "
	start.name_entry.text_changed.emit(start.name_entry.text)
	check(start.create_button.disabled, "Whitespace-only character names cannot be submitted")
	start.pick_class("Mage")
	start.name_entry.text = "  Mirel  "
	start.name_entry.text_changed.emit(start.name_entry.text)
	check(not start.create_button.disabled and start.choice == "Mage", "Named character can be created in the selected class")
	await tap_touch(start.create_button.get_global_rect().get_center())
	var named: Dictionary = game.saves.read(2)
	check(game.world == "Village" and named.get("name") == "Mirel" and named["class"] == "Mage",
		"Creation persists the trimmed name and real class and enters gameplay")
	check(game.saves.write(named), "Create a backup generation before testing deletion")
	game.ui.title()
	await process_frame
	await process_frame
	await tap_touch(start.find_child("Settings", true, false).get_global_rect().get_center())
	check(game.ui.heading_text == "Audio & graphics" and game.ui.back() and start.page == "menu",
		"Settings returns to the main menu")
	game.ui.request_title_quit()
	var quit_bounds: Rect2 = game.ui.panel.get_global_rect()
	check(game.ui.view_safe.encloses(quit_bounds) and quit_bounds.size.x < game.ui.view_safe.size.x
		and quit_bounds.size.y < game.ui.view_safe.size.y, "Confirmation dialogs retain compact bounds")
	check(game.ui.heading_text == "Quit Beneath the Village?" and game.ui.back() and start.page == "menu",
		"Back dismisses Exit Game confirmation")
	start.show_slots()
	game.ui.confirm_character_deletion(2, "Mirel")
	check(game.ui.heading_text == "Delete this save?" and game.saves.read(2) == named, "Delete opens a confirmation without changing data")
	check(game.ui.back() and game.saves.read(2) == named, "Cancel keeps both save generations")
	game.ui.confirm_character_deletion(2, "Mirel")
	var buttons: Array = game.ui.footer.find_children("*", "Button", true, false)
	for button in buttons:
		if button.text == "Delete save":
			button.pressed.emit()
	check(game.saves.read(2).is_empty() and not game.saves.has_files(2) and start.page == "slots", "Confirmed deletion hides all save generations")
	var other := Saves.new(folder.path_join("damaged"))
	var damaged := FileAccess.open(other.directory.path_join("slot-2.sav"), FileAccess.WRITE)
	damaged.store_string("invalid data")
	damaged.close()
	var original_store: SaveStore = game.saves
	game.saves = other
	game.ui.title()
	check(continue_action.call().disabled, "Corrupt saves alone never enable Continue")
	start.show_slots()
	check(start.find_child("Slot2", true, false).disabled and not game.select_slot(2, "Cleric"), "Corrupt save is distinguished from an empty slot and protected from overwrite")
	check(other.delete(2) and other.write(Rules.new_slot(2, "Cleric", 3000)) and other.read(2)["class"] == "Cleric",
		"A deleted slot can be reused after corruption")
	game.saves = original_store
	check(game.saves.read(1) == saved and game.saves.read(2).is_empty(), "Title navigation preserves other saves")
	game.select_slot(1)
	game.ui.refresh()

func tap_touch(position: Vector2, index: int = 0) -> void:
	for pressed in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = index
		event.position = position
		event.pressed = pressed
		root.push_input(event, true)
		if index == 0:
			touch_mouse_button(position, pressed)
		await process_frame

func touch_mouse_button(position: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = position
	event.global_position = position
	event.device = InputEvent.DEVICE_ID_EMULATION
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	event.pressed = pressed
	root.push_input(event, true)

func drag_touch(start: Vector2, stop: Vector2) -> void:
	var finger := InputEventScreenTouch.new()
	finger.position = start
	finger.pressed = true
	root.push_input(finger, true)
	touch_mouse_button(start, true)
	await process_frame
	var last := start
	for index in range(1, 11):
		var movement := InputEventScreenDrag.new()
		movement.position = start.lerp(stop, index / 10.0)
		movement.relative = movement.position - last
		movement.screen_relative = movement.relative
		last = movement.position
		root.push_input(movement, true)
		var pointer := InputEventMouseMotion.new()
		pointer.device = InputEvent.DEVICE_ID_EMULATION
		pointer.button_mask = MOUSE_BUTTON_MASK_LEFT
		pointer.position = movement.position
		pointer.global_position = movement.position
		pointer.relative = movement.relative
		root.push_input(pointer, true)
		await process_frame
	var release := InputEventScreenTouch.new()
	release.position = stop
	root.push_input(release, true)
	touch_mouse_button(stop, false)
	await process_frame

func test_profile_and_hotbar(game) -> void:
	var legacy := Rules.new_slot(1, "Warrior", game.time())
	legacy.erase("hotbar")
	legacy.erase("achievement_stats")
	legacy.erase("achievement_dates")
	legacy.revision = game.saves.read(1).revision
	legacy.bronze = 83_125
	legacy.level = 5
	legacy.points = 5
	legacy.items["Medium Healing Potion"] = 3
	var shield := MarketRules.roll_gear(game.rng, 1, 0, "Warrior", "profile-shield")
	shield.slot = "Shield"
	shield.name = "Iron Bulwark"
	var better := shield.duplicate(true)
	better.id = "profile-better-shield"
	better.rarity = 1
	better.required = 2
	var locked := shield.duplicate(true)
	locked.id = "profile-locked-shield"
	locked.required = 7
	var weapon := shield.duplicate(true)
	weapon.id = "profile-weapon"
	weapon.slot = "Weapon"
	legacy.gear = [shield, better, locked, weapon]
	for index in range(58):
		var extra := shield.duplicate(true)
		extra.id = "scroll-shield-%d" % index
		legacy.gear.append(extra)
	check(MarketRules.equip(legacy, shield) and game.saves.write(legacy), "Write schema-1 fixture with a wallet, equipped shield and no hotbar")
	game.select_slot(1)
	game.ui.refresh()
	check(game.slot.bronze == legacy.bronze and not game.slot.has("hotbar") and Rules.hotbar(game.slot) == Rules.DEFAULT_HOTBAR,
		"Old wallets, equipment and inventory load with virtual hotbar defaults")
	check(game.slot.achievement_stats.get("gear_found") == legacy.gear.size()
		and "gear_collector_1" in game.slot.achievements and game.slot.achievement_dates.is_empty(),
		"Loading an old save restores achievement progress without assigning an unlock date")
	await tap_touch(game.ui.profile_target.get_global_rect().end - Vector2(3, 3))
	check(game.ui.heading_text == "Profile" and game.blocked, "Touch anywhere on player panel opens profile")
	if game.ui.heading_text != "Profile":
		game.ui.open_profile(game.ui.close_panel)
	await process_frame
	await process_frame
	var character_card := game.ui.rows.find_child("CharacterCard", true, false) as PanelContainer
	var portrait_frame := character_card.find_child("PortraitFrame", true, false) as PanelContainer
	var card_bounds := character_card.get_global_rect()
	var portrait_bounds := portrait_frame.get_global_rect()
	var profile_slots: Array = game.ui.rows.find_children("*", "Button", true, false)
	var meters := character_card.find_children("*", "ProgressBar", true, false)
	check(profile_slots.size() == 8 and meters.size() == 2 and card_bounds.encloses(portrait_bounds)
		and portrait_bounds.size.x >= card_bounds.size.x * 0.85 and portrait_bounds.get_center().y < card_bounds.get_center().y,
		"Profile frames the portrait in the upper half of a wide character card with eight slots and two meters")
	var experience_row := meters[1].get_parent().get_child(0) as HBoxContainer
	var experience_label := experience_row.get_child(0) as Label
	var experience_value := experience_row.get_child(1) as Label
	check(experience_label.text == "EXP" and experience_value.text == "%d / %d" % [game.slot.xp, Rules.xp_target(game.slot.level)]
		and is_equal_approx(experience_label.position.x, 0.0)
		and is_equal_approx(experience_value.get_rect().end.x, experience_row.size.x),
		"Profile aligns EXP and its live value to opposite edges")
	var shield_tile := find_action(game.ui.rows, "Shield")
	var shield_labels := shield_tile.find_children("*", "Label", true, false)
	var empty_tile := find_action(game.ui.rows, "Weapons")
	var empty_labels := empty_tile.find_children("*", "Label", true, false)
	check(shield_labels.size() == 2 and shield_labels[0].text == "Iron Bulwark" and shield_labels[1].text == "Common · +0"
		and empty_labels.size() == 2 and empty_labels[0].text == "Weapons" and empty_labels[1].text == "Empty",
		"Profile shows the item name above rarity and advancement and identifies empty slots")
	var gear_grid := shield_tile.get_parent() as GridContainer
	var gear_width := gear_grid.size.x
	var combat_stats := game.ui.rows.find_child("CombatStats", true, false) as PanelContainer
	check(gear_grid.columns == 2 and gear_grid.get_child_count() == 8
		and gear_grid.get_global_rect().end.x < card_bounds.position.x
		and combat_stats.get_global_rect().position.x > card_bounds.end.x,
		"All eight gear slots share one grid to the left of the portrait, with combat stats on the right")
	check(label_texts(combat_stats) == ["Combat Stats", "Defense", str(Rules.attribute(game.slot, "DEF")),
		"Intelligence", str(Rules.attribute(game.slot, "INT")), "Agility", str(Rules.attribute(game.slot, "AGI")),
		"Luck", str(Rules.attribute(game.slot, "LUK"))], "Combat Stats displays the four effective attribute totals")
	var identity := meters[0].get_parent().get_parent()
	var attack_row := identity.get_child(meters[0].get_parent().get_index() + 1) as HBoxContainer
	check(label_texts(attack_row).slice(0, 2) == ["Attack", str(Rules.attribute(game.slot, "ATK"))]
		and attack_row.get_global_rect().position.y >= meters[0].get_global_rect().end.y
		and attack_row.get_global_rect().end.y <= experience_row.get_global_rect().position.y,
		"Profile places the effective Attack total below HP and above EXP")
	var profile_safe: Rect2 = game.ui.view_safe
	game.ui.view_safe = Rect2(70, 22, 773, 480)
	game.ui.fit_panel()
	await process_frame
	await process_frame
	var content_bounds: Rect2 = game.ui.scroll.get_global_rect()
	var all_slots_visible := true
	for tile in profile_slots:
		all_slots_visible = all_slots_visible and content_bounds.encloses(tile.get_global_rect())
	check(all_slots_visible and content_bounds.encloses(character_card.get_global_rect())
		and content_bounds.encloses(combat_stats.get_global_rect()) and gear_width > gear_grid.size.x,
		"Profile keeps all eight slots and both cards visible inside a narrow landscape safe area")
	game.ui.view_safe = profile_safe
	game.ui.fit_panel()
	await process_frame
	await process_frame
	if shield_tile != null:
		await tap_touch(shield_tile.get_global_rect().get_center())
	check(game.ui.heading_text == "Shield", "Touch a gear slot to show its picker")
	if game.ui.heading_text != "Shield":
		game.ui.browse_profile_slot("Shield", "")
	await process_frame
	await process_frame
	var cards: Array = game.ui.wearable_picker.grid.get_children()
	await check_fixed_details(game, game.ui.wearable_picker.cards[1])
	check(cards.size() == 61 and cards.any(func(card): return card.accessibility_name.contains("Equipped")), "Shield picker has every owned shield, equipped state, and no weapon")
	var viewport: Rect2 = game.ui.scroll.get_global_rect()
	var original_revision: int = game.slot.revision
	var first: Vector2 = cards[0].get_global_rect().get_center()
	var scroll_start := Vector2(first.x, viewport.end.y - 28)
	var scroll_end := Vector2(first.x, viewport.position.y + 18)
	# Start directly on the first card to catch release-to-select regressions.
	var previous_emulation := Input.emulate_touch_from_mouse
	Input.emulate_touch_from_mouse = true # Match the touch-capable Android display path in headless tests.
	var initial_selection: String = game.ui.wearable_picker.selected
	await drag_touch(first, scroll_end)
	check(game.ui.scroll.scroll_vertical > 0 and game.slot.revision == original_revision
		and game.ui.heading_text == "Shield" and game.ui.wearable_picker.selected == initial_selection,
		"Injected touch drag from a gear card scrolls without selecting or saving")
	for _swipe in 8:
		await drag_touch(scroll_start, scroll_end)
	var scroll_bar: VScrollBar = game.ui.scroll.get_v_scroll_bar()
	check(game.ui.scroll.scroll_vertical >= scroll_bar.max_value - scroll_bar.page - 1.0,
		"Injected vertical swipes reach the end of the equipment list")
	check(viewport.has_point(cards.back().get_global_rect().get_center()), "Final shield card has a visible touch target")
	for _swipe in 8:
		await drag_touch(scroll_end, scroll_start)
	check(game.ui.scroll.scroll_vertical <= 1, "Reverse touch swipes reach the first card")
	Input.emulate_touch_from_mouse = previous_emulation
	var picker = game.ui.wearable_picker
	var equipped_card: Control = picker.cards[1].get_child(0)
	picker.tiles[locked.id].pressed.emit()
	check(panel_button(game.ui.panel, "Equip").disabled, "Wrong level locks equip")
	picker.tiles[better.id].pressed.emit()
	check(picker.selected == better.id and picker.cards[1].get_child(0) == equipped_card
		and "Equipped" in picker.tiles[shield.id].accessibility_name,
		"Selecting another shield preserves the equipped comparison card and its badge")
	var equip := panel_button(game.ui.panel, "Equip")
	equip.pressed.emit()
	check(game.slot.equipped.Shield == better.id and game.saves.read(1).equipped.Shield == better.id
		and game.slot.gear.size() == legacy.gear.size(), "Profile equip swaps the exact instance and saves")
	game.ui.back()
	await process_frame
	await process_frame
	var attributes := panel_button(game.ui.panel, "Attributes")
	await tap_touch(attributes.get_global_rect().get_center())
	check(game.ui.profile_tab == "Attributes" and game.ui.pending_add.size() == 6
		and game.ui.pending.is_empty() and game.slot.points == 5,
		"A profile touch opens all six attributes without allocating points")
	check(game.ui.rows.is_ancestor_of(game.ui.apply_points), "Apply is grouped below the stats")
	game.ui.change_pending("VIT", -1)
	game.ui.change_pending("VIT", 2)
	for _point in 6:
		game.ui.change_pending("VIT", 1)
	check(game.ui.pending.VIT == 5 and game.slot.points == 5 and game.ui.character.pending_labels.VIT[0].text == "5",
		"Pending points are bounded, preview derived HP and leave the save untouched")
	game.ui.back()
	check(is_instance_valid(game.ui.confirmation) and game.ui.back() and game.ui.pending.VIT == 5
		and game.saves.read(1).points == 5, "Back prompts before discarding points and Cancel restores the pending preview")
	panel_button(game.ui.panel, "Reset Points").pressed.emit()
	check(game.ui.pending.is_empty() and game.slot.points == 5 and game.ui.apply_points.disabled,
		"Reset clears the pending preview without refunding or applying saved attributes")
	for _point in 4:
		game.ui.change_pending("VIT", 1)
	game.ui.change_pending("DEF", 1)
	var profile_panel: PanelContainer = game.ui.panel
	game.ui.commit_allocation(profile_panel)
	game.ui.commit_allocation(profile_panel)
	var persisted: Dictionary = game.saves.read(1)
	check(persisted.points == 0 and persisted.attributes == {"VIT": 4, "DEF": 1},
		"Apply validates and saves pending allocation only once")
	game.ui.back()
	game.ui.choose_bag_tab("Inventory")
	game.ui.select_bag_item("Medium Healing Potion")
	await check_fixed_details(game, game.ui.navigation.detail_pane)
	panel_button(game.ui.panel, "Assign to hotbar").pressed.emit()
	var assignments: Array = game.ui.rows.find_children("*", "Button", true, false)
	assignments.back().pressed.emit()
	check(Rules.hotbar(game.saves.read(1))[7] == "Medium Healing Potion" and game.slot.items["Medium Healing Potion"] == 3,
		"Inventory assignment persists without copying or consuming a stack")
	game.ui.close_panel()
	game.raid_entry()
	game.ui.inventory()
	game.ui.select_bag_item("Medium Healing Potion")
	await check_fixed_details(game, game.ui.navigation.detail_pane)
	game.ui.close_panel()
	game.slot.hp = 50
	game.ui.refresh()
	await process_frame
	await process_frame
	var quick: Array = game.ui.quick_buttons
	check(quick.size() == 8 and game.ui.hotbar.visible and quick[7].quantity.text == "M×3", "All eight slots and live quantity appear during a raid")
	check(quick.all(func(button): return button.size.x >= 48 and button.size.y >= 48), "Hotbar makes 48-unit touch targets")
	for key in game.ui.buttons:
		check(not game.ui.hotbar.get_global_rect().intersects(game.ui.buttons[key].get_global_rect()),
			"Hotbar clears " + key)
	var hp: float = game.slot.hp
	await tap_touch(quick[7].get_global_rect().get_center(), 2)
	await tap_touch(quick[7].get_global_rect().get_center(), 2)
	check(game.slot.items["Medium Healing Potion"] == 2 and game.slot.hp > hp and quick[7].disabled and quick[7].quantity.text == "M×2",
		"Touch hotbar uses one shared potion and blocks repeat taps during cooldown")
	var direction: Vector2 = game.direction
	await tap_touch(quick[3].get_global_rect().get_center(), 1)
	check(game.ui.heading_text == "Use Return Scroll?" and game.combat.casting.is_empty() and game.slot.items["Scroll of Return"] == 1,
		"Single extraction touch requires confirmation, preserving scroll")
	game.ui.back()
	game.ui.refresh()
	await tap_touch(game.ui.profile_target.get_global_rect().get_center(), 2)
	check(game.ui.heading_text == "Profile"
		and game.slot.hp > hp and game.direction == direction, "Dungeon profile is read-only and the HUD tap causes no movement")
	game.ui.browse_profile_slot("Shield", shield.id)
	var dungeon_equip := panel_button(game.ui.panel, "Equip")
	check(is_instance_valid(dungeon_equip) and dungeon_equip.disabled and panel_button(game.ui.panel, "Unequip") == null,
		"Dungeon equipment picker preserves the established swap restriction")
	game.finish_raid("Defeat")
	game.ui.close_panel()

func test_current_merchant(game) -> void:
	game.world = "Interior"
	game.building = 3
	game.slot.bronze = 385
	game.ui.close_panel()
	await process_frame
	game.ui.service()
	find_action(game.ui.panel, "Buy Potions").pressed.emit()
	await process_frame
	await process_frame
	var first: Button = game.ui.rows.find_children("*", "Button", true, false)[0]
	var cards: Array = game.ui.rows.find_children("*", "Button", true, false)
	check(game.ui.heading_text == "Buy Potions" and cards.size() == 9 and first.accessibility_name.contains("20 in stock"),
		"Buy Potions opens from the Alchemist and displays nine complete stock labels")
	check(wallet_beside_close(game.ui.panel), "Buy Potions shows the wallet beside X")
	check_price_cards(cards, "Potion shop")
	await tap_touch(cards[3].get_global_rect().get_center())
	check(game.ui.merchant_selected == Items.SUPERIOR and game.ui.total_currency.accessibility_name == "2 gold, 5 bronze", "Touch selection shows exact Superior price")
	check(panel_button(game.ui.panel, "Healing") == null, "Supplies omit category filters")
	game.ui.select_offer("Medium Healing Potion")
	await check_fixed_details(game, game.ui.navigation.detail_pane)
	var origin: PanelContainer = game.ui.panel
	var epoch: int = game.ui.merchant_epoch
	var before: int = game.slot.items.get("Medium Healing Potion", 0)
	game.ui.quantity_max.pressed.emit()
	check(game.ui.merchant_amount == 12 and game.ui.total_currency.accessibility_name == "3 gold, 6 silver", "Max button calculates actual total")
	game.ui.purchase_button.pressed.emit()
	game.ui.confirm_supply_purchase("Medium Healing Potion", epoch, origin)
	check(game.slot.bronze == 25 and game.slot.items["Medium Healing Potion"] == before + 12
		and MarketRules.supply_stock(game.slot.merchant, "Medium Healing Potion") == 8 and game.ui.purchase_button.disabled,
		"Merchant immediately updates and ignores the stale duplicate callback")
	check(game.saves.read(1).bronze == 25, "Bulk purchase persists")
	panel_button(game.ui.panel, "×").pressed.emit()
	game.slot.items.erase("Venom Sac")
	find_action(game.ui.panel, "Brew Potions").pressed.emit()
	find_action(game.ui.rows, Items.ELIXIR).pressed.emit()
	await check_fixed_details(game, game.ui.navigation.detail_pane)
	var brew := panel_button(game.ui.navigation.detail_action_row, "Brew ×1")
	check(game.ui.heading_text == "Brew Potions" and game.ui.rows.find_children("*", "Button", true, false).size() == Items.RECIPES.size()
		and brew != null and brew.disabled, "Brewing inspects a selected recipe in the same screen and blocks missing ingredients")
	check(wallet_beside_close(game.ui.panel), "Brew Potions shows the wallet beside X")
	var elixir_recipe: Array = Items.RECIPES[Items.ELIXIR]
	game.slot.items[elixir_recipe[0]] = elixir_recipe[1]
	game.ui.village.recipes()
	check(panel_button(game.ui.navigation.detail_action_row, "Brew ×1").disabled, "The Brew button also checks funds")
	game.slot.bronze = elixir_recipe[2]
	var owned: int = game.slot.items.get(Items.ELIXIR, 0)
	game.ui.village.recipes()
	brew = panel_button(game.ui.navigation.detail_action_row, "Brew ×1")
	brew.pressed.emit()
	brew.pressed.emit()
	var saved: Dictionary = game.saves.read(1)
	check(saved.bronze == 0 and not saved.items.has(elixir_recipe[0]) and saved.items.get(Items.ELIXIR, 0) == owned + 1
		and game.ui.village.recipe_selected == Items.ELIXIR and game.ui.heading_text == "Brew Potions",
		"Brewing saves the ingredients, fee and output once and retains the selected recipe")
	game.load_village(game.pos)

func test_general_shop(game) -> void:
	game.world = "Interior"
	game.building = 1
	var snapshot: Dictionary = game.slot.duplicate(true)
	snapshot.bronze = 63
	snapshot.items["Goblin Ear"] = 18
	snapshot.items["Wolf Fang"] = 2
	snapshot.protected_items = ["Wolf Fang"]
	snapshot.merchant = {}
	check(game.commit(snapshot, false), "Persist General Shop fixture")
	game.ui.service()
	await process_frame
	var shop = game.ui.merchant_screen
	check(game.ui.heading_text == "General Shop" and not shop.general_selling, "General Shop enters Buy through the counter")
	game.ui.select_offer("Medium Healing Potion")
	await check_fixed_details(game, shop.merchant_controls.get_parent())
	var unit: int = game.content.items["Medium Healing Potion"]
	var before: int = game.slot.items.get("Medium Healing Potion", 0)
	var origin: PanelContainer = game.ui.panel
	var epoch: int = shop.merchant_epoch
	game.ui.quantity_max.pressed.emit()
	check(shop.merchant_amount == 2, "General Shop Max respects affordability")
	shop.submit_general("Medium Healing Potion", unit + 1, epoch, origin)
	check(game.slot.bronze == 63 and game.slot.items.get("Medium Healing Potion", 0) == before, "Price changes reject the obsolete quote")
	origin = game.ui.panel
	game.ui.purchase_button.pressed.emit()
	shop.submit_general("Medium Healing Potion", unit, epoch, origin)
	check(game.slot.bronze == 3 and game.slot.items["Medium Healing Potion"] == before + 2
		and MarketRules.supply_stock(game.slot.merchant, "Medium Healing Potion") == 18, "Purchase saves once and decrements stock")
	var toggle: Button
	for button in game.ui.panel.find_children("*", "Button", true, false):
		if button.tooltip_text == "Switch to Sell":
			toggle = button
			break
	check(toggle != null, "Wallet exposes the Sell toggle")
	if toggle != null:
		await process_frame
		await tap_touch(toggle.get_global_rect().get_center())
	check(shop.general_selling and shop.merchant_epoch == epoch and game.slot.bronze == 3, "Wallet tap changes mode within the same refresh window")
	check(panel_button(game.ui.panel, "Buyback") == null, "General Shop Sell only exposes the approved sale controls")
	var listing := MarketRules.sellable(game.slot, 1)
	check(listing.has("item:Goblin Ear") and not listing.has("item:Wolf Fang"), "Protected materials stay outside the sale list")
	game.ui.select_offer("item:Goblin Ear")
	game.ui.quantity_max.pressed.emit()
	check(shop.merchant_amount == 18 and game.ui.total_currency.accessibility_name == "1 silver, 8 bronze", "Sale Max shows the exact combined denominations")
	origin = game.ui.panel
	game.ui.purchase_button.pressed.emit()
	shop.submit_general("item:Goblin Ear", 1, epoch, origin)
	check(game.slot.bronze == 21 and not game.slot.items.has("Goblin Ear") and game.saves.read(1).bronze == 21,
		"Selling a complete stack credits the wallet exactly once and saves")
	game.slot.last_seen = (epoch + 1) * Rules.WINDOW
	shop.merchant_countdown()
	await process_frame
	check(shop.merchant_epoch == epoch + 1 and shop.general_selling, "A scheduled refresh keeps the current mode")
	var close := panel_button(game.ui.panel, "×")
	close.pressed.emit()
	check(not game.blocked, "General Shop X closes the whole interface")
	game.load_village(game.pos)

func test_equipment_shop(game) -> void:
	var previous: Dictionary = game.slot.duplicate(true)
	var fixture := Rules.new_slot(game.slot.slot, "Warrior", game.time())
	fixture.revision = game.slot.revision
	fixture.bronze = 100_000
	var rare := MarketRules.roll_gear(game.rng, 1, 3, "Warrior", "sale-rare")
	rare.name = "Guild Sale Fixture"
	var matching := rare.duplicate(true)
	matching.id = "sale-rare-match"
	var different := rare.duplicate(true)
	different.id = "sale-rare-different"
	different.primary = Equipment.primary_value(rare) + 1
	var equipped := rare.duplicate(true)
	equipped.id = "sale-rare-equipped"
	var locked := MarketRules.roll_gear(game.rng, 1, 0, "Warrior", "sale-locked")
	locked.name = "Protected Gear Fixture"
	locked.locked = true
	fixture.gear = [rare, matching, different, equipped, locked]
	MarketRules.equip(fixture, equipped)
	check(game.commit(fixture, false), "Save equipment shop fixture")
	game.load_village(game.DOORS[2])
	game.interact()
	game.pos = game.NPC
	game.interact()
	await process_frame
	find_action(game.ui.rows, "Buy Equipment").pressed.emit()
	await process_frame
	var shop = game.ui.merchant_screen
	var stock := MarketRules.stock(game.slot.duplicate(true), game.content, game.time())
	var first: Dictionary = stock.offers[0].gear
	var unit := MarketRules.gear_price(first)
	var before: int = game.slot.bronze
	check(game.ui.heading_text == "Buy Equipments" and game.ui.panel.get_global_rect() == game.ui.view_safe and shop.merchant_selected == first.id
		and game.ui.purchase_button.text == "Purchase", "Blacksmith opens the shared fullscreen shop")
	await check_fixed_details(game, shop.merchant_controls.get_parent())
	check_price_cards(game.ui.rows.find_children("*", "Button", true, false), "Equipment shop")
	var wallet := game.ui.stack.get_child(0).get_child(1) as HBoxContainer
	check(wallet != null and wallet.accessibility_name.contains("gold")
		and "Sell Materials" not in label_texts(game.ui.panel), "Blacksmith Buy shows the wallet without a sell shortcut")
	var origin: PanelContainer = game.ui.panel
	shop.buy_gear(0, first.id, unit + 1, stock.window, origin)
	check(game.slot.bronze == before and game.slot.gear.size() == fixture.gear.size(), "Equipment purchase rejects a changed quote")
	var purchase: Button = game.ui.purchase_button
	purchase.pressed.emit()
	purchase.pressed.emit()
	check(game.slot.bronze == before - unit and game.slot.merchant.offers[0].bought
		and game.saves.read(fixture.slot).gear.any(func(gear): return gear.id == first.id)
		and game.ui.purchase_button.disabled, "Equipment purchase saves one exact instance and marks the offer sold out")
	panel_button(game.ui.panel, "×").pressed.emit()
	find_action(game.ui.panel, "Craft Weapon").pressed.emit()
	var craft_actions: VBoxContainer = game.ui.navigation.detail_action_row
	var craft_button := panel_button(craft_actions, "Craft weapon")
	check(game.ui.heading_text == "Craft Weapon" and find_action(game.ui.rows, "Warrior Sword") != null
		and "0 / 4" in label_texts(craft_actions) and craft_button.disabled,
		"Blacksmith shows the class weapon in the grid and its blocked crafting action in the inspector")
	check(wallet_beside_close(game.ui.panel) and "Wallet" not in label_texts(craft_actions),
		"Craft Weapon shows the wallet in the header and costs in the inspector")
	game.slot.items["Slime Gel"] = 4
	game.ui.village.craft_weapon_quote()
	craft_button = panel_button(game.ui.navigation.detail_action_row, "Craft weapon")
	var balance_before_craft: int = game.slot.bronze
	craft_button.pressed.emit()
	craft_button.pressed.emit()
	var crafted: Dictionary = game.saves.read(fixture.slot)
	var crafted_weapons: Array = crafted.gear.filter(func(gear): return gear.id.begins_with("crafted-"))
	check(game.ui.heading_text == "Craft Weapon" and panel_button(game.ui.navigation.detail_action_row, "Craft weapon").disabled
		and crafted.bronze == balance_before_craft - Economy.CRAFT_WEAPON and not crafted.items.has("Slime Gel")
		and crafted_weapons.size() == 1 and crafted_weapons[0].slot == "Weapon" and crafted_weapons[0]["class"] == "Warrior",
		"Crafting stays in the inspector and saves one class weapon, ingredient cost and fee")
	panel_button(game.ui.panel, "×").pressed.emit()
	game.slot.items["Slime Gel"] = 2
	find_action(game.ui.panel, "Sell Items").pressed.emit()
	check(game.ui.heading_text == "Sell Items" and panel_button(game.ui.panel, "Buyback") == null
		and find_action(game.ui.rows, "Slime Gel") != null and panel_button(game.ui.panel, "Review sale") != null,
		"Blacksmith opens its material sales from Sell Items without Buyback")
	var sell_header := game.ui.stack.get_child(0) as HBoxContainer
	var sell_wallet := sell_header.get_child(1) as HBoxContainer
	check(sell_wallet != null and sell_wallet.accessibility_name.contains("gold")
		and sell_header.get_child(2) == panel_button(game.ui.panel, "×"), "Blacksmith Sell Items puts the wallet beside X")
	game.load_village(game.DOORS[4])
	game.interact()
	game.pos = game.NPC
	game.interact()
	var quests := find_action(game.ui.panel, "Quests")
	check(quests != null and find_action(game.ui.panel, "Achievements") != null and find_action(game.ui.panel, "Sell Loot") != null,
		"Guild landing has separate Quests, Achievements, and Sell Loot tiles")
	quests.pressed.emit()
	var active_quests := panel_button(game.ui.panel, "Active")
	check(panel_button(game.ui.panel, "Available") != null and active_quests != null
		and panel_button(game.ui.panel, "Achievements") == null and panel_button(game.ui.panel, "Sell Loot") == null,
		"Quests opens with only Available and Active tabs")
	active_quests.pressed.emit()
	check(game.ui.guild_journal.quest_tab == "Active" and panel_button(game.ui.panel, "Available") != null
		and panel_button(game.ui.panel, "Achievements") == null and panel_button(game.ui.panel, "Sell Loot") == null,
		"Active quests uses the same two tabs")
	panel_button(game.ui.panel, "×").pressed.emit()
	find_action(game.ui.panel, "Sell Loot").pressed.emit()
	await process_frame
	check(game.ui.panel.get_global_rect() == game.ui.view_safe and find_action(game.ui.rows, rare.name) != null
		and find_action(game.ui.rows, locked.name) == null, "Guild uses the same fullscreen shop and excludes protected gear")
	check(panel_button(game.ui.panel, "Available") == null and panel_button(game.ui.panel, "Active") == null
		and panel_button(game.ui.panel, "Buyback") == null and panel_button(game.ui.panel, "Bulk select") == null,
		"Equipment sale opens without quest tabs, buyback or bulk controls")
	var matching_tile := find_action(game.ui.rows, rare.name)
	check(matching_tile.accessibility_name.contains("x2 available"), "Gear groups exclude equipped copies and different stats")
	matching_tile.pressed.emit()
	await check_fixed_details(game, shop.merchant_controls.get_parent())
	var controls: Node = game.ui.purchase_button.get_parent()
	check(controls.get_children() == [shop.quantity_minus, shop.quantity_label,
		shop.quantity_plus, shop.quantity_max, game.ui.purchase_button] and shop.merchant_amount == 1,
		"Guild shows minus, quantity, plus, Max and Sell in one row")
	shop.quantity_plus.pressed.emit()
	check(shop.merchant_amount == 2 and shop.quantity_plus.disabled, "Plus stops at the matching copy count")
	shop.quantity_minus.pressed.emit()
	check(shop.merchant_amount == 1 and shop.quantity_minus.disabled, "Minus stops at one piece")
	shop.quantity_max.pressed.emit()
	check(shop.merchant_amount == 2, "Max selects only the matching sellable copies")
	before = game.slot.bronze
	game.ui.purchase_button.pressed.emit()
	check(game.slot.bronze == before and game.ui.confirmation != null, "Epic equipment requires confirmation before sale")
	var confirm := panel_button(game.ui.confirmation, "Confirm sale")
	confirm.pressed.emit()
	confirm.pressed.emit()
	check(game.saves.read(fixture.slot).bronze == before + 2 * MarketRules.gear_resale(rare)
		and not MarketRules.sellable(game.slot, 4).has("gear:" + rare.id)
		and not MarketRules.sellable(game.slot, 4).has("gear:" + matching.id)
		and game.slot.gear.any(func(gear): return gear.id == different.id)
		and game.slot.equipped[equipped.slot] == equipped.id,
		"Equipment sale pays once for both selected copies and preserves other gear")
	previous.revision = game.slot.revision
	game.commit(previous, false)
	game.load_village(game.GATE)

func test_special_items(game) -> void:
	var fixture := Rules.new_slot(2, "Warrior", game.time())
	fixture.revision = game.saves.read(2).revision
	fixture.contracts = [{"id":"Ward Ally", "class":"Guardian", "down":0.0, "hp":70.0}]
	for item in Items.DEFINITIONS:
		fixture.items[item] = 2
	game.slot = fixture
	game.raid_entry()
	game.enemies.clear()
	game.next_spawn = INF
	var maximum := Rules.max_hp(game.slot)
	var actor: Dictionary = game.combat.player
	for item in Items.HEALING:
		game.slot.hp = 10
		game.active_time += 4.0
		check(game.combat.potion("", actor, item) and is_equal_approx(game.slot.hp,
			minf(maximum, 10 + maximum * float(Items.DEFINITIONS[item].heal))), "Correct percentage for " + item)
	game.active_time += 4.0
	var full: float = game.slot.hp
	check(not game.combat.potion("", actor, "Small Healing Potion"), "Ordinary potion held at full health")
	actor.dot = game.active_time + 6.0
	actor.dot_tick = game.active_time
	check(game.combat.potion("", actor, Items.SUPERIOR) and game.slot.hp == full and actor.dot > game.active_time,
		"Superior can be consumed at full HP and preserves poison")
	check(not game.combat.potion("", actor, Items.SUPERIOR), "Superior shares potion cooldown")
	check(is_equal_approx(game.combat.immune_remaining(actor), 10.0), "Immunity starts at exactly ten active seconds")
	var hit_before: float = actor.get("hit_until", 0.0)
	game.combat.tick_poison("", actor)
	game.combat.hurt("", actor, 500.0)
	check(game.slot.hp == full and actor.get("hit_until", 0.0) == hit_before and actor.immune_impact > game.active_time,
		"Poison and ordinary damage are nullified without hit stun")
	game.active_time += 4.0
	game.slot.items[Items.SUPERIOR] = 1
	check(game.combat.potion("", actor, Items.SUPERIOR) and is_equal_approx(game.combat.immune_remaining(actor), 10.0),
		"New Superior refreshes rather than stacking the duration")
	game.active_time += 9.99
	game.combat.hurt("", actor, 35.0)
	check(game.slot.hp == full, "Immunity still works just before expiration")
	game.active_time += 0.01
	game.combat.hurt("", actor, 35.0)
	check(game.slot.hp < full and game.combat.immune_remaining(actor) <= 0.0001, "Damage resumes at the 10-second boundary")
	game.combat.stamina = Rules.max_stamina(game.slot)
	check(not game.combat.utility_item(Items.STAMINA), "Stamina potion is held at full stamina")
	game.combat.stamina = 80
	check(game.combat.utility_item(Items.STAMINA) and game.combat.stamina == Rules.max_stamina(game.slot), "Stamina potion clamps to maximum")
	check(not game.combat.utility_item(Items.ANTIDOTE), "Antidote refuses when clean")
	actor.dot = game.active_time + 4.0
	actor.slow = game.active_time + 3.0
	check(game.combat.utility_item(Items.ANTIDOTE) and actor.dot == 0.0 and actor.slow > game.active_time, "Antidote clears poison and leaves an unrelated boss slow")
	game.combat.start_return()
	check(game.combat.casting == "Return" and game.combat.cast_fraction() == 0.0, "Return sets transactional channel progress")
	game.active_time += 2.5
	check(is_equal_approx(game.combat.cast_fraction(), 0.5), "Return shows halfway progress")
	game.combat.hurt("", actor, 10.0)
	check(game.combat.casting.is_empty() and game.slot.items[Items.RETURN] == 2, "Damaging interruption keeps return scroll")
	game.slot.raid.cleared = true
	game.slot.recover_on_stairs = false
	var before: float = game.slot.hp
	game.change_floor()
	check(game.slot.raid.floor == 1 and game.slot.items[Items.ELIXIR] == 2 and game.slot.hp == before, "Disabled recovery preserves stack and HP")
	game.slot.raid.cleared = true
	game.slot.recover_on_stairs = true
	game.change_floor()
	var ally: Dictionary = game.combat.party["Ward Ally"]
	check(game.slot.raid.floor == 2 and game.slot.items[Items.ELIXIR] == 1 and game.slot.hp == maximum
		and game.slot.contracts[0].hp == maximum and game.combat.immune_remaining(ally) == 10.0
		and game.combat.immune_remaining(actor) == 10.0, "Elixir transaction heals and wards each eligible actor on the next floor")
	game.slot.raid.cleared = true
	game.change_floor()
	check(game.slot.raid.floor == 3 and not game.slot.items.has(Items.ELIXIR)
		and game.combat.immune_remaining(actor) == 10.0, "Elixir still activates at full party HP")
	game.active_time += 11.0
	game.enemies.clear()
	game.next_spawn = INF
	game.combat.hurt("Ward Ally", ally, 800.0)
	game.pos = ally.pos
	check(game.combat.start_rescue() and not game.combat.start_rescue(), "Feather requires a valid target and disallows duplicate starts")
	ally.pos += Vector2(110, 0)
	game.combat.tick(0.05, false)
	check(game.combat.casting.is_empty() and game.slot.items[Items.FEATHER] == 2, "Moving target out of reach interrupts without using a feather")
	ally.pos = game.pos
	check(game.combat.start_rescue(), "Valid nearby downed target can be retried")
	game.active_time += 3.0
	game.combat.tick(0.01, false)
	check(game.slot.contracts[0].hp == maximum and game.slot.contracts[0].down == 0.0
		and game.slot.items[Items.FEATHER] == 1 and game.combat.immune_remaining(ally) == 0.0, "Successful revival consumes one feather and grants full HP without immunity")
	game.combat.start_return()
	game.active_time += 5.0
	game.combat.tick(0.01, false)
	check(game.world == "Village" and game.slot.items[Items.RETURN] == 1 and game.combat.casting.is_empty(), "Completed extraction consumes exactly one and clears status")
	game.ui.close_panel()

func test_encounters(game) -> void:
	var fixture := Rules.new_slot(1, "Guardian", game.time())
	var covered := {}
	var placements_valid := true
	var population_valid := true
	for seed_value in range(1, 111):
		game.slot = fixture.duplicate(true)
		Rules.start_raid(game.slot, game.time(), seed_value)
		game.slot.raid.floor = seed_value % 5
		game.prepare_floor()
		var floor_index: int = game.slot.raid.floor
		var regular: int = game.enemies.filter(func(enemy): return enemy.role in ["regular", "ambush"]).size()
		var minions: int = game.enemies.filter(func(enemy): return enemy.role == "minion").size()
		var regular_band: Vector2i = Maze.REGULAR_RANGE[floor_index]
		var minion_band: Vector2i = Maze.MINION_RANGE[floor_index]
		var positions := {}
		for enemy in game.enemies:
			var cell := Maze.tile_at(enemy.pos)
			population_valid = population_valid and not positions.has(cell) and game.maze.open.has(cell) and enemy.pos.distance_squared_to(game.pos) > 120.0 * 120.0
			positions[cell] = true
		population_valid = population_valid and regular >= regular_band.x and regular <= regular_band.y and minions >= minion_band.x and minions <= minion_band.y
		var arena_size: Vector2i = game.maze.arena.size
		population_valid = population_valid and arena_size.x * arena_size.y - game.maze.pillars.size() == 95
		game.combat.refresh_active_enemies()
		population_valid = population_valid and game.combat.active_enemies.size() < game.enemies.size()
		var report = game.encounter
		if report.kind.is_empty():
			continue
		var cell := Maze.tile_at(report.position)
		placements_valid = placements_valid and not game.maze.grid.get_id_path(game.maze.entrance, cell).is_empty() 			and game.can_stand(report.position) and not game.chests.has(report.position) 			and cell != game.maze.entrance and cell != game.maze.stairs and cell != game.maze.boss
		covered[report.kind] = [seed_value, game.slot.raid.floor]
	check(population_valid, "Five-floor enemy bands, unique walkable placements, arena size and dormant enemies across 110 generated floors")
	check(placements_valid and covered.size() == Encounter.KINDS.size(), "Seeded encounters use reachable, unoccupied, optional placements")
	for kind in covered:
		game.slot = fixture.duplicate(true)
		game.slot.revision = game.saves.read(1).revision
		Rules.start_raid(game.slot, game.time(), covered[kind][0])
		game.slot.raid.floor = covered[kind][1]
		game.prepare_floor()
		var report = game.encounter
		game.pos = report.position
		if kind == "Cursed Altar":
			game.interact()
			check(game.ui.heading_text == "Cursed Altar" and report.guards.is_empty(), "Altar requests consent before spawning")
			game.ui.back()
			check(not report.active and report.guards.is_empty(), "Declining altar has no penalty")
			game.interact()
			panel_button(game.ui.panel, "Activate altar").pressed.emit()
		if kind != "Abandoned Supply Cache":
			var pending_reward: int = game.slot.raid.coins
			game.interact()
			check(report.guards.size() == 3 + floori(game.slot.raid.floor / 2.0) and report.guarded() and game.slot.raid.coins == pending_reward,
				kind + " is locked while guardians live")
			for enemy in game.enemies.duplicate():
				if report.guards.has(enemy.id):
					game.combat.hit_enemy(enemy, 1.0e12)
			check(not report.guarded() and game.slot.raid.coins == pending_reward, "Guardians unlock loot without parallel coin drops")
		var before: Dictionary = game.slot.duplicate(true)
		game.interact()
		var after: Dictionary = game.slot.duplicate(true)
		var raid: Dictionary = after.raid
		check(raid.get("encounter_claimed_floor") == raid.floor and after != before and game.saves.read(1) == after,
			kind + " records its reward and claim in the same transaction")
		game.interact()
		check(game.slot == after, kind + " cannot be claimed twice")
		if kind == "Abandoned Supply Cache":
			var supply: String = Encounter.SUPPLIES[raid.floor]
			check(raid.coins == before.raid.coins and after.items[supply] == before.items.get(supply, 0) + 1,
				"Cache supplies one usable item without granting coins")
			var rewards: Dictionary = RaidLoot.current_floor(raid).get(RaidLoot.ENCOUNTERS, {})
			check(rewards.get("items", {}).get(supply, 0) == 1 and rewards.get("gear", []).size() == 1,
				"The cache item and gear both appear in the acquired loot")
		game.finish_raid("Defeat")
		game.ui.close_panel()

func test_companions(game) -> void:
	game.slot.available_at = 0
	game.slot.bronze = 4 * Economy.RECRUIT + 600
	game.building = 4
	var hired := ["Garr", "Alden", "Cora", "Kara", "Lys"]
	for id in hired:
		game.ui.open_panel("Test Guild")
		game.ui.change_contract(id, Art.COMPANIONS[id], false)
	check(game.slot.contracts.size() == 5 and game.slot.bronze == 240, "Fifth companion can enter the roster as reserve")
	game.ui.change_contract("Garr", "Marksman", false)
	check(game.slot.contracts.size() == 5 and game.slot.bronze == 240, "Duplicate identity denied")
	game.raid_entry()
	check(game.slot.raid.party_size == 5 and game.combat.party.size() == 4, "Four allies spawn and scaling locks")
	game.enemies.clear()
	var ranger: Dictionary = game.combat.party["Garr"]
	game.combat.spawn(ranger.pos + Vector2(12, 0), false)
	var enemy: Dictionary = game.enemies[0]
	enemy.wind = game.active_time + 0.35
	enemy.aim = ranger.pos
	game.combat.refresh_active_enemies()
	var ranger_origin: Vector2 = ranger.pos
	game.combat.ally_tick(game.slot.contracts[0], 0.13)
	check(ranger.retreat and ranger.pos != ranger_origin, "Ranger dodges an imminent threat at full HP")
	game.enemies.clear()
	game.slot.items["Phoenix Feather"] = 1
	game.combat.hurt("Garr", ranger, 1000.0)
	check(game.slot.contracts[0].down == 20.0 and game.saves.read(3).contracts[0].down == 20.0, "Companion is incapacitated and journaled")
	game.pos = ranger.pos
	check(game.combat.start_rescue(), "Nearby player can channel rescue")
	game.active_time += 3.1
	game.combat.tick(0.01, false)
	check(game.slot.contracts[0].down == 0.0 and game.slot.contracts[0].hp == Rules.max_hp(game.slot) and not game.slot.items.has("Phoenix Feather"), "Successful channel consumes one feather and restores full HP")
	game.combat.hurt("Garr", ranger, 1000.0)
	game.slot.contracts[0].down = 0.005
	game.combat.tick(0.01, false)
	check(game.slot.contracts.size() == 4 and game.slot.raid.party_size == 5 and not game.combat.party.has("Garr"), "Expired contract returns to guild without changing raid scaling")
	game.finish_raid("Defeat")
	game.slot.bronze = 600
	game.ui.open_panel("Test Guild")
	game.ui.change_contract("Garr", "Marksman", false)
	check(game.slot.contracts.size() == 5 and game.slot.contracts[4].id == "Garr" and game.slot.bronze == 600 - Economy.RECRUIT, "Discharged companion can be rehired at full cost")
	await process_frame

func test_presentation(game) -> void:
	var original: Dictionary = game.slot.duplicate(true)
	var fixture: Dictionary = original.duplicate(true)
	var seeded := RandomNumberGenerator.new()
	seeded.seed = 412
	for index in range(75):
		var gear := MarketRules.roll_gear(seeded, 1 + index % 4, index % 6, "Warrior", "layout-%02d" % index)
		fixture.gear.append(gear)
	for index in range(70):
		fixture.items["Test material %02d" % index] = index + 1
	game.slot = fixture

	game.controls("Pause")
	var pack: Button
	if is_instance_valid(game.ui.panel):
		for card in game.ui.rows.find_children("*", "Button", true, false):
			if card.accessibility_name == "Adventurer’s pack":
				pack = card
				break
	check(game.ui.heading_text == "Paused" and is_instance_valid(pack), "Pause control opens the menu with a pack action")
	check(game.ui.panel.get_global_rect() == game.ui.view_safe, "Pause fills the same landscape area as Profile")
	if is_instance_valid(pack):
		pack.pressed.emit()
	check(game.ui.heading_text == "Adventurer’s pack" and game.blocked, "Pack action opens inventory from Pause")
	if game.ui.heading_text != "Adventurer’s pack":
		game.ui.inventory()
	await process_frame
	await process_frame
	check(game.ui.panel.get_global_rect() == game.ui.view_safe, "Inventory matches the Pause screen bounds")
	await check_long_list(game, "Equipment")
	check(game.ui.shell_title.get_theme_font_size("font_size") == 27
		and game.ui.shell_title.get_parent().get_node("HeaderClose").size.y >= 48,
		"Pack heading uses its original text size and keeps the close touch target")
	for sheet in [Art.ITEMS, Art.SUPPLIES, Art.EQUIPMENT, Art.COMBAT_ICONS, Art.GUILD_ICONS]:
		var source: Image = sheet.get_image()
		check(source != null and source.detect_alpha() == Image.ALPHA_BIT,
			"Pixel icons have solid edges and transparent backgrounds: " + sheet.resource_path)
	for id in ["gear:sword:0", "gear:helmet:5", "heal_small", "heal_superior", "ear", "venom"]:
		var icon := Art.icon(id)
		var visible_center := icon.margin.position + icon.region.size * 0.5
		check(icon.get_size() == Vector2.ONE * Art.ICON_SIZE
			and visible_center.distance_to(Vector2.ONE * Art.ICON_SIZE * 0.5) <= 0.71,
			"Icon artwork is centered within its tile: " + id)
	var start: Vector2 = game.pos
	var stick := InputEventScreenTouch.new()
	stick.index = 1
	stick.position = game.ui.JOY + Vector2(36, 0)
	stick.pressed = true
	game.ui._input(stick)
	game.controls("Interact")
	check(game.direction == Vector2.ZERO and game.ui.touch == -1 and game.pos == start,
		"Backdrop and modal prevent world input")
	check(game.ui.backdrop.mouse_filter == Control.MOUSE_FILTER_STOP, "Backdrop owns empty-space input")
	game.ui.choose_bag_tab("Inventory")
	await process_frame
	await process_frame
	await check_long_list(game, "Inventory")
	game.ui.change_bag_filter("Consumables")
	await process_frame
	var listed: Array = game.ui.rows.find_children("*", "Button", true, false)
	check(not listed.is_empty() and listed.all(func(card): return not card.accessibility_name.begins_with("Test material")), "Consumable filter excludes materials")
	game.ui.choose_bag_tab("Attributes")
	await process_frame
	check(game.ui.heading_text == "Attributes" and game.ui.pending_add.size() == 6, "Legacy Attributes opens the unified profile with six stats")
	check(game.saves.read(1) == original, "Visiting panels preserves existing save bytes and state")

	var service_tiles := [
		["Rest", "Storage"],
		["Buy Supplies", "Sell Loot"],
		["Buy Equipment", "Sell Items", "Craft Weapon", "Upgrade"],
		["Buy Potions", "Brew Potions"],
		[],
		["Enchant Gear"],
	]
	check(game.ui.panel.get_global_rect() == game.ui.view_safe, "Attributes fills the safe landscape area")
	var original_safe: Rect2 = game.ui.view_safe
	game.ui.view_safe = Rect2(70, 22, 773, 480)
	game.ui.fit_panel()
	await process_frame
	check(game.ui.panel.get_global_rect() == game.ui.view_safe, "Attributes fits asymmetric safe-area insets")
	game._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(game.ui.heading_text == "Adventurer’s pack" and game.blocked, "Back returns from the profile to the pack")
	game._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(game.ui.heading_text == "Paused" and game.blocked, "Back returns from the pack to Pause")
	game._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(not game.blocked, "Back from Pause resumes gameplay")
	for building in range(6):
		game.building = building
		game.ui.service()
		await process_frame
		if building == 4:
			var intro := game.ui.body.get_child(1).get_child(2).get_child(0) as HBoxContainer
			var portrait := intro.get_child(0) as TextureRect
			var dialogue := intro.get_child(1) as Label
			check(portrait != null and portrait.texture.region == Art.region(Art.NPC_KEYS[building])
				and dialogue != null and dialogue.text.contains(Art.NPC[building][2]), "Guild portrait and dialogue share a row")
			var services := game.ui.body.get_child(-1) as GridContainer
			check(services != null and services.get_children().filter(func(tile): return tile is Button and tile.visible and not tile.disabled).size() == 7,
				"All guild service tiles are accessible")
		elif building != 1:
			var portraits: Array = game.ui.rows.find_children("*", "TextureRect", true, false)
			check(not portraits.is_empty() and portraits[0].texture.atlas == Art.ACTORS
				and Art.region(Art.NPC_KEYS[building]).encloses(portraits[0].texture.region), "Distinct service portrait %d" % building)
			var buttons := game.ui.rows.find_children("*", "Button", true, false) as Array[Node]
			check(buttons.map(func(card): return card.accessibility_name) == service_tiles[building]
				and buttons.all(func(card): return card.size == Vector2(124, 124)), "Matching square service tiles %d" % building)
		check(game.ui.panel.get_global_rect() == game.ui.view_safe, "Building %d uses the same safe-area bounds" % building)
		var exit := panel_button(game.ui.panel, "×")
		if exit != null:
			await tap_touch(exit.get_global_rect().get_center())
		check(not game.blocked, "Touch exit returns to gameplay at building %d" % building)
	game.building = 0
	game.ui.storage()
	await process_frame
	await process_frame
	check(game.ui.panel.get_global_rect() == game.ui.view_safe, "Storage controls fit the shared narrow landscape bounds")
	game.ui.close_panel()
	game.ui.view_safe = original_safe
	var main_saves: SaveStore = game.saves
	var before_settings: Dictionary = game.slot
	game.saves = SaveStore.new(main_saves.directory.path_join("settings"))
	game.ui.pause_menu()
	game.ui.audio_settings(game.ui.pause_menu)
	await process_frame
	await process_frame
	check(game.ui.panel.get_global_rect() == game.ui.view_safe, "Settings matches the other menu bounds")
	var preference: bool = game.slot.recover_on_stairs
	var recovery := panel_button(game.ui.panel, "Enabled" if preference else "Disabled")
	check(recovery is CheckButton, "Floor Recovery is a toggle in Settings")
	if recovery != null:
		await tap_touch(recovery.get_global_rect().get_center())
		check(game.saves.read(1).recover_on_stairs != preference and recovery.button_pressed != preference,
			"Floor Recovery updates the displayed state and persists to the character save")
		await tap_touch(recovery.get_global_rect().get_center())
		check(game.saves.read(1).recover_on_stairs == preference, "Floor Recovery can switch back to the saved preference")
	game.saves = main_saves
	game.slot = before_settings
	game.building = 0
	game.ui.storage()
	await process_frame
	await process_frame
	await check_long_list(game, "Storage")
	game.building = 2
	game.ui.gear_offers()
	await process_frame
	check(game.ui.rows.find_children("*", "Button", true, false).size() == 12, "Blacksmith uses a twelve-offer grid")
	game.ui.open_gear_browser("Upgrade")
	await process_frame
	await process_frame
	check(game.ui.panel.get_global_rect() == game.ui.view_safe and game.ui.wearable_picker.cards.size() == 2,
		"Blacksmith shows its equipment details in a full-screen picker")
	check(wallet_beside_close(game.ui.panel), "Weapon advancement shows the wallet beside X")
	var equipped: Dictionary = game.slot.gear.front()
	game.slot.equipped[equipped.slot] = equipped.id
	game.building = 5
	game.ui.service()
	find_action(game.ui.panel, "Enchant Gear").pressed.emit()
	await process_frame
	var detail: Control = game.ui.navigation.detail_pane
	await check_fixed_details(game, detail)
	var statuses := detail.find_children("*", "Label", true, false).filter(func(label): return label.text == "Equipped")
	check(statuses.size() == 1 and statuses[0].get_parent().get_child(-1) == statuses[0]
		and label_texts(statuses[0].get_parent()) == [game.ui.gear_display_name(equipped), "Equipped"],
		"Enchanter places the equipped status to the right of the item name")
	check(wallet_beside_close(game.ui.panel), "Enchant Equipment shows the wallet beside X")
	game.ui.village.select_gear_piece(game.slot.gear[1].id)
	check("Equipped" not in label_texts(game.ui.navigation.detail_pane), "Unequipped gear has no equipped status")
	game.building = 4
	game.ui.service()
	var adventurers := find_action(game.ui.panel, "Adventurers")
	check(adventurers != null and find_action(game.ui.panel, "Manage Expedition") != null,
		"Guild landing has separate Adventurers and Manage Expedition entry points")
	adventurers.pressed.emit()
	await process_frame
	check(game.ui.rows.find_children("*", "Button", true, false).size() == 24, "All 24 contract candidates are accessible")
	check(game.ui.heading_text == "Adventurer Recruitment" and panel_button(game.ui.panel, "Recruitment") == null
		and panel_button(game.ui.panel, "Expedition") == null and panel_button(game.ui.panel, "Warrior") != null
		and panel_button(game.ui.panel, "×") != null, "Recruitment keeps its class filters and header X without duplicate tabs")
	check(wallet_beside_close(game.ui.panel), "Recruitment shows the wallet beside X")
	game.ui.quests()
	await process_frame
	check(game.ui.scroll.scroll_deadzone == 12 and game.ui.scroll.follow_focus, "Guild bounties use shared scroll settings")

	var sprite_rows := {}
	for id in Art.CLASSES + Art.NPC_KEYS + Art.SPECIES:
		var region := Art.region(id)
		sprite_rows[region.position.y] = true
		check(Art.region(id, 3, 6).end.x <= Art.ACTORS.get_width() and region.end.y <= Art.ACTORS.get_height(), "Packed pose dimensions for " + id)
	check(sprite_rows.size() == Art.CLASSES.size() + Art.NPC_KEYS.size() + Art.SPECIES.size(), "Every class, villager, and species has a distinct atlas row")
	for atlas in [Art.ACTORS, Art.COMPANION_ATLAS]:
		var image: Image = atlas.get_image()
		var rows := Art.COMPANION_ROWS.size() if atlas == Art.COMPANION_ATLAS else int(Art.region(Art.SPECIES[0]).position.y / Art.SIZE)
		for row in rows:
			var frames := image.get_region(Rect2i(0, row * Art.SIZE, image.get_width(), Art.SIZE))
			check(frames.detect_alpha() == Image.ALPHA_BIT, "Character frames have crisp pixel edges: %s row %d" % [atlas.resource_path, row])
	game.slot = original
	game.ui.close_panel()

func check_price_cards(cards: Array, screen: String) -> void:
	var first: Button = cards.front()
	var icon_offset: float = first.get_node("CardContent/Icon").get_global_rect().position.y - first.global_position.y
	var price_offset: float = first.get_node("CardContent/Price").get_global_rect().end.y - first.global_position.y
	check(cards.all(func(card):
		var icon: Control = card.get_node("CardContent/Icon")
		var price: Control = card.get_node("CardContent/Price")
		return (absf(card.size.x - first.size.x) <= 1 and card.size.y == first.size.y
			and card.get_global_rect().encloses(price.get_global_rect())
			and is_equal_approx(icon.global_position.y - card.global_position.y, icon_offset)
			and is_equal_approx(price.get_global_rect().end.y - card.global_position.y, price_offset))),
		screen + " uses equal cards with aligned icons and contained prices")

func check_fixed_details(game, pane: Control) -> void:
	var original: Rect2 = game.ui.view_safe
	game.ui.view_safe = Rect2(70, 22, 773, 480)
	game.ui.fit_panel()
	await process_frame
	await process_frame
	var bounds := pane.get_global_rect()
	var visible_details := pane.find_children("*", "Control", true, false).all(func(control):
		return not control.is_visible_in_tree() or bounds.encloses(control.get_global_rect()))
	check(game.ui.view_safe.encloses(bounds) and visible_details
		and pane.find_children("*", "ScrollContainer", true, false).is_empty(),
		game.ui.heading_text + " shows all detail text and controls inside the narrow safe area")
	game.ui.view_safe = original
	game.ui.fit_panel()
	await process_frame

func check_long_list(game, screen_name: String) -> void:
	var scroll: ScrollContainer = game.ui.scroll
	var bar := scroll.get_v_scroll_bar()
	var maximum := bar.max_value - bar.page
	var listed: Array = game.ui.rows.find_children("*", "Button", true, false)
	check(maximum > 0.0 and listed.size() > 30, screen_name + " overflows into a scrollable list")
	check(not listed.is_empty() and listed.all(func(card): return card.mouse_filter == Control.MOUSE_FILTER_PASS and card.action_mode == BaseButton.ACTION_MODE_BUTTON_RELEASE), screen_name + " child tiles allow a drag to reach the scroll container")
	scroll.scroll_vertical = ceili(maximum + 100.0)
	check(absf(scroll.scroll_vertical - maximum) <= 1.0, screen_name + " scroll position clamps at last row")
	await process_frame
	await process_frame
	var last: Button = listed.back()
	check(scroll.get_global_rect().has_point(last.get_global_rect().get_center()),
		screen_name + " final tile has a visible tap target after layout settles")

func wallet_beside_close(node: Node) -> bool:
	var wallet := node.find_child("WalletBalance", true, false) as HBoxContainer
	if wallet == null or not wallet.accessibility_name.contains("bronze"):
		return false
	var header := wallet.get_parent()
	var close := header.get_child(-1) as Button
	return close != null and close.text == "×" and wallet.get_index() == close.get_index() - 1

func panel_button(node: Node, title: String) -> Button:
	for candidate in node.find_children("*", "Button", true, false):
		if candidate.text == title:
			return candidate
	return null

func test_world_services(game) -> void:
	var original: Dictionary = game.slot.duplicate(true)
	var sizes := [Vector2(960, 540), Vector2(1200, 540), Vector2(1728, 972)]
	for size in sizes:
		var a: Vector2 = game.layout.village_camera(Vector2(-100, -100), size)
		var b: Vector2 = game.layout.village_camera(Vector2(2000, 1000), size)
		check((a * 2).x >= minf(size.x, game.layout.village_size.x) and (b * 2).y <= maxf(size.y, game.layout.village_size.y * 2 - size.y),
			"Village camera fits or centers viewport")
		if size.x <= game.layout.village_size.x and size.y <= game.layout.village_size.y:
			check((b + size * 0.5).x <= game.layout.village_size.x and (b + size * 0.5).y <= game.layout.village_size.y,
				"Camera does not expose uninitialized village edges")
	for index in game.DOORS.size():
		var door: Vector2 = game.DOORS[index]
		check(game.can_stand(door + Vector2(0, 24)) and not game.can_stand(door - Vector2(0, 28)), "House approach and wall align")
	check(game.can_stand(game.GATE + Vector2(0, 22)) and not game.can_stand(game.GATE - Vector2(0, 36)), "Portal steps are reachable and stonework blocks passage")
	game.world = "Interior"
	for index in game.layout.interiors.size():
		game.building = index
		check(game.can_stand(game.EXIT) and game.can_stand(game.NPC + Vector2(0, 24)), "Interior exit and dialogue approach remain walkable")
		var paths := AStarGrid2D.new()
		paths.region = Rect2i(Vector2i((game.layout.room_bounds.position / 10).floor()),
			Vector2i((game.layout.room_bounds.size / 10).ceil()) + Vector2i.ONE)
		paths.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
		paths.update()
		for y in range(paths.region.position.y, paths.region.end.y):
			for x in range(paths.region.position.x, paths.region.end.x):
				paths.set_point_solid(Vector2i(x, y), not game.can_stand(Vector2(x, y) * 10))
		var approach := Vector2i(((game.NPC + Vector2(0, 24)) / 10).round())
		check(not paths.get_id_path(Vector2i((game.EXIT / 10).round()), approach).is_empty(),
			"Room furnishings leave a route between the exit and service counter: %d" % index)
		for fixture in game.layout.interiors[index]:
			check(not game.can_stand(fixture.get_center()), "Visible fixture has solid footprint")
	game.building = 4
	game.slot.bronze = 500
	game.slot.attributes = {"VIT": 3}
	game.slot.points = 2
	var guild_state: Dictionary = game.slot.duplicate(true)
	game.ui.service()
	game.ui.reset_attributes()
	check(game.slot == guild_state and is_instance_valid(game.ui.confirmation), "Reset tile prompts before changing the save")
	check(wallet_beside_close(game.ui.confirmation), "Paid reset confirmation puts the wallet beside its X")
	check(game.ui.panel.mouse_behavior_recursive == Control.MOUSE_BEHAVIOR_DISABLED, "Reset dialog blocks underlying service controls")
	panel_button(game.ui.confirmation, "Cancel").pressed.emit()
	check(game.slot == guild_state and game.ui.confirmation == null, "Cancel leaves reset untouched")
	game.ui.reset_attributes()
	game._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(game.slot == guild_state and game.ui.confirmation == null and game.blocked, "Android Back dismisses only the reset dialog")
	game.ui.reset_attributes()
	var confirm := panel_button(game.ui.confirmation, "Confirm reset")
	confirm.pressed.emit()
	confirm.pressed.emit()
	var stored: Dictionary = game.saves.read(1)
	check(stored.bronze == 300 and stored.attributes.is_empty() and stored.points == 5 and stored["class"] == original["class"],
		"Confirm charges once and persists the refunded points")
	game.slot.bronze = 199
	game.ui.reset_attributes()
	check(panel_button(game.ui.confirmation, "Confirm reset").disabled, "Insufficient funds disable reset confirmation")
	game.ui.dismiss_confirmation()
	game.slot.quests = [{"id":"Kills", "window":0, "progress":1, "claimed":false}]
	game.ui.quest_tab = "Active"
	game.ui.quests()
	check(not is_instance_valid(panel_button(game.ui.footer, "Claim")), "Incomplete quest has no Claim action")
	game.ui.confirm_abandon("Kills")
	panel_button(game.ui.confirmation, "Cancel").pressed.emit()
	check(game.slot.quests.size() == 1 and game.ui.quest_tab == "Active", "Cancel keeps quest progress and selected tab")
	game.slot.quests[0].progress = 6
	game.ui.quests()
	check(is_instance_valid(panel_button(game.ui.footer, "Claim")), "Eligible quest reveals Claim")
	game.ui.open_quest_tab("Achievements")
	await process_frame
	await process_frame
	check(game.ui.scroll.get_v_scroll_bar().max_value > game.ui.scroll.get_v_scroll_bar().page, "Achievement journal has reachable overflow")
	check(not is_instance_valid(panel_button(game.ui.rows, "Abandon")), "Permanent achievements have no Abandon button")

	game.building = 2
	game.slot.bronze = 400
	game.slot.items["Ancient Bone"] = 30
	game.slot.items.erase("Cursed Steel")
	var gear: Dictionary = game.slot.gear[0]
	gear.rarity = 5
	gear.upgrade = 1
	game.ui.open_gear_browser("Upgrade")
	check(panel_button(game.ui.panel, "Advance").disabled, "Blacksmith requires both materials")
	var quote := Advance.quote(gear, 2)
	var revision: int = game.slot.revision
	game.ui.wearable_picker.transact(gear.id, 2, 1, revision)
	check(game.slot.revision == revision and gear.upgrade == 1, "Missing material blocks payment")
	game.slot.items["Cursed Steel"] = 10
	game.ui.wearable_picker.transact(gear.id, 2, 1, revision - 1)
	check(game.slot.bronze == 400 and gear.upgrade == 1, "A stale quote cannot charge")
	game.ui.wearable_picker.transact(gear.id, 2, 1, revision)
	game.ui.wearable_picker.transact(gear.id, 2, 1, revision)
	stored = game.saves.read(1)
	check(stored.bronze == 400 - quote.bronze and stored.items["Ancient Bone"] == 30 - quote.materials["Ancient Bone"]
		and stored.items["Cursed Steel"] == 10 - quote.materials["Cursed Steel"] and stored.gear[0].upgrade == 2,
		"A single rendered quote charges each ingredient once and saves")
	var weapon := stored.gear[0] as Dictionary
	var peer := weapon.duplicate(true)
	peer.id = "second-advance"
	peer.upgrade = 30
	weapon.slot = "Weapon"
	peer.slot = "Weapon"
	stored.gear.append(peer)
	stored.equipped["Weapon"] = peer.id
	stored.equipped.erase("Helmet")
	game.slot = stored
	game.ui.open_gear_browser("Upgrade")
	var picker = game.ui.wearable_picker
	check("Equipped Equipment" in label_texts(picker.cards[1]) and "+30 Advancement" in label_texts(picker.cards[1])
		and panel_button(picker.cards[1], "Maxed").disabled, "Blacksmith shows the equipped weapon on open")
	var comparison: Control = picker.cards[1].get_child(0)
	picker.tiles[weapon.id].pressed.emit()
	check(picker.selected == weapon.id and "+2 Advancement" in label_texts(picker.cards[0])
		and picker.cards[1].get_child(0) == comparison, "Selecting another weapon only changes the left card")
	await check_fixed_details(game, picker.cards[0])
	await check_fixed_details(game, picker.cards[1])
	var advance_button := panel_button(picker.cards[0], "Advance")
	var action_gap: Control = advance_button.get_parent().get_parent().get_child(-2)
	check(action_gap.size.y <= 24 and advance_button.size.y >= 48
		and picker.cards[0].size.y == picker.cards[1].size.y,
		"Advancement comparison cards fit their contents and keep full-size touch actions")
	picker.tiles[peer.id].pressed.emit()
	check(picker.selected == peer.id and "+30 Advancement" in label_texts(picker.cards[0]),
		"The equipped weapon can also be selected from the grid")
	panel_button(picker.cards[1], "Reset").pressed.emit()
	panel_button(game.ui.confirmation, "Reset").pressed.emit()
	check("+0 Advancement" in label_texts(picker.cards[0]) and "+0 Advancement" in label_texts(picker.cards[1])
		and game.saves.read(1).equipped["Weapon"] == peer.id, "Reset on the equipped card updates both views of that weapon")
	stored = game.slot
	picker.switch_category("Helmet")
	check(game.ui.heading_text == "Helmet Advancement" and picker.selected.is_empty()
		and "Empty slot" in label_texts(picker.cards[1]), "Category switching shows when the new slot has no equipped item")
	for index in range(Equipment.CAPACITY - 2):
		var extra := weapon.duplicate()
		extra.id = "full-weapon-%d" % index
		stored.gear.append(extra)
	stored.items["Slime Gel"] = 4
	var wallet: int = stored.bronze
	game.ui.village.craft_weapon_quote()
	check(panel_button(game.ui.panel, "Craft weapon").disabled, "Crafting at the weapon cap disables the paid action")
	game.ui.village.craft()
	check(game.slot.bronze == wallet and game.slot.items["Slime Gel"] == 4,
		"Full-capacity crafting does not spend currency or ingredients")
	check(game.commit(original), "Restore pre-fixture save")
	game.load_village(Vector2(660, 385))

func test_achievement_catalog() -> void:
	var ids := {}
	var category_counts := {}
	for entry in Achievements.ENTRIES:
		check(not ids.has(entry[0]), "Achievement stable ID is unique: " + entry[0])
		ids[entry[0]] = true
		category_counts[entry[2]] = category_counts.get(entry[2], 0) + 1
		if entry[0] == entry[1]:
			continue
		for delta in [-1, 0, 1]:
			var sample := Rules.new_slot(1, "Warrior", 1000)
			var amount: int = entry[6] + delta
			match entry[5]:
				"kills": sample.kills = amount
				"clears": sample.clears = amount
				"level": sample.level = amount
				"wallet": sample.bronze = amount
				_: sample.achievement_stats[entry[5]] = amount
			AchievementRules.evaluate(sample, 1234)
			check(sample.achievements.has(entry[0]) == (delta >= 0), "%s threshold %+d" % [entry[1], delta])
			if delta >= 0:
				check(AchievementRules.progress(sample, entry) == entry[6] and sample.achievement_dates[entry[0]] == 1234,
					"Earned progress clamps and retains a date: " + entry[1])
	check(ids.size() == 83 and category_counts == {
		"Combat": 12, "Dungeon": 13, "Progression": 10, "Equipment": 10, "Party": 10, "Economy": 16, "Expedition": 12
	}, "83 distinct entries in the specified categories")
	var legacy := ["First Kill", "First Clear", "Party Intact", "Full Party", "Masterwork +10", "Mythic Find", "Level 10"]
	check(legacy.all(func(id): return ids.has(id)), "All original persistent achievement IDs remain")

func test_achievement_groups() -> void:
	var groups := Achievements.gallery_groups()
	var counted := {}
	var standalone := []
	var families := 0
	for group in groups:
		var members: Array = group.members
		if members.size() == 1:
			standalone.append(members[0][0])
		else:
			families += 1
		for member in members:
			check(not member.is_empty() and not counted.has(member[0]) and member[2] == members[0][2],
				"Each gallery member is unique and belongs to its family category")
			counted[member[0]] = true
	check(groups.size() == 33 and families == 23 and counted.size() == 83, "Gallery contains 33 cards for 83 achievements")
	check(["First Kill", "First Clear", "Mythic Find", "Party Intact", "Full Party", "first_companion"].all(func(id): return id in standalone),
		"All six specified achievements remain standalone")
	var test_slot := Rules.new_slot(1, "Warrior", 1000)
	var hunt: Array = groups[1].members
	for example in [[45, 0], [100, 1], [500, 2], [10000, 4]]:
		test_slot.kills = example[0]
		AchievementRules.evaluate(test_slot, 1234)
		var preview := AchievementRules.next_tier(hunt, test_slot.achievements)
		check(preview == hunt[example[1]], "Monster Hunter preview advances at %d kills" % example[0])
	check(hunt.all(func(member): return member[0] in test_slot.achievements), "A single jump can award several tiers")
	check(AchievementRules.next_tier(hunt, ["monster_hunter_2"]) == hunt[0],
		"Out-of-order earned tiers leave the earliest unearned tier as preview")

func test_achievement_events(content: Dictionary) -> void:
	var slot := Rules.new_slot(1, "Warrior", 1800)
	slot.bronze = 1100
	AchievementRules.evaluate(slot, 1800)
	slot.bronze = 300
	AchievementRules.evaluate(slot, 1801)
	check("growing_fortune" in slot.achievements and slot.achievement_dates.growing_fortune == 1800,
		"Spending preserves wallet badges and their dates")
	MarketRules.stock(slot, content, 1800)
	check(not MarketRules.buy_supply(slot, content, "Small Healing Potion", 99), "Failed supply purchase excluded")
	check(MarketRules.buy_supply(slot, content, "Small Healing Potion", 2) and slot.achievement_stats.purchases == 1,
		"Buying two units is one purchase")
	var rng := RandomNumberGenerator.new()
	var gear := MarketRules.roll_gear(rng, 1, 0, "Warrior", "gear-achievement-test")
	MarketRules.award_gear(slot, gear)
	slot.bronze = 10_000
	slot.items["Slime Gel"] = 100
	slot.items["Goblin Ear"] = 100
	check(not Advance.advance(slot, gear, 31, rng) and not slot.achievement_stats.has("upgrades"),
		"Failed upgrade is excluded")
	for step in 5:
		check(Advance.advance(slot, gear, step + 1, rng), "Upgrade step +%d" % (step + 1))
		AchievementRules.record_upgrade(slot, step + 1)
	check(slot.achievement_stats.upgrades == 5 and slot.achievement_stats.best_upgrade == 5
		and slot.achievement_stats.gear_found == 1, "Upgrade counters exclude failures and item movement")
	AchievementRules.evaluate(slot)
	check(["first_upgrade", "improving_arsenal", "refined_arsenal"].all(func(id): return id in slot.achievements),
		"Multiple upgrade milestones all unlock")
	var offers := GuildRules.offers(slot, 1800)
	check(GuildRules.accept(slot, offers[0], 1800), "Accept repeatable quest for claim counting")
	GuildRules.record(slot, offers[0]).progress = 6
	slot.items["Goblin Ear"] = 5
	check(GuildRules.claim(slot, offers[0]) and not GuildRules.claim(slot, offers[0])
		and slot.achievement_stats.quest_claims == 1, "Repeatable quest claim only counts once")
	for id in ["Alden", "Cora", "Iris", "Lys"]:
		slot.contracts.append({"id": id, "class": Art.COMPANIONS[id], "hp": 160.0, "down": 0.0})
	check(Rules.start_raid(slot, 1800, 9), "Snapshot starting companion identities")
	slot.raid.floor = 4
	slot.raid.cleared = true
	slot.raid.total = 1100.0
	slot.raid.elapsed = 100.0
	var complete := Rules.finish(slot, "Clear", 2000)
	check(complete.achievement_stats.raid_25 == 1 and complete.achievement_stats.raid_20 == 1
		and complete.achievement_stats.full_survival == 1 and complete.achievement_stats.ally_raids == 1,
		"Full raid registers both timed milestones and four starting survivors")
	var replacement := slot.duplicate(true)
	replacement.raid.elapsed = 100.01
	replacement.contracts.back().id = "Garr"
	var other := Rules.finish(replacement, "Clear", 2000)
	check(other.achievement_stats.raid_25 == 1 and not other.achievement_stats.has("raid_20")
		and not other.achievement_stats.has("full_survival") and other.achievement_stats.ally_raids == 1,
		"Active-time boundary and replacement do not satisfy four-companion survival")
	slot.contracts[0].hp = 0.0
	slot.contracts[0].down = 2.0
	slot.items[Items.FEATHER] = 1
	var extracted := Rules.finish(slot, "Extracted", 2000)
	check(extracted.achievement_stats.extracts == 1 and extracted.achievement_stats.rescues == 1
		and not extracted.achievement_stats.has("raid_25"), "Extraction and rescue count without a raid-clear credit")
	var defeated := Rules.finish(slot, "Defeat", 2000)
	check(not defeated.achievement_stats.has("extracts") and not defeated.achievement_stats.has("raid_25"),
		"Defeat neither extracts nor clears the raid")
	check(Rules.finish(extracted, "Extracted", 2000) == extracted, "Resolved outcomes cannot increment progress again")

func test_guild_update(game) -> void:
	var previous: Dictionary = game.slot.duplicate(true)
	game.world = "Interior"
	game.building = 4
	game.slot.contracts.clear()
	game.slot.bronze = Economy.RECRUIT * 4
	game.ui.contracts()
	await process_frame
	await process_frame
	var cards: Array = game.ui.rows.find_children("*", "Button", true, false)
	check(cards.size() == 24, "Recruitment includes 12 original and 12 additional adventurers")
	var alden: Button = cards.front()
	await tap_touch(alden.get_global_rect().get_center())
	check(game.ui.heading_text == "Alden", "Touch opens the identified companion")
	var hire := panel_button(game.ui.footer, "Hire")
	check(is_instance_valid(hire) and not hire.disabled, "Hire enabled for valid funds and capacity")
	await tap_touch(hire.get_global_rect().get_center())
	check(game.ui.confirmation != null and game.slot.contracts.is_empty(), "Hiring requires confirmation")
	game._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(game.ui.confirmation == null and game.ui.heading_text == "Alden" and game.slot.contracts.is_empty(),
		"Android Back notification closes only the confirmation")
	hire.pressed.emit()
	var confirm := panel_button(game.ui.confirmation, "Confirm hire")
	confirm.pressed.emit()
	confirm.pressed.emit()
	check(game.slot.contracts.size() == 1 and game.slot.contracts[0].id == "Alden"
		and game.slot.bronze == Economy.RECRUIT * 3 and game.slot.achievement_stats.hires == 1,
		"Confirmed hire records one debit, contract and achievement increment")
	game.ui.switch_contract_filter("Guardian")
	await process_frame
	await process_frame
	check(game.ui.rows.find_children("*", "Button", true, false).size() == 4, "Class filter shows only its four Guardians")
	game.ui.open_contract("Cora", false)
	game._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(game.ui.contract_filter == "Guardian" and game.ui.heading_text == "Adventurer Recruitment",
		"Companion Back returns to the filtered roster")
	game.slot.bronze = 0
	game.ui.open_contract("Cora", false)
	check(panel_button(game.ui.footer, "Hire").disabled and game.ui.feedback.text.contains("Insufficient"),
		"Insufficient funds disable Hire with a reason")
	game.slot.bronze = 2000
	for id in ["Brynn", "Edra", "Lys"]:
		game.ui.change_contract(id, Art.COMPANIONS[id], false)
	game.ui.open_contract("Cora", false)
	check(not panel_button(game.ui.footer, "Hire").disabled, "Full main party still permits reserve recruitment")
	game.ui.party_management()
	game.ui.open_contract("Alden", true)
	panel_button(game.ui.footer, "End contract").pressed.emit()
	panel_button(game.ui.confirmation, "Cancel").pressed.emit()
	check(game.slot.contracts.size() == 4, "Cancel contract termination preserves party")
	panel_button(game.ui.footer, "End contract").pressed.emit()
	panel_button(game.ui.confirmation, "End contract").pressed.emit()
	check(game.slot.contracts.size() == 3 and game.ui.heading_text == "Expedition Management", "Confirmed termination returns to party overview")
	game.ui.service()
	find_action(game.ui.panel, "Achievements").pressed.emit()
	await process_frame
	var gallery_close := panel_button(game.ui.panel, "×")
	check(game.ui.heading_text == "Achievements" and gallery_close != null
		and gallery_close.get_parent() == game.ui.stack.get_child(0)
		and panel_button(game.ui.panel, "Back") == null and panel_button(game.ui.panel, "Available") == null
		and panel_button(game.ui.panel, "Active") == null and panel_button(game.ui.panel, "Achievements") == null
		and panel_button(game.ui.panel, "Sell Loot") == null, "Guild opens a standalone Achievements page with only a header X")
	gallery_close.pressed.emit()
	check(find_action(game.ui.panel, "Achievements") != null, "Achievements X returns to the Guild landing")
	find_action(game.ui.panel, "Achievements").pressed.emit()
	await process_frame
	await process_frame
	var gallery: ScrollContainer = game.ui.scroll
	var location := gallery.get_global_rect().get_center()
	game.direction = Vector2.ZERO
	var old_touch := Input.emulate_touch_from_mouse
	Input.emulate_touch_from_mouse = true
	await drag_touch(location + Vector2(0, 55), location - Vector2(0, 60))
	Input.emulate_touch_from_mouse = old_touch
	check(gallery.scroll_vertical > 0 and game.ui.quest_tab == "Achievements"
		and game.direction == Vector2.ZERO and is_instance_valid(game.ui.achievement_toast)
		and game.ui.achievement_toast.mouse_behavior_recursive == Control.MOUSE_BEHAVIOR_DISABLED,
		"Gallery drag scrolls without opening a detail, moving the world or intercepting via toast")
	# Settle the selection independently of kinetic scrolling and focus reveal.
	game.ui.quests()
	await process_frame
	await process_frame
	gallery = game.ui.scroll
	var gallery_cards: Array = game.ui.rows.find_children("*", "Button", true, false)
	var visible_entry: Button = gallery_cards[6]
	var row_offset := visible_entry.get_global_rect().position.y - gallery.get_global_rect().position.y
	gallery.scroll_vertical += roundi(row_offset) - 8
	await process_frame
	await process_frame
	var carried_offset := gallery.scroll_vertical
	check(gallery.get_global_rect().encloses(visible_entry.get_global_rect()), "A scrolled gallery card is fully tappable")
	await tap_touch(visible_entry.get_global_rect().get_center())
	check(game.ui.heading_text == Achievements.gallery_groups()[6].label, "Touch opens the selected family")
	panel_button(game.ui.panel, "×").pressed.emit()
	await process_frame
	await process_frame
	check(game.ui.scroll.scroll_vertical == carried_offset, "Detail X restores gallery offset %d (actual %d)" % [
		carried_offset, game.ui.scroll.scroll_vertical])
	await test_grouped_achievement_ui(game)
	var companion_rows := {}
	for id in Art.COMPANIONS:
		var texture := Art.actor_atlas(id)
		var original := texture.get_image()
		var frames := {}
		check(Art.portrait(id).atlas == texture and texture == Art.COMPANION_ATLAS, "UI and world use the same atlas for " + id)
		for direction in 4:
			for pose in Art.ATLAS_POSES:
				var frame := Rect2i(Art.region(id, direction, pose))
				var region := original.get_region(frame)
				check(region.get_used_rect().has_area() and frame.end.x <= texture.get_width()
					and frame.end.y <= texture.get_height(), "%s has visible direction %d pose %d" % [id, direction, pose])
				frames[hash(region.get_data())] = true
		check(frames.size() >= 24, "Directional animation frames differ for " + id)
		companion_rows[Art.region(id).position.y] = true
	check(companion_rows.size() == 12, "Every companion has its own atlas row")
	previous.revision = game.slot.revision
	check(game.commit(previous, false), "Restore save after guild fixtures")
	game.ui.clear_achievement_toast()
	game.load_village(Vector2(660, 385))

func test_grouped_achievement_ui(game) -> void:
	game.slot.kills = 45
	Rules.achievement(game.slot, "First Kill")
	game.ui.quests()
	await process_frame
	var cards: Array = game.ui.rows.find_children("*", "Button", true, false)
	var hunt: Button = cards[1]
	var labels := label_texts(hunt)
	check(cards.size() == 33 and "Monster Hunter I" in labels and "Defeat 100 eligible dungeon enemies." in labels
		and "In progress  ·  45 / 100" in labels and "0 / 5 tiers earned" in labels, "Category sections and honest family preview")
	await process_frame
	check(cards.all(func(card):
		return is_equal_approx(card.size.y, card.get_parent().get_child(0).size.y)),
		"Achievement cards have equal heights within each category")
	game.slot.kills = 100
	AchievementRules.evaluate(game.slot, 1234)
	game.ui.quests()
	game.ui.scroll.scroll_vertical = 0
	await process_frame
	await process_frame
	hunt = game.ui.rows.find_children("*", "Button", true, false)[1]
	labels = label_texts(hunt)
	check("Monster Hunter I" in labels and "Earned · Unclaimed  ·  100 / 100" in labels
		and "1 / 5 tiers earned" in labels, "Family prioritizes earned reward until claimed")
	check("Combat   2 / 12" in label_texts(game.ui.panel) and panel_button(game.ui.panel, "All statuses") == null,
		"Category heading replaces filter")
	game.ui.scroll.scroll_vertical = 0
	await process_frame
	await tap_touch(hunt.get_global_rect().get_center())
	var members: Array = Achievements.gallery_groups()[1].members
	check(game.ui.heading_text == "Monster Hunter" and game.ui.rows.get_child_count() == 5,
		"Touch opens one detail sheet containing all five tiers")
	for index in mini(members.size(), game.ui.rows.get_child_count()):
		var member: Array = members[index]
		var row_labels := label_texts(game.ui.rows.get_child(index))
		check(member[1] in row_labels and member[3] in row_labels, "Detail row retains real title and condition")
	var claim := panel_button(game.ui.rows, "Claim reward")
	var before: int = game.slot.bronze
	claim.pressed.emit()
	claim.pressed.emit()
	check(game.slot.bronze == before + 20 and AchievementRules.claimed(game.saves.read(game.slot.slot), "monster_hunter_1"),
		"Repeated UI taps award the tier only once")
	await process_frame
	var detail_scroll: ScrollContainer = game.ui.scroll
	var detail_area := detail_scroll.get_global_rect()
	var bar := detail_scroll.get_v_scroll_bar()
	if bar.max_value - bar.page > 1.0:
		var old_touch := Input.emulate_touch_from_mouse
		Input.emulate_touch_from_mouse = true
		await drag_touch(detail_area.get_center() + Vector2(0, 70), detail_area.get_center() - Vector2(0, 90))
		Input.emulate_touch_from_mouse = old_touch
		check(detail_scroll.scroll_vertical > 0 and game.ui.heading_text == "Monster Hunter", "Overflowing reward rows scroll with touch")
	else:
		check(game.ui.rows.get_children().all(func(row): return detail_area.encloses(row.get_global_rect())),
			"All reward rows are reachable when the detail fits on screen")
	game._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(game.ui.quest_tab == "Achievements", "Back closes detail and restores the gallery")
	game.slot.kills = 10000
	AchievementRules.evaluate(game.slot, 1235)
	game.ui.quests()
	await process_frame
	cards = game.ui.rows.find_children("*", "Button", true, false)
	labels = label_texts(cards[1])
	check("All tiers earned  •  5 / 5" in labels, "Completed family presents all-earned count")
	check(label_texts(game.ui.panel).any(func(value): return value.contains(" / 83 (")), "Gallery counts achievement tiers")

func label_texts(parent: Node) -> Array:
	return parent.find_children("*", "Label", true, false).map(func(label): return label.text)

func test_expedition_rules() -> void:
	var slot := Rules.new_slot(1, "Warrior", 1000)
	for index in 24:
		slot.contracts.append({"id": "Member %d" % index, "class": "Warrior", "hp": 160.0, "down": 0.0})
	var legacy: Array = slot.contracts.duplicate(true)
	Expeditions.normalize(slot)
	check(slot.party_assignments.main == ["Member 0", "Member 1", "Member 2", "Member 3"] and slot.contracts == legacy, "Legacy companions migrate without changing contracts")
	for index in 4:
		slot.revision += 1
		check(Expeditions.create(slot, "Party %d" % index), "Create separate persistent party")
		var id: String = slot.party_assignments.keys().back()
		for member in range(4 + index * 5, mini(24, 9 + index * 5)):
			check(Expeditions.assign(slot, "Member %d" % member, id), "Assign an available reserve")
		check(Expeditions.deploy(slot, id) == (index < 3), "Only three independent parties can deploy")
	var assignments: Dictionary = slot.party_assignments.duplicate(true)
	Expeditions.normalize(slot)
	check(slot.party_assignments == assignments and Expeditions.deployed(Expeditions.plan(slot)).size() == 19, "Idempotent migration and four-party cap")
	check(not Expeditions.assign(slot, "Member 19", "main"), "Main party allows only four companions")
	check(Rules.start_raid(slot, 1000, 4), "Start a four-party expedition")
	check(slot.raid.party_size == 20 and slot.raid.starting_companions.size() == 4, "Lock expedition size and distinct main identities")
	check(not Expeditions.assign(slot, "Member 19", "party-1"), "No mid-raid assignment")
	for size in [1, 5, 10, 15, 20]:
		var factor := Expeditions.factors(size)
		var extra: int = size - 1
		check(factor.is_equal_approx(Vector4(1.0 + 0.12 * extra, 1.0 + 0.08 * extra, 1.0 + 0.025 * extra, 1.0 + 0.20 * extra)), "Exact expedition factors for %d" % size)
	slot.raid.floor = 4
	slot.raid.cleared = true
	slot.raid.total = 900.0
	var result := Rules.finish(slot, "Clear", 2000)
	check(result.achievement_stats.raid_15 == 1 and result.achievement_stats.raid_20 == 1 and result.achievement_stats.raid_25 == 1, "Exactly 15 active minutes satisfies all timed tiers")
	check(result.achievement_stats.survival_10 == 1 and result.achievement_stats.survival_20 == 1, "Survival counts original deployed members")
	slot.contracts[18].hp = 0
	slot.contracts[18].down = 2
	slot.contracts[19].hp = 0
	slot.contracts[19].down = 2
	slot.items[Items.FEATHER] = 1
	result = Rules.finish(slot, "Defeat", 2000)
	check(result.last_result.rescued == ["Member 18"] and result.contracts[19].id == "Member 19" and result.contracts[19].down == 2, "Raid rescue uses shared stock and leaves reserves alone")

func test_home_storage() -> void:
	var profile := Rules.new_slot(1, "Warrior", 1700)
	profile.erase("stored_gear")
	profile.items.merge({"Slime Gel": 713, "Goblin Ear": 559, "Wolf Fang": 422, "Sealed Key": 1, "Veteran Sigil": 2})
	profile.protected_items = ["Sealed Key"]
	profile.non_storable_items = ["Veteran Sigil"]
	profile.storage = {"Goblin Ear": 212, "Wolf Fang": HomeStorage.MAX_STACK - 15}
	profile.restored_trophies = {"Goblin Ear": 27}
	var random := RandomNumberGenerator.new()
	for index in Equipment.CAPACITY:
		var piece := MarketRules.roll_gear(random, 2, 3, "Warrior", "stored-%d" % index)
		profile.gear.append(piece)
	profile.equipped[profile.gear[0].slot] = profile.gear[0].id
	profile.contracts = [{"id": "Cora", "equipped": {profile.gear[1].slot: profile.gear[1].id}, "hp": 160.0, "down": 0.0}]
	profile.gear[2].locked = true
	profile.gear[3].favorite = true
	var before: Array = profile.gear.duplicate(true)
	var wallet: int = profile.bronze
	check(HomeStorage.deposit_all(profile) == 4 and profile.gear == before,
		"Bulk transfer moves four eligible stacks and leaves equipment unchanged")
	check(profile.items == {"Sealed Key": 1, "Veteran Sigil": 2, "Wolf Fang": 422} and profile.storage["Wolf Fang"] == HomeStorage.MAX_STACK - 15,
		"Items that are protected or exceed the destination stack capacity stay in the pack")
	check(profile.bronze == wallet and profile.storage["Slime Gel"] == 713 and profile.storage["Goblin Ear"] == 771
		and profile.stored_restored_trophies["Goblin Ear"] == 27,
		"Stacks merge without loss and gear, currency and restored-trophy accounting retain their original values")
	check(HomeStorage.deposit_all(profile) == 0 and not HomeStorage.move_stack(profile, "Goblin Ear", 772, true),
		"Repeat deposit and an oversized withdrawal change nothing")
	check(HomeStorage.move_stack(profile, "Goblin Ear", 16, true) and profile.items["Goblin Ear"] == 16
		and profile.storage["Goblin Ear"] == 755 and profile.restored_trophies["Goblin Ear"] == 16,
		"Custom withdrawal moves exactly 16 items and retains buyback provenance")
	check(HomeStorage.move_stack(profile, "Wolf Fang", 15, false) and profile.items["Wolf Fang"] == 407
		and profile.storage["Wolf Fang"] == HomeStorage.MAX_STACK, "Individual deposits can fit the remaining destination space")

func test_category_capacity() -> void:
	var slot := Rules.new_slot(1, "Warrior", 1800)
	var rng := RandomNumberGenerator.new()
	for index in 99:
		var piece := MarketRules.roll_gear(rng, 1, 0, "Warrior", "weapon-%d" % index)
		piece.slot = "Weapon"
		slot.gear.append(piece)
	slot.equipped.Weapon = slot.gear[0].id
	var incoming := MarketRules.roll_gear(rng, 1, 2, "Warrior", "cap")
	incoming.slot = "Weapon"
	check(MarketRules.award_gear(slot, incoming) and Equipment.owned(slot, "Weapon").size() == 100, "Equipped ID counts once at the cap")
	for index in 3:
		var overflow := incoming.duplicate()
		overflow.id = "overflow-%d" % index
		check(not MarketRules.award_gear(slot, overflow), "Overflow item is rejected without replacing existing equipment")
	check(slot.gear.back().id == "cap" and slot._gear_voided == 3 and slot.overflow.is_empty(), "Batch overflow is counted in order")
	var offer := incoming.duplicate()
	offer.id = "offer"
	slot.merchant = {"offers": [{"gear": offer, "bought": false}]}
	slot.bronze = 10000
	check(not MarketRules.buy_gear(slot, 0) and slot.bronze == 10000 and not slot.merchant.offers[0].bought, "Full category purchases leave stock and wallet unchanged")
	offer.slot = "Shield"
	check(MarketRules.buy_gear(slot, 0), "Other categories retain room independently")
	slot.wearable_version = 1
	var old_piece := incoming.duplicate(true)
	old_piece.id = "legacy-overflow"
	old_piece.tier = 11
	old_piece.upgrade = 5
	old_piece.advance_bonus = {"ATK": 3}
	old_piece.advance_stats = ["ATK"]
	slot.stored_gear = [old_piece]
	Migration.migrate(slot)
	var migrated := slot.gear.back() as Dictionary
	check(Equipment.owned(slot, "Weapon").size() == 101 and migrated.id == "legacy-overflow" and not migrated.has("tier")
		and migrated.advance_bonus == {"ATK": 3} and migrated.advance_stats == ["ATK"], "Legacy overflow and advancement stay intact")
	check(Equipment.contribution(migrated, "ATK") == 19 + incoming.modifiers.get("ATK", 0), "Migration preserves historical attack and its advancement")

func find_action(node: Node, name_text: String) -> Button:
	for button in node.find_children("*", "Button", true, false):
		if button.accessibility_name == name_text or button.accessibility_name.begins_with(name_text + ","):
			return button
	return null

func roster_section(game, name_text: String) -> Control:
	for label in game.ui.rows.find_children("*", "Label", true, false):
		if label.text == name_text:
			return label.get_parent().get_parent()
	return null

func test_home_and_parties(game) -> void:
	var profile := Rules.new_slot(1, "Mage", game.time())
	profile.name = "Aldren"
	profile.revision = game.saves.read(1).revision
	profile.items.merge({"Goblin Ear": 734, "Slime Gel": 21})
	for index in 60:
		profile.items["Material %02d" % index] = index + 3
	var candidates: Dictionary = game.ui.recruit_catalog
	for id in candidates:
		profile.contracts.append({"id": id, "class": candidates[id], "hp": 160.0, "down": 0.0})
	Expeditions.normalize(profile)
	profile.revision += 1
	check(Expeditions.create(profile, "North Scouts"), "Create roster section fixture")
	var id: String = profile.expedition_parties.keys().front()
	var scout: String = profile.contracts[4].id
	var reserve: String = profile.contracts[5].id
	Expeditions.assign(profile, scout, id)
	Expeditions.deploy(profile, id)
	profile.revision += 1
	check(Expeditions.create(profile, "Reserve Watch"), "Create an undeployed party for departure review")
	check(game.commit(profile, false), "Persist storage and party fixture")
	game.load_village(game.DOORS[0])
	game.interact()
	game.ui.switch_storage(false)
	await process_frame
	await process_frame
	var before: Dictionary = game.slot.duplicate(true)
	var deposit := panel_button(game.ui.panel, "Deposit All")
	var ear := find_action(game.ui.rows, "Goblin Ear")
	var viewport: Rect2 = game.ui.scroll.get_global_rect()
	var previous_emulation := Input.emulate_touch_from_mouse
	Input.emulate_touch_from_mouse = true
	await drag_touch(ear.get_global_rect().get_center(), ear.get_global_rect().get_center() - Vector2(0, 78))
	check(game.ui.scroll.scroll_vertical > 0 and game.ui.confirmation == null and game.slot == before,
		"Home Storage accepts a drag on an item without opening its quantity dialog or writing")
	await tap_touch(deposit.get_global_rect().get_center())
	check(is_instance_valid(game.ui.confirmation) and game.slot == before, "Pinned Deposit All requires confirmation")
	var standing: Vector2 = game.pos
	await tap_touch(game.ui.joy_center, 2)
	check(game.direction == Vector2.ZERO and game.pos == standing and game.slot == before, "Storage confirmation blocks touch through to the dungeon controls")
	panel_button(game.ui.confirmation, "Cancel").pressed.emit()
	check(game.slot == before, "Cancelling bulk deposit leaves the snapshot unchanged")
	deposit.pressed.emit()
	var confirm := panel_button(game.ui.confirmation, "Deposit All")
	confirm.pressed.emit()
	confirm.pressed.emit()
	check(game.slot.revision == before.revision + 1 and game.slot.items.is_empty() and game.slot.storage["Goblin Ear"] == 734
		and game.slot.storage.size() == before.items.size(), "Confirm commits all stored stacks once and refreshes the deposit view")
	panel_button(game.ui.panel, "Withdraw").pressed.emit()
	await process_frame
	await process_frame
	check(panel_button(game.ui.footer, "Withdraw All") == null and game.ui.scroll.scroll_vertical <= 1, "Withdraw shows a fresh list with no bulk action")
	ear = find_action(game.ui.rows, "Goblin Ear")
	await tap_touch(ear.get_global_rect().get_center())
	var dialog: Control = game.ui.confirmation
	var quantity: LineEdit = dialog.find_children("*", "LineEdit", true, false).front()
	find_action(dialog, "Increase quantity").pressed.emit()
	check(quantity.text == "2", "Quantity plus advances from one")
	panel_button(dialog, "Max").pressed.emit()
	check(quantity.text == "734", "Max selects the complete available stack")
	quantity.text = "27"
	quantity.text_changed.emit(quantity.text)
	find_action(dialog, "Decrease quantity").pressed.emit()
	check(quantity.text == "26", "Quantity minus updates manually entered input")
	panel_button(dialog, "Withdraw").pressed.emit()
	check(game.slot.items["Goblin Ear"] == 26 and game.slot.storage["Goblin Ear"] == 708
		and game.saves.read(1).storage == game.slot.storage, "Custom quantity applies to both inventories and the saved profile immediately")

	game.load_village(game.DOORS[4])
	game.interact()
	game.ui.service()
	find_action(game.ui.panel, "Manage Expedition").pressed.emit()
	await process_frame
	await process_frame
	var pencil := find_action(game.ui.rows, "Rename Vanguard")
	await tap_touch(pencil.get_global_rect().get_center())
	dialog = game.ui.confirmation
	var name_field: LineEdit = dialog.find_children("*", "LineEdit", true, false).front()
	check(name_field.text == Expeditions.MAIN_NAME and name_field.max_length == 24, "The main party pencil prefills the name and enforces the limit")
	var unchanged: Dictionary = game.slot.duplicate(true)
	name_field.text = "   NORTH SCOUTS   "
	panel_button(dialog, "Save").pressed.emit()
	check(game.slot == unchanged and game.ui.confirmation == dialog, "Duplicate names are rejected without closing or changing the save")
	name_field.text = "\u00a0\u2003"
	panel_button(dialog, "Save").pressed.emit()
	check(game.slot == unchanged and game.ui.confirmation == dialog, "Unicode whitespace-only names cannot be saved")
	check(not Expeditions.rename(game.slot, "missing", "Valid name")
		and not Expeditions.rename(game.slot, Expeditions.MAIN, "ABCDEFGHIJKLMNOPQRSTUVWXY"), "Unknown party IDs and 25-character names are rejected")
	name_field.text = "  Golden Guard "
	panel_button(dialog, "Save").pressed.emit()
	check(Expeditions.party_name(game.slot, Expeditions.MAIN) == "Golden Guard" and game.ui.confirmation == null
		and game.slot.party_assignments == unchanged.party_assignments, "Main rename keeps the same party ID and every assignment")
	game.ui.party_name_dialog(id)
	dialog = game.ui.confirmation
	name_field = dialog.find_children("*", "LineEdit", true, false).front()
	name_field.text = "Dawn Scouts"
	panel_button(dialog, "Save").pressed.emit()
	game.select_slot(1)
	check(Expeditions.party_name(game.slot, id) == "Dawn Scouts" and Expeditions.party_name(game.slot, Expeditions.MAIN) == "Golden Guard"
		and game.slot.expedition_parties[id].deploy and game.slot.expedition_parties[id].leader == scout,
		"Both names survive reloading the slot with leader and deployment intact")

	game.ui.expedition_roster()
	await process_frame
	await process_frame
	var section := roster_section(game, "Dawn Scouts")
	var bench := roster_section(game, "Unassigned Adventurers")
	check(find_action(section, scout).accessibility_name.contains("Party leader") and find_action(bench, reserve) != null
		and find_action(section, scout).accessibility_name.find("Dawn Scouts") < 0, "Roster places a colored leader card in its own named section without repeating the name")
	var main_card := find_action(roster_section(game, "Golden Guard"), "You")
	await drag_touch(main_card.get_global_rect().get_center(), game.ui.scroll.get_global_rect().position + Vector2(125, 12))
	check(game.ui.heading_text == "Adventurer Roster" and game.ui.scroll.scroll_vertical > 0, "Adventurer cards pass touch drags to the roster’s scroll container")
	var scroll_bar: VScrollBar = game.ui.scroll.get_v_scroll_bar()
	game.ui.scroll.scroll_vertical = int(scroll_bar.max_value - scroll_bar.page)
	await process_frame
	check(game.ui.scroll.get_global_rect().has_point(find_action(bench, game.slot.contracts.back().id).get_global_rect().get_center()),
		"The last unassigned adventurer is reachable by scrolling")
	Input.emulate_touch_from_mouse = previous_emulation
	game.ui.assign_adventurer(reserve)
	var choice := find_action(game.ui.rows, "Dawn Scouts")
	choice.pressed.emit()
	check(Expeditions.group_for(game.slot, reserve) == id and find_action(roster_section(game, "Dawn Scouts"), reserve) != null
		and find_action(roster_section(game, "Unassigned Adventurers"), reserve) == null, "Reassignment refreshes the grouping while the assignment remains keyed by ID")
	var plan := Expeditions.plan(game.slot)
	check(plan[Expeditions.MAIN].name == "Golden Guard" and plan[id].name == "Dawn Scouts" and plan[id].members == [scout, reserve],
		"Renamed parties flow into the raid plan without losing members")
	game.load_village(game.GATE)
	game.interact()
	panel_button(game.ui.footer, "Manage expedition").pressed.emit()
	var labels: Array = game.ui.stack.find_children("*", "Label", true, false).map(func(label): return label.text)
	check(labels.has("Expedition party 2/4 · Expedition members 7/20") and labels.has("Leader: Aldren"),
		"Gate overview counts deployed parties and members, including the named player")
	check(find_action(game.ui.rows, "Rename Golden Guard") == null and find_action(game.ui.rows, "Rename Dawn Scouts") == null
		and panel_button(game.ui.rows, "Golden Guard") != null, "Gate management opens party details without offering rename")
	game.ui.party_name_dialog(Expeditions.MAIN)
	check(game.ui.confirmation == null, "Gate management cannot open the rename dialog")
	panel_button(game.ui.footer, "Review departure").pressed.emit()
	labels = game.ui.rows.find_children("*", "Label", true, false).map(func(label): return label.text)
	var portraits: Array = game.ui.rows.find_children("*", "TextureRect", true, false).filter(
		func(sprite): return not sprite.accessibility_name.is_empty() and sprite.texture != null)
	check(game.ui.heading_text == "Confirm expedition" and labels.has("Golden Guard") and labels.has("Dawn Scouts")
		and labels.has("Leader: Aldren") and labels.has("Leader: " + scout) and not labels.has("Reserve Watch")
		and portraits.size() == 7 and panel_button(game.ui.rows, "Golden Guard") == null,
		"Departure shows read-only cards with sprites and named leaders for deployed parties only")
	var departure_close: Button = game.ui.panel.find_child("HeaderClose", true, false)
	check(departure_close != null, "Departure review has a header close button")
	if departure_close != null:
		departure_close.pressed.emit()
	check(game.ui.heading_text == "Expedition Management", "Closing departure review returns to the screen that opened it")
	panel_button(game.ui.footer, "Review departure").pressed.emit()
	panel_button(game.ui.footer, "Depart for dungeon").pressed.emit()
	check(game.combat.groups[id].name == "Dawn Scouts" and game.combat.party[reserve].group == id and game.slot.raid.groups.main.name == "Golden Guard",
		"Companion AI receives the renamed groups and existing stable identifiers")
	game.combat.discover_boss(game.combat.groups[id], game.pos)
	check(game.message.contains("Dawn Scouts"), "Boss discovery notification uses the renamed party")

func test_merchant_sales() -> void:
	var slot := Rules.new_slot(1, "Warrior", 1800)
	var rng := RandomNumberGenerator.new()
	slot.gear = [MarketRules.roll_gear(rng, 2, 3, "Warrior", "rare"),
		MarketRules.roll_gear(rng, 1, 0, "Guardian", "reserve")]
	slot.contracts = [{"id": "Cora", "class": "Guardian", "hp": 160.0, "down": 0.0,
		"equipped": {slot.gear[1].slot: "reserve"}}]
	slot.items.merge({"Goblin Ear": 60, "Wolf Fang": 7, "Slime Gel": 22, "Unknown Key": 1})
	check(MarketRules.sellable(slot, 4).keys() == ["gear:rare"], "Guild excludes reserve gear")
	check(MarketRules.sellable(slot, 2).keys() == ["item:Slime Gel"] and not MarketRules.sellable(slot, 1).has("item:Unknown Key"), "Merchant categories and unknown protection")
	var original: Dictionary = slot.gear[0].duplicate()
	var before := slot.duplicate(true)
	check(not MarketRules.sell(slot, 4, {"gear:rare": 1}, 1, false) and slot == before, "Rare gear requires additional confirmation")
	check(not MarketRules.sell(slot, 1, {"item:Goblin Ear": 61}, 1, true) and slot == before, "Oversized stack cannot charge or remove items")
	check(MarketRules.sell(slot, 4, {"gear:rare": 1}, 1, true) and slot.achievement_stats.equipment_sales == 1, "Guild purchases a unique item once")
	check(not MarketRules.buyback(slot, 1, "0:0", 1) and not MarketRules.buyback(slot, 4, "0:0", 2), "Same merchant and restock window required")
	check(MarketRules.buyback(slot, 4, "0:0", 1) and slot.gear.back().id == original.id and slot.gear.back().bonus == original.bonus, "Recover original equipment instance and stats")
	slot.revision += 1
	check(MarketRules.sell(slot, 4, {"gear:rare": 1}, 1, true) and slot.achievement_stats.equipment_sales == 1, "Gear buyback cannot farm achievement units")
	slot.revision += 1
	check(MarketRules.sell(slot, 1, {"item:Goblin Ear": 50, "item:Wolf Fang": 7}, 1, true) and slot.achievement_stats.sales == 3
		and slot.achievement_stats.trophy_sales == 57, "Bulk sale counts one transaction and counts each trophy")
	check(MarketRules.buyback(slot, 1, "2:0", 1), "Restore the trophy stack")
	slot.revision += 1
	check(MarketRules.sell(slot, 1, {"item:Goblin Ear": 60}, 1, true) and slot.achievement_stats.trophy_sales == 67, "Only newly sold units count after buyback")

func test_reward_claims() -> void:
	var slot := Rules.new_slot(2, "Warrior", 1000)
	var store := Saves.new(folder.path_join("reward"))
	var revised := {"boss_hunter_1": [200, 0], "boss_hunter_2": [1300, 0], "boss_hunter_3": [2500, 5],
		"floor_explorer_3": [1000, 0], "swift_descent": [700, 0], "lightning_conquest": [1200, 0]}
	for id in revised:
		check(Achievements.REWARDS[id] == revised[id], "Exact revised reward: " + id)
	for entry in Achievements.ENTRIES:
		var reward: Array = Achievements.REWARDS[entry[0]]
		check(reward.size() == 2 or Items.DEFINITIONS.has(reward[2]), "Reward contents use existing item IDs")
	check(not AchievementRules.claim(slot, "boss_hunter_3"), "Locked reward is not payable")
	slot.achievements = ["boss_hunter_3", "safe_return_1", "wealthy_adventurer"]
	var before: int = slot.bronze
	check(AchievementRules.claim(slot, "boss_hunter_3") and store.write(slot), "Pay earned currency and AP in a single snapshot")
	slot = store.read(2)
	check(slot.bronze == before + 2500 and slot.points == 5 and not AchievementRules.claim(slot, "boss_hunter_3"), "Reload prevents duplicate reward and retains bonus points")
	check(AchievementRules.claim(slot, "safe_return_1") and slot.items[Items.RETURN] == 2, "Consumable reward uses existing inventory")
	slot.items[Items.SUPERIOR] = 9223372036854775807
	check(not AchievementRules.claim(slot, "wealthy_adventurer") and not AchievementRules.claimed(slot, "wealthy_adventurer"), "Unaccepted items leave reward unclaimed")

func test_expedition_scene(game) -> void:
	var original: Dictionary = game.slot.duplicate(true)
	var fixture := Rules.new_slot(game.slot.slot, "Warrior", game.time())
	fixture.revision = game.slot.revision
	fixture.level = 12
	for id in Art.COMPANIONS.keys() + Expeditions.REINFORCEMENTS.keys():
		fixture.contracts.append({"id": id, "class": "Warrior", "down": 0.0, "hp": Rules.max_hp(fixture)})
	Expeditions.normalize(fixture)
	for index in 3:
		fixture.revision += 1
		Expeditions.create(fixture, "Group %d" % index)
		var id: String = fixture.party_assignments.keys().back()
		for offset in 5:
			Expeditions.assign(fixture, fixture.contracts[4 + index * 5 + offset].id, id)
		Expeditions.deploy(fixture, id)
	check(game.commit(fixture, false), "Persist expedition fixture")
	game.load_village(game.GATE)
	game.raid_entry()
	check(game.combat.party.size() == 19 and game.combat.groups.size() == 3, "Nineteen spawned allies plus player with five reserves")
	for difficulty in range(5):
		for size in [1, 5, 10, 15, 20]:
			game.slot.raid.difficulty = difficulty
			game.slot.raid.party_size = size
			for floor_index in range(5):
				game.slot.raid.floor = floor_index
				game.prepare_floor()
				var factor := Expeditions.factors(size)
				var boss: Dictionary = game.enemies.front()
				check(is_equal_approx(boss.base_hp, float(game.content.levels[floor_index][3]) * pow(2, difficulty) * factor.w), "Boss HP formula per difficulty, floor and size")
				var populations: Vector2i = Maze.REGULAR_RANGE[floor_index]
				var count: int = game.enemies.filter(func(enemy): return enemy.role in ["regular", "ambush"]).size()
				check(count >= roundi(populations.x * factor.x) and count <= roundi(populations.y * factor.x), "Scaled population per floor without duplicate multiplier")
				var mob: Dictionary = game.enemies.filter(func(enemy): return enemy.role == "regular").front()
				var solo: Array = game.content.enemies[mob.species]
				check(is_equal_approx(mob.base_hp, solo[0] * pow(2, difficulty) * factor.y)
					and is_equal_approx(mob.attack, solo[1] * pow(2, difficulty) * factor.z), "Regular monster HP and damage scale once")
				var minions: Vector2i = Maze.MINION_RANGE[floor_index]
				count = game.enemies.filter(func(enemy): return enemy.role == "minion").size()
				check(count >= roundi(minions.x * factor.x) and count <= roundi(minions.y * factor.x), "Enlarged chamber accommodates scaled minion count")
	game.slot.raid.floor = 0
	game.slot.raid.difficulty = 0
	game.slot.raid.party_size = 20
	game.prepare_floor()
	var boss: Dictionary = game.enemies.front()
	game.enemies = [boss]
	var group: Dictionary = game.combat.groups.values().front()
	var id: String = group.leader
	var leader_origin: Vector2 = game.combat.party[id].pos
	for frame in 180:
		game._physics_process(0.05)
	check(game.combat.party[id].pos.distance_to(leader_origin) > 100.0 and game.revealed.size() > 50,
		"Independent group travels real routes and uncovers shared fog")
	var destinations: Array = game.combat.groups.values().map(func(entry): return entry.room).filter(func(room): return room != Vector2i(-1, -1))
	var distinct := {}
	for room in destinations:
		distinct[room] = true
	check(destinations.size() == distinct.size(), "Independent groups reserve different unexplored rooms")
	var staging: Array[Vector2i] = game.maze.staging_tiles()
	var approach := Maze.center_at(staging.front())
	group.ready = 0.0
	game.combat.party[id].pos = approach
	game.combat.boss_engaged = false
	var normal: Dictionary = game.combat.spawn(approach, false)
	game.combat.refresh_active_enemies()
	check(normal in game.combat.active_enemies and boss not in game.combat.active_enemies, "Distant scout activates local threats while boss remains dormant")
	var rightmost: Vector2 = game.pos
	for ally in game.combat.party.values():
		if ally.pos.x > rightmost.x:
			rightmost = ally.pos
	normal.pos = rightmost + Vector2.RIGHT * game.combat.ACTIVE_RADIUS
	game.combat.refresh_active_enemies()
	check(normal.active, "Threat on the far edge of the party activation radius is active")
	normal.pos.x += 1.0
	game.combat.refresh_active_enemies()
	check(not normal.active, "Threat beyond the entire party activation radius deactivates")
	normal.pos = approach
	game.combat.remove_enemy(normal)
	game.combat.update_groups()
	check(group.mode == "Hold" and game.slot.raid.boss_discovered == 0 and game.slot.achievement_stats.ai_discoveries == 1, "Scout finds boss and holds outside arena")
	game.combat.discover_boss(group, approach)
	game.combat.hit_enemy(boss, 99999.0, id)
	check(boss.ratio == 1.0 and game.slot.achievement_stats.ai_discoveries == 1, "AI cannot engage boss before player or duplicate discovery")
	game.combat.command_groups("", "Rally")
	check(game.combat.groups.values().all(func(entry): return entry.mode == "Rally"), "Rally applies to each independent party")
	game.pos = boss.pos + Vector2(20, 0)
	game.combat.hit_enemy(boss, 1.0)
	game.combat.hit_enemy(boss, 99999.0, id)
	check(game.slot.raid.cleared and game.slot.achievement_stats.joint_bosses == 1, "Player initiates and an actually participating scout adds joint boss credit")
	game.change_floor()
	check(game.slot.raid.floor == 1 and game.slot.raid.party_size == 20 and game.combat.party.size() == 19, "Groups descend together and size remains locked")
	game.finish_raid("Defeat")
	original.revision = game.slot.revision
	game.commit(original, false)
	game.load_village(game.GATE)
	await process_frame


func test_sale_ui(game) -> void:
	var saved: Dictionary = game.slot.duplicate(true)
	var fixture := Rules.new_slot(game.slot.slot, "Warrior", game.time())
	fixture.revision = game.slot.revision
	fixture.items["Goblin Ear"] = 23
	fixture.items["Wolf Fang"] = 4
	fixture.items["Slime Gel"] = 7
	check(game.commit(fixture, false), "Persist merchant scene fixture")
	game.world = "Interior"
	game.building = 1
	game.ui.sell()
	game.ui.set_sale_bulk(true)
	game.ui.select_all_sale()
	check(game.ui.sale_selection.has("item:Goblin Ear") and not game.ui.sale_selection.has("item:Slime Gel"), "Bulk selection follows current merchant categories")
	await process_frame
	panel_button(game.ui.footer, "Review sale").pressed.emit()
	await process_frame
	var rare := panel_button(game.ui.footer, "Review rare items")
	check(rare != null, "Epic item triggers extra confirmation")
	rare.pressed.emit()
	var confirmation := panel_button(game.ui.confirmation, "Confirm sale")
	var before: int = game.slot.bronze
	var quote: Dictionary = MarketRules.sale_quote(game.slot, 1, game.ui.sale_selection)
	confirmation.pressed.emit()
	confirmation.pressed.emit()
	check(game.slot.bronze == before + quote.total and game.slot.achievement_stats.sales == 1 and game.slot.achievement_stats.trophy_sales == 27,
		"Confirmed bulk flow commits payout, quantities and achievement progress once")
	check(game.saves.read(game.slot.slot).items.get("Slime Gel") == 7 and not game.slot.items.has("Goblin Ear"), "Committed sale preserves ineligible stock")
	saved.revision = game.slot.revision
	game.commit(saved, false)
	game.load_village(game.GATE)


func test_animation_scene(game) -> void:
	var original: Dictionary = game.slot.duplicate(true)
	var profile := Rules.new_slot(game.slot.slot, "Warrior", game.time())
	profile.revision = game.slot.revision
	profile.level = 6
	profile.contracts = [{"id": "Alden", "class": "Warrior", "hp": 115.0, "down": 0.0}]
	profile.items.merge({Items.SUPERIOR: 2, "Small Healing Potion": 6}, true)
	check(game.commit(profile, false), "Save combat animation fixture")
	game.load_village(game.GATE)
	game.raid_entry()
	game.update_fog()
	var hit_at: Vector2 = game.pos + Vector2(32, 0)
	var skill_effects: Array = []
	for job in Art.CLASSES:
		game.enemies.clear()
		game.slot["class"] = job
		var enemy: Dictionary = game.combat.spawn(hit_at, false, true)
		enemy.base_hp = 2000.0
		enemy.defense = 0.0
		for index in [1, 2]:
			var old := float(enemy.ratio)
			game.combat.player.ready[index] = 0.0
			game.slot.hp = 70.0
			game.slot.contracts[0].hp = 85.0
			game.combat.party["Alden"].pos = game.pos + Vector2(16, 0)
			game.view.effects.clear()
			var name_text: String = game.content.classes[job][index - 1]
			if name_text == "Frost Nova":
				continue # Targeted projectile and timing receive their own checks.
			check(game.combat.execute("", game.combat.player, job, game.pos, index), "Invoke " + name_text)
			check(game.view.effects.entries.any(func(event): return event.kind == name_text and event.t == game.active_time),
				name_text + " emits a matching visual at the authoritative event time")
			check(game.combat.player.ready[index] == game.active_time + game.combat.SKILL_DELAYS[job][index - 1],
				name_text + " preserves exact cooldown")
			if name_text in ["Heal", "Holy Sanctuary", "Iron Defense", "Taunt", "Shadow Step"]:
				check(enemy.ratio == old, name_text + " does not add damage")
			else:
				check(enemy.ratio < old and game.view.effects.entries.any(func(event): return event.kind in ["Damage", "Critical"]),
					name_text + " records immediate damage exactly through the combat path")
			skill_effects.append(name_text)
			game.pos = hit_at - Vector2(32, 0)
	check(skill_effects.size() == 11, "Eleven unchanged class skills retain their immediate resolution")
	game.slot.hp = 70
	game.combat.player.potion = 0.0
	check(game.combat.potion("", game.combat.player, "Small Healing Potion") and game.combat.player.recovery.effect == "small",
		"Small potion effect tracks successful consumption")
	game.combat.player.potion = 0.0
	game.slot.hp = 70
	var now: float = game.active_time
	check(game.combat.potion("", game.combat.player, Items.SUPERIOR) and game.combat.player.immune_until == now + 10.0
		and game.combat.player.recovery.effect == "superior", "Superior potion retains ten-second immunity")
	game.view.effects.clear()
	var caps: int = game.view.effects.MAX_EFFECTS
	for index in caps + 10:
		game.view.push_fx("Damage", game.pos, game.pos, 0.0, str(index))
	check(game.view.effects.entries.size() == caps, "Visual feedback remains bounded under stress")
	game.prepare_floor()
	check(game.view.effects.entries.is_empty() and game.view.fallen.is_empty(), "Floor transition clears transient visuals")
	game.finish_raid("Defeat")
	original.revision = game.slot.revision
	game.commit(original, false)
	game.load_village(game.GATE)
	await process_frame

func combat_finger(index: int, at: Vector2, pressed: bool) -> void:
	var send := InputEventScreenTouch.new()
	send.index = index
	send.position = at
	send.pressed = pressed
	root.push_input(send, true)

func test_combat_controls_and_frost(game) -> void:
	game.set_physics_process(false)
	var original: Dictionary = game.slot.duplicate(true)
	var profile := Rules.new_slot(game.slot.slot, "Mage", game.time())
	profile.revision = original.revision
	profile.contracts = [
		{"id": "Iris", "class": "Mage", "hp": 160.0, "down": 0.0},
		{"id": "Jory", "class": "Mage", "hp": 160.0, "down": 0.0}
	]
	Expeditions.normalize(profile)
	Expeditions.create(profile, "Scouts")
	var group_id: String = profile.party_assignments.keys().back()
	Expeditions.assign(profile, "Jory", group_id)
	Expeditions.deploy(profile, group_id)
	check(game.commit(profile, false), "Create Mage and expedition through existing save model")
	game.load_village(game.GATE)
	game.raid_entry()
	game.active_time = 5.0
	game.enemies.clear()
	game.combat.active_enemies.clear()
	game.ui.refresh()
	await process_frame
	for safe in [Rect2(0, 0, 960, 540), Rect2(0, 0, 1280, 540), Rect2(34, 14, 868, 513), Rect2(70, 22, 773, 480)]:
		game.ui.layout_combat(safe)
		await process_frame
		var bar: Rect2 = game.ui.hotbar.get_rect().grow(6)
		var joy := Rect2(game.ui.joy_center - Vector2.ONE * game.ui.joy_radius, Vector2.ONE * game.ui.joy_radius * 2.0)
		check(safe.encloses(bar) and safe.encloses(joy) and not bar.intersects(joy), "Quick slots and joystick fit safe area " + str(safe))
		var keys: Array = game.ui.COMBAT_LAYOUT.keys()
		for index in keys.size():
			var key: String = keys[index]
			var action_rect: Rect2 = game.ui.buttons[key].get_rect()
			check(safe.encloses(action_rect) and not action_rect.intersects(bar), key + " clears the quick bar")
			for previous in keys.slice(0, index):
				check(not action_rect.intersects(game.ui.buttons[previous].get_rect()), key + " clears " + previous)
	game.ui.layout_hud()
	await process_frame
	var signatures := {}
	for job in Art.CLASSES:
		game.ui.refresh_combat(job)
		for index in [1, 2]:
			var action: Button = game.ui.buttons["Skill %d" % index]
			check(action.caption == game.content.classes[job][index - 1] and action.glyph != null, "HUD shows correct skill for " + job)
			signatures[action.glyph.region] = true
	check(signatures.size() == 12, "Twelve skill icons are distinct")
	game.ui.refresh()
	check(game.ui.buttons["Skill 2"].state == "No target", "Targeted spell reports no target")
	var attack: Button = game.ui.buttons["Attack"]
	var center := attack.get_rect().get_center()
	var corner := attack.position + Vector2(2, 2)
	var moving: Vector2 = game.ui.joy_center + Vector2(46, 0)
	combat_finger(4, corner, true)
	combat_finger(4, corner, false)
	check(game.combat.player.ready[0] == 0.0 and not attack.contains_point(corner), "Circular button rejects corners")
	combat_finger(4, moving, true)
	combat_finger(5, center, true)
	check(game.ui.touch == 4 and game.direction.x > 0.97 and attack.finger_down
		and is_equal_approx(game.combat.player.ready[0], game.active_time + 0.48), "One finger moves while another attacks")
	var drag := InputEventScreenDrag.new()
	var slot: Button = game.ui.quick_buttons[0]
	drag.position = slot.get_global_rect().get_center()
	drag.index = 5
	root.push_input(drag, true)
	var potions: int = game.slot.items["Small Healing Potion"]
	game.slot.hp = 60
	combat_finger(5, drag.position, false)
	check(game.slot.items["Small Healing Potion"] == potions and game.direction.x > 0.97
		and not attack.finger_down, "Dragging from attack to a consumable never uses the item")
	game.ui.refresh()
	combat_finger(6, drag.position, true)
	combat_finger(4, moving, false)
	combat_finger(6, drag.position, false)
	check(game.slot.items["Small Healing Potion"] == potions - 1 and slot.slot_marked and game.direction == Vector2.ZERO,
		"Releasing the joystick leaves a pending consumable tap intact")
	game.combat.stamina = 14.0
	game.ui.refresh()
	check(game.ui.buttons["Dodge"].state == "Low stamina", "Dodge signals low stamina")
	var dodge_at: Vector2 = game.ui.buttons["Dodge"].get_rect().get_center()
	combat_finger(6, dodge_at, true)
	combat_finger(6, dodge_at, false)
	check(game.combat.stamina == 14.0, "Unavailable dodge spends zero stamina")
	game.combat.stamina = 100.0
	combat_finger(6, dodge_at, true)
	combat_finger(6, dodge_at, false)
	game.ui.refresh()
	check(game.combat.stamina == 85.0 and game.ui.buttons["Dodge"].active_effect
		and is_equal_approx(game.ui.buttons["Dodge"].remaining, 1.0), "Dodge shows real cost, active window and numeric cooldown")

	for y in range(16, 33):
		for x in range(16, 33):
			game.maze.open[Vector2i(x, y)] = true
			game.revealed[Vector2i(x, y)] = true
	game.pos = Maze.center_at(Vector2i(24, 24))
	game.camera.position = game.pos
	game.combat.player.ready = [0.0, 0.0, 0.0]
	var at: Vector2 = game.pos
	var launch_time: float = game.active_time
	var enemy: Dictionary = frost_fixture_enemy(game, at + Vector2(122, 0))
	var splash: Dictionary = frost_fixture_enemy(game, at + Vector2(143, 73))
	var far: Dictionary = frost_fixture_enemy(game, at + Vector2(146, 92))
	check(game.combat.execute("", game.combat.player, "Mage", at, 2), "Mage launches Frost Nova at a visible distant target")
	check(game.combat.frost_projectiles.size() == 1 and enemy.ratio == 1.0 and enemy.slow == 0.0
		and game.combat.player.ready[2] == launch_time + 10.0, "Wind-up queues one projectile and starts a 10-second cooldown without early damage")
	game.ui.refresh_combat("Mage")
	var nova: Button = game.ui.buttons["Skill 2"]
	check(nova.caption == "Frost Nova" and nova.remaining == 10.0 and nova.portion == 1.0 and nova.active_effect, "HUD reads Frost Nova cooldown from combat state")
	var missile: Dictionary = game.combat.frost_projectiles.front()
	var raw: float = missile.raw
	var origin: Vector2 = missile.at
	game.active_time += 0.06
	game.combat.tick_frost_projectiles(0.06)
	check(missile.at == origin and enemy.ratio == 1.0, "The crystal forms before release")
	game.active_time += 0.08
	game.combat.tick_frost_projectiles(0.08)
	check(missile.at.distance_to(origin) > 15 and enemy.ratio == 1.0, "Crystal travels without applying damage before impact")
	enemy.pos += Vector2(18, 0)
	var close_to_caster: Dictionary = frost_fixture_enemy(game, at + Vector2(-22, 0))
	game.active_time += 0.30
	game.combat.tick_frost_projectiles(0.30)
	var expected: float = 1.0 - roundf(raw) / enemy.base_hp
	check(game.combat.frost_projectiles.is_empty() and is_equal_approx(enemy.ratio, expected) and is_equal_approx(splash.ratio, expected)
		and close_to_caster.ratio == 1.0 and far.ratio == 1.0, "Frost Nova follows a moving target and damages only the 85-unit impact area")
	check(is_equal_approx(enemy.slow - game.active_time, 3.0) and splash.slow == enemy.slow and close_to_caster.slow == 0.0,
		"Only affected enemies receive a three-second slow from impact")
	check(game.view.effects.entries.any(func(fx): return fx.kind == "Frost Nova" and fx.at == enemy.pos and fx.r == 85.0),
		"Impact visual uses the actual target position and damage radius")
	var after_damage: float = enemy.ratio
	game.active_time = enemy.slow - 0.01
	enemy.next_target = game.active_time + 2.0
	enemy.movement = Vector2.RIGHT
	var before: Vector2 = enemy.pos
	game.combat.enemy_tick(enemy, 0.10)
	check(is_equal_approx(enemy.pos.x - before.x, 3.4), "Frost keeps existing slowed movement speed")
	game.active_time = enemy.slow
	before = enemy.pos
	game.combat.enemy_tick(enemy, 0.10)
	check(is_equal_approx(enemy.pos.x - before.x, 6.3) and enemy.ratio == after_damage, "Slow expires at the three-second boundary without damage-over-time")
	game.ui.refresh_combat("Mage")
	check(is_equal_approx(nova.remaining, nova.portion * 10.0) and ceili(nova.remaining) == 7 and not nova.active_effect,
		"Number, radial cooldown and activity state stay synchronized")

	game.enemies.clear()
	game.combat.active_enemies.clear()
	var remote: Dictionary = frost_fixture_enemy(game, at + Vector2(184, 0))
	for id in ["Iris", "Jory"]:
		var ally: Dictionary = game.combat.party[id]
		ally.pos = at
		ally.ready = [game.active_time + 1.0, game.active_time + 1.0, 0.0]
		var original_count: int = game.combat.frost_projectiles.size()
		game.combat.ally_tick(game.combat.contract(game.slot, id), 0.0)
		check(game.combat.frost_projectiles.size() == original_count + 1 and game.combat.frost_projectiles.back().source == id
			and game.combat.frost_projectiles.back().target == remote, id + " uses its 193-unit Frost Nova cast range as a Mage companion")
	check(game.combat.party["Iris"].group == Expeditions.MAIN and game.combat.party["Jory"].group == group_id,
		"Companion coverage includes main and independent parties")
	game.prepare_floor()
	check(game.combat.frost_projectiles.is_empty(), "Floor transition discards old projectiles")
	game.finish_raid("Defeat")
	original.revision = game.slot.revision
	game.commit(original, false)
	game.load_village(game.GATE)
	game.set_physics_process(true)
	await process_frame

func frost_fixture_enemy(game, at: Vector2) -> Dictionary:
	var enemy: Dictionary = game.combat.spawn(at, false, true)
	enemy.base_hp = 2000.0
	enemy.defense = 0.0
	return enemy
