class_name Market
extends RefCounted

const AchievementRules = preload("res://scripts/achievement_rules.gd")
const Equipment = preload("res://scripts/equipment.gd")
const Economy = preload("res://scripts/economy.gd")

const RARITY_WEIGHTS := [50.0, 27.0, 15.0, 6.0, 1.8, 0.2]
const GEAR_SLOTS := ["Weapon", "Shield", "Helmet", "Armor", "Gloves", "Boots", "Ring", "Necklace"]
const SUPPLY_STOCK := 20
const UPGRADE_MATERIAL := "Slime Gel"

static func window(time: int) -> int:
	@warning_ignore("integer_division")
	return time / GameRules.WINDOW

static func stock(slot: Dictionary, content: Dictionary, time: int) -> Dictionary:
	var epoch := window(GameRules.now(slot, time))
	if slot.merchant.get("window", -1) == epoch:
		return slot.merchant
	var rng := RandomNumberGenerator.new()
	rng.seed = slot.seed ^ (epoch * 7019)
	var offers: Array = []
	var jobs: Array = content.classes.keys()
	for index in range(12):
		var required := 1
		while rng.randf() < 0.42:
			required += 1
		var rarity := rng.rand_weighted(PackedFloat32Array(RARITY_WEIGHTS))
		var job: String = jobs[rng.randi_range(0, jobs.size() - 1)]
		offers.append({"bought": false, "gear": roll_gear(rng, required, rarity, job, "%d-%d" % [epoch, index])})
	slot.merchant = {"window": epoch, "offers": offers, "supplies": {}}
	return slot.merchant

@warning_ignore("integer_division")
static func roll_gear(rng: RandomNumberGenerator, required: int, rarity: int, job: String, id: String) -> Dictionary:
	var pool := GameRules.ATTRIBUTES.duplicate()
	var modifiers := {}
	for index in rarity:
		var pick := rng.randi_range(0, pool.size() - 1)
		modifiers[pool.pop_at(pick)] = rng.randi_range(1, 1 + rarity / 2)
	return {"id": id, "modifiers": modifiers, "rarity": rarity, "class": job,
		"slot": GEAR_SLOTS[rng.randi_range(0, GEAR_SLOTS.size() - 1)], "required": required,
		"upgrade": 0,
		"bonus": 0, "enchant": 0}

static func supply_stock(merchant: Dictionary, name: String) -> int:
	return maxi(0, SUPPLY_STOCK - merchant.get("supplies", {}).get(name, 0))

static func max_supply(slot: Dictionary, merchant: Dictionary, content: Dictionary, name: String) -> int:
	if not content.items.has(name):
		return 0
	var unit: int = content.items[name]
	var receivable := MAX_MONEY - int(slot.items.get(name, 0))
	var limit := mini(supply_stock(merchant, name), receivable)
	@warning_ignore("integer_division")
	return mini(limit, slot.bronze / unit) if unit > 0 else (limit if unit == 0 else 0)

static func buy_supply(slot: Dictionary, content: Dictionary, name: String, quantity: int = 1) -> bool:
	if quantity <= 0 or quantity > max_supply(slot, slot.merchant, content, name):
		return false
	if not GameRules.spend(slot, content.items[name] * quantity):
		return false
	GameRules.add(slot.items, name, quantity)
	GameRules.add(slot.merchant.supplies, name, quantity)
	AchievementRules.add(slot, "purchases")
	return true

static func buy_gear(slot: Dictionary, index: int) -> bool:
	var offers: Array = slot.merchant.get("offers", [])
	if not slot.raid.is_empty() or index < 0 or index >= offers.size():
		return false
	var offer: Dictionary = offers[index]
	if offer.bought or not Equipment.can_acquire(slot, offer.gear) or not GameRules.spend(slot, gear_price(offer.gear)):
		return false
	offer.bought = true
	AchievementRules.add(slot, "purchases")
	award_gear(slot, offer.gear.duplicate(true))
	return true

static func gear_price(gear: Dictionary) -> int:
	return Economy.GEAR_PRICES[gear.rarity] + maxi(0, gear.get("bonus", 1) - 1) * 20

static func gear_resale(gear: Dictionary) -> int:
	var base: int = Economy.GEAR_RESALE[gear.rarity]
	return base + maxi(0, gear.get("bonus", 1) - 1) + 2 * gear.get("upgrade", 0) + gear.get("enchant", 0)

static func equip(slot: Dictionary, gear: Dictionary) -> bool:
	if companion_equipped(slot, gear.id) or not slot.raid.is_empty() or gear["class"] != slot["class"] or gear.required > slot.level or not GEAR_SLOTS.has(gear.slot) or not slot.gear.has(gear) or not Equipment.unique_id(slot, gear.id):
		return false
	slot.equipped[gear.slot] = gear.id
	return true

static func award_gear(slot: Dictionary, gear: Dictionary) -> bool:
	if not Equipment.can_acquire(slot, gear):
		slot["_gear_voided"] = slot.get("_gear_voided", 0) + 1
		return false
	slot.gear.append(gear)
	AchievementRules.add(slot, "gear_found")
	return true

static func enchant_bones(gear: Dictionary) -> int:
	return 1 + int(gear.rarity) + floori(gear.upgrade / 3.0)

const SELL_MERCHANTS := [1, 2, 4]
const BLACKSMITH_MATERIALS := [UPGRADE_MATERIAL]
const MAX_MONEY := 9223372036854775807
const Items = preload("res://scripts/consumables.gd")

static func item_merchant(id: String) -> int:
	if id in BLACKSMITH_MATERIALS:
		return 2
	if Economy.MATERIAL_RESALE.has(id) or Items.DEFINITIONS.has(id):
		return 1
	return -1

static func sale_locked(gear: Dictionary) -> bool:
	return gear.get("locked", false) or gear.get("favorite", false) or gear.get("unsellable", false)

static func toggle_sale_lock(gear: Dictionary) -> void:
	if gear.get("unsellable", false):
		return
	var locked := sale_locked(gear)
	gear.erase("locked")
	gear.favorite = not locked

static func protected_gear(slot: Dictionary, gear: Dictionary) -> bool:
	if sale_locked(gear) or gear.id in slot.equipped.values():
		return true
	return companion_equipped(slot, gear.id)

static func companion_equipped(slot: Dictionary, id: String) -> bool:
	return slot.contracts.any(func(entry): return id in entry.get("equipped", {}).values())

static func item_resale(id: String) -> int:
	if not Items.DEFINITIONS.has(id):
		return Economy.material_value(id)
	@warning_ignore("integer_division")
	var value: int = maxi(1, Items.DEFINITIONS[id].price / 5)
	if Items.RECIPES.has(id):
		var recipe: Array = Items.RECIPES[id]
		value = mini(value, recipe[2] + recipe[1] * Economy.material_value(recipe[0]))
	return value

static func sellable(slot: Dictionary, merchant: int) -> Dictionary:
	var catalog := {}
	if merchant == 4:
		var pieces: Array = slot.gear + slot.overflow
		var counts := {}
		for gear in pieces:
			counts[gear.id] = counts.get(gear.id, 0) + 1
		for gear in pieces:
			if counts[gear.id] == 1 and not protected_gear(slot, gear) and GEAR_SLOTS.has(gear.slot):
				catalog["gear:" + gear.id] = {"gear": gear, "quantity": 1, "unit": gear_resale(gear), "rarity": gear.rarity}
	elif merchant in [1, 2]:
		for id in slot.items:
			if slot.items[id] > 0 and item_merchant(id) == merchant and id not in slot.get("protected_items", []):
				catalog["item:" + id] = {"item": id, "quantity": slot.items[id], "unit": item_resale(id),
					"rarity": Items.DEFINITIONS.get(id, {}).get("rarity", 0)}
	return catalog

static func sale_quote(slot: Dictionary, merchant: int, selection: Dictionary) -> Dictionary:
	var catalog := sellable(slot, merchant)
	var total := 0
	var count := 0
	var rare := false
	for key in selection:
		var quantity: int = selection[key]
		if not catalog.has(key) or quantity < 1 or quantity > catalog[key].quantity:
			return {}
		var row: Dictionary = catalog[key]
		@warning_ignore("integer_division")
		if quantity > (MAX_MONEY - slot.bronze - total) / row.unit or quantity > MAX_MONEY - count:
			return {}
		total += quantity * row.unit
		count += quantity
		rare = rare or row.rarity >= 3
	return {"total": total, "count": count, "rare": rare, "catalog": catalog} if count else {}

static func prune_buyback(slot: Dictionary, epoch: int) -> void:
	if slot.get("buyback", {}).get("epoch", -1) != epoch:
		slot.buyback = {"epoch": epoch, "entries": {}}

static func sell(slot: Dictionary, merchant: int, selection: Dictionary, epoch: int, approve_rare: bool) -> bool:
	if not slot.raid.is_empty():
		return false
	var quote := sale_quote(slot, merchant, selection)
	if quote.is_empty() or (quote.rare and not approve_rare):
		return false
	prune_buyback(slot, epoch)
	if not slot.has("restored_trophies"):
		slot.restored_trophies = {}
	var index := 0
	for key in selection:
		var line: Dictionary = quote.catalog[key]
		var quantity: int = selection[key]
		var record := {"merchant": merchant, "price": quantity * line.unit, "quantity": quantity}
		if line.has("gear"):
			var gear: Dictionary = line.gear
			slot.gear.erase(gear)
			slot.overflow.erase(gear)
			if not gear.get("sold_once", false):
				AchievementRules.add(slot, "equipment_sales")
			gear.sold_once = true
			record.gear = gear
		else:
			var id: String = line.item
			GameRules.add(slot.items, id, -quantity)
			if Economy.MATERIAL_RESALE.has(id) and merchant == 1:
				var restored: int = mini(quantity, slot.restored_trophies.get(id, 0))
				GameRules.add(slot.restored_trophies, id, -restored)
				AchievementRules.add(slot, "trophy_sales", quantity - restored)
			record.item = id
		slot.buyback.entries["%d:%d" % [slot.revision, index]] = record
		index += 1
	slot.bronze += quote.total
	AchievementRules.add(slot, "sales")
	return true

static func buyback(slot: Dictionary, merchant: int, id: String, epoch: int) -> bool:
	if not slot.raid.is_empty() or slot.get("buyback", {}).get("epoch", -1) != epoch:
		return false
	var entry: Dictionary = slot.buyback.entries.get(id, {})
	if entry.is_empty() or entry.merchant != merchant or slot.bronze < entry.price:
		return false
	if entry.has("gear"):
		var gear: Dictionary = entry.gear
		if not Equipment.can_acquire(slot, gear):
			return false
		slot.gear.append(gear)
	else:
		if slot.items.get(entry.item, 0) > MAX_MONEY - entry.quantity:
			return false
		GameRules.add(slot.items, entry.item, entry.quantity)
		if merchant == 1 and Economy.MATERIAL_RESALE.has(entry.item):
			GameRules.add(slot.restored_trophies, entry.item, entry.quantity)
	slot.bronze -= entry.price
	slot.buyback.entries.erase(id)
	return true
