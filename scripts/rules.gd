class_name GameRules
extends RefCounted

const Expeditions = preload("res://scripts/expeditions.gd")
const AchievementRules = preload("res://scripts/achievement_rules.gd")
const Economy = preload("res://scripts/economy.gd")
const Items = preload("res://scripts/consumables.gd")

const GRACE := 900.0
const RESET := 600
const WINDOW := 1800
const RESCUE := 20.0
const ATTRIBUTES := preload("res://scripts/advancement.gd").STATS

const QUICK_ITEMS := Items.QUICK_ITEMS
const DEFAULT_HOTBAR := ["Small Healing Potion", "Stamina Potion", "Antidote", "Scroll of Return", "Phoenix Feather", "", "", ""]
const HOTBAR_SIZE := 8

static func hotbar(slot: Dictionary) -> Array:
	var saved: Variant = slot.get("hotbar", DEFAULT_HOTBAR)
	var result := DEFAULT_HOTBAR.duplicate()
	if saved is Array:
		for index in HOTBAR_SIZE:
			if index < saved.size():
				result[index] = saved[index] if QUICK_ITEMS.has(saved[index]) else ""
	return result

static func assign_hotbar(slot: Dictionary, index: int, item: String) -> bool:
	if index < 0 or index >= HOTBAR_SIZE or (not item.is_empty() and
			(not QUICK_ITEMS.has(item) or slot.items.get(item, 0) <= 0)):
		return false
	var slots := hotbar(slot)
	var previous := slots.find(item) if not item.is_empty() else -1
	if previous >= 0:
		slots[previous] = slots[index]
	slots[index] = item
	slot.hotbar = slots
	return true

static func attribute(slot: Dictionary, stat: String) -> int:
	var total: int = slot.attributes.get(stat, 0)
	if slot.get("equipped", {}).is_empty():
		return total
	for piece in slot.gear:
		if slot.equipped.get(piece.slot) == piece.id:
			total += int(piece.get("modifiers", {}).get(stat, 0)) + int(piece.get("advance_bonus", {}).get(stat, 0))
	return total

static func max_stamina(slot: Dictionary) -> float:
	return 100.0

static func load_content() -> Dictionary:
	var content: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/game.json"))
	content.items = Items.prices()
	return content

static func new_slot(slot: int, job: String, now: int) -> Dictionary:
	return {
		"schema": 1, "wearable_version": 1, "revision": 0, "slot": slot, "seed": randi(),
		"class": job, "level": 1, "xp": 0, "points": 0, "attributes": {},
		"bronze": Economy.STARTING_BRONZE, "hp": 160.0, "items": {"Small Healing Potion": 5, "Scroll of Return": 1},
		"hotbar": DEFAULT_HOTBAR.duplicate(), "gear": [], "equipped": {}, "storage": {}, "stored_gear": [], "overflow": [],
		"contracts": [], "quests": [], "achievements": [], "kills": 0, "clears": 0,
		"achievement_stats": {"best_upgrade": 0}, "achievement_dates": {},
		"merchant": {}, "last_seen": now, "available_at": 0, "unlocked": 0, "difficulty": 0,
		"recover_on_stairs": false, "raid": {}, "last_result": {}, "command": "Follow"
	}

static func max_hp(slot: Dictionary) -> float:
	return 160.0 + 5.0 * (slot.level - 1) + 8.0 * attribute(slot, "VIT")

static func now(slot: Dictionary, wall_time: int) -> int:
	return maxi(slot.last_seen, wall_time)

static func money(bronze: int) -> String:
	return "  ".join(money_parts(bronze))

static func money_parts(bronze: int) -> PackedStringArray:
	@warning_ignore("integer_division")
	var values := [bronze / 100, (bronze % 100) / 10, bronze % 10]
	var denominations := ["G", "S", "B"]
	var parts := PackedStringArray()
	for index in 3:
		if values[index] > 0:
			parts.append("%d %s" % [values[index], denominations[index]])
	if parts.is_empty():
		parts.append("0 B")
	return parts

static func spend(slot: Dictionary, amount: int) -> bool:
	if amount < 0 or slot.bronze < amount:
		return false
	slot.bronze -= amount
	return true

static func add(items: Dictionary, id: String, count: int) -> void:
	var total: int = items.get(id, 0) + count
	if total == 0:
		items.erase(id)
	else:
		items[id] = total

static func use(slot: Dictionary, id: String) -> bool:
	if slot.items.get(id, 0) <= 0:
		return false
	add(slot.items, id, -1)
	return true

static func corruption(seconds: float) -> float:
	return 1.0 + 0.05 * maxf(0.0, seconds - GRACE) / 60.0

static func party_factors(size: int) -> Vector2:
	var factors := Expeditions.factors(size)
	return Vector2(factors.y, factors.z)

static func start_raid(slot: Dictionary, time: int, seed_value: int) -> bool:
	if not slot.raid.is_empty() or time < slot.available_at:
		return false
	Expeditions.normalize(slot)
	var groups := Expeditions.plan(slot)
	var deployed := Expeditions.deployed(groups)
	AchievementRules.seed_legacy(slot)
	slot.achievement_stats.deployed_max = maxi(slot.achievement_stats.get("deployed_max", 0), 1 + deployed.size())
	slot.raid = {
		"id": "%d-%d-%d" % [time, slot.revision, seed_value], "seed": seed_value,
		"floor": 0, "elapsed": 0.0, "total": 0.0, "cleared": false,
		"difficulty": slot.difficulty, "party_size": 1 + deployed.size(),
		"starting_companions": groups[Expeditions.MAIN].members.duplicate(),
		"deployed_companions": deployed, "groups": groups, "boss_discovered": -1,
		"coins": 0, "materials": {}, "kills": 0, "bosses": 0, "last_activity": time
	}
	return true

static func rescue(slot: Dictionary, companion: Dictionary) -> bool:
	if companion.get("down", 0.0) <= 0.0 or not use(slot, Items.FEATHER):
		return false
	AchievementRules.add(slot, "rescues")
	companion.hp = max_hp(slot) * Items.DEFINITIONS[Items.FEATHER].heal
	companion.down = 0.0
	return true

static func next_floor(slot: Dictionary) -> bool:
	var raid: Dictionary = slot.raid
	if raid.is_empty() or not raid.cleared or raid.floor >= 4:
		return false
	for companion in slot.contracts:
		if Expeditions.active(slot, companion.id) and companion.down > 0.0:
			return false
	if slot.recover_on_stairs and use(slot, Items.ELIXIR):
		slot.hp = max_hp(slot)
		for entry in slot.contracts:
			if Expeditions.active(slot, entry.id) and entry.down <= 0.0:
				entry.hp = max_hp(slot)
	raid.floor += 1
	raid.total += raid.elapsed
	raid.elapsed = 0.0
	raid.cleared = false
	return true

static func rest(slot: Dictionary) -> void:
	slot.hp = max_hp(slot)
	for companion in slot.contracts:
		if companion.down <= 0.0:
			companion.hp = max_hp(slot)

static func finish(slot: Dictionary, outcome: String, time: int) -> Dictionary:
	var result := slot.duplicate(true)
	var raid: Dictionary = result.raid
	if raid.is_empty():
		return result
	if outcome == "Clear" and (raid.floor != 4 or not raid.cleared):
		return result
	AchievementRules.seed_legacy(result)
	AchievementRules.record_raid(result, raid, outcome)
	var lost_coins := 0
	var lost_materials := {}
	if outcome == "Defeat":
		@warning_ignore("integer_division")
		lost_coins = (raid.coins / 10) * 3 + ((raid.coins % 10) * 3) / 10
		for material in raid.materials:
			var quantity: int = raid.materials[material]
			@warning_ignore("integer_division")
			var lost := (quantity / 10) * 3 + ((quantity % 10) * 3) / 10
			if lost > 0:
				lost_materials[material] = lost
		result.hp = max_hp(result)
	result.bronze += raid.coins - lost_coins
	for material in raid.materials:
		add(result.items, material, raid.materials[material] - lost_materials.get(material, 0))
	var remaining: Array = []
	var terminated: Array = []
	var rescued: Array = []
	for companion in result.contracts:
		if companion.down <= 0.0 or not Expeditions.active(result, companion.id):
			remaining.append(companion)
		elif rescue(result, companion):
			remaining.append(companion)
			rescued.append(companion.id)
		else:
			terminated.append(companion.id)
	result.contracts = remaining
	Expeditions.normalize(result)
	if outcome == "Clear":
		AchievementRules.record_company(result, raid)
		result.unlocked = maxi(result.unlocked, mini(4, raid.difficulty + 1))
		result.clears += 1
		achievement(result, "First Clear")
	result.available_at = time + RESET
	result.last_result = {"id": raid.id, "outcome": outcome, "floor": raid.floor + 1,
		"coins": raid.coins - lost_coins, "lost_coins": lost_coins, "lost_materials": lost_materials,
		"rescued": rescued, "terminated": terminated, "kills": raid.kills, "bosses": raid.bosses,
		"seconds": raid.total + raid.elapsed}
	result.raid = {}
	return result

static func achievement(slot: Dictionary, title: String) -> void:
	if not slot.achievements.has(title):
		slot.achievements.append(title)

static func xp_target(level: int) -> int:
	return 60 + 40 * level + 12 * level * level

static func gain_xp(slot: Dictionary, amount: int) -> void:
	slot.xp += amount
	while true:
		var level: int = slot.level
		var threshold := xp_target(level)
		if slot.xp < threshold:
			return
		slot.xp -= threshold
		slot.level += 1
		slot.points += 5
		if slot.level == 10:
			achievement(slot, "Level 10")

static func allocate(slot: Dictionary, id: String) -> bool:
	if slot.points <= 0 or not ATTRIBUTES.has(id):
		return false
	var previous := max_hp(slot)
	add(slot.attributes, id, 1)
	slot.points -= 1
	if id == "VIT":
		var ratio := max_hp(slot) / previous
		slot.hp *= ratio
		for companion in slot.contracts:
			companion.hp *= ratio
	return true
