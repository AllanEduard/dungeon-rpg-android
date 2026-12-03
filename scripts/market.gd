class_name Market
extends RefCounted

const Achievements = preload("res://scripts/achievements.gd")
const Economy = preload("res://scripts/economy.gd")

const RARITY_WEIGHTS := [50.0, 27.0, 15.0, 6.0, 1.8, 0.2]
const GEAR_SLOTS := ["Weapon", "Shield", "Helmet", "Armor", "Gloves", "Boots", "Ring", "Necklace"]
const GEAR_CAPACITY := 40
const SUPPLY_STOCK := 20
const UPGRADE_MATERIAL := "Slime Gel"
const UPGRADE_ODDS := [100, 95, 90, 85, 75, 65, 55, 45, 30, 20]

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
		var tier := 1
		while rng.randf() < 0.42:
			tier += 1
		var rarity := rng.rand_weighted(PackedFloat32Array(RARITY_WEIGHTS))
		var job: String = jobs[rng.randi_range(0, jobs.size() - 1)]
		offers.append({"bought": false, "gear": roll_gear(rng, tier, rarity, job, "%d-%d" % [epoch, index])})
	slot.merchant = {"window": epoch, "offers": offers, "supplies": {}}
	return slot.merchant

static func roll_gear(rng: RandomNumberGenerator, tier: int, rarity: int, job: String, id: String) -> Dictionary:
	var pool := GameRules.ATTRIBUTES.duplicate()
	var modifiers := {}
	for index in rarity:
		var pick := rng.randi_range(0, pool.size() - 1)
		modifiers[pool.pop_at(pick)] = rng.randi_range(1, 1 + mini(tier, 5) / 3 + rarity / 2)
	return {"id": id, "modifiers": modifiers, "tier": tier, "rarity": rarity, "class": job,
		"slot": GEAR_SLOTS[rng.randi_range(0, GEAR_SLOTS.size() - 1)], "required": tier,
		"upgrade": 0,
		"bonus": 0, "enchant": 0}

static func supply_stock(merchant: Dictionary, name: String) -> int:
	return maxi(0, SUPPLY_STOCK - merchant.get("supplies", {}).get(name, 0))

static func max_supply(slot: Dictionary, merchant: Dictionary, content: Dictionary, name: String) -> int:
	var unit: int = content.items.get(name, 0)
	if unit <= 0:
		return 0
	@warning_ignore("integer_division")
	return mini(supply_stock(merchant, name), slot.bronze / unit)

static func buy_supply(slot: Dictionary, content: Dictionary, name: String, quantity: int = 1) -> bool:
	if quantity <= 0 or quantity > max_supply(slot, slot.merchant, content, name):
		return false
	if not GameRules.spend(slot, content.items[name] * quantity):
		return false
	GameRules.add(slot.items, name, quantity)
	GameRules.add(slot.merchant.supplies, name, quantity)
	Achievements.add(slot, "purchases")
	return true

static func buy_gear(slot: Dictionary, index: int) -> bool:
	if index < 0 or index >= slot.merchant.offers.size() or slot.gear.size() >= GEAR_CAPACITY:
		return false
	var offer: Dictionary = slot.merchant.offers[index]
	if offer.bought or not GameRules.spend(slot, gear_price(offer.gear)):
		return false
	offer.bought = true
	Achievements.add(slot, "purchases")
	award_gear(slot, offer.gear.duplicate(true))
	return true

static func gear_price(gear: Dictionary) -> int:
	return Economy.gear_price(gear.tier, gear.rarity) + maxi(0, gear.get("bonus", 1) - 1) * (12 + gear.tier * 8)

static func gear_resale(gear: Dictionary) -> int:
	var base := Economy.gear_resale(gear.tier, gear.rarity)
	return base + maxi(0, gear.get("bonus", 1) - 1) + 2 * gear.get("upgrade", 0) + gear.get("enchant", 0)

static func gear_name(gear: Dictionary, content: Dictionary) -> String:
	return "%s %s %s T%d +%d (Lv%d)" % [content.rarities[gear.rarity],
		gear["class"], gear.slot, gear.tier, gear.upgrade, gear.required]

static func equip(slot: Dictionary, gear: Dictionary) -> bool:
	if companion_equipped(slot, gear.id) or not slot.raid.is_empty() or gear["class"] != slot["class"] or gear.required > slot.level or not GEAR_SLOTS.has(gear.slot) or not slot.gear.has(gear):
		return false
	slot.equipped[gear.slot] = gear.id
	return true

static func award_gear(slot: Dictionary, gear: Dictionary) -> void:
	Achievements.add(slot, "gear_found")
	if slot.gear.size() >= GEAR_CAPACITY:
		slot.overflow.append(gear)
	else:
		slot.gear.append(gear)

static func upgrade_quote(gear: Dictionary) -> Dictionary:
	var level: int = gear.get("upgrade", -1)
	var tier: int = gear.get("tier", 0)
	var rarity: int = gear.get("rarity", -1)
	if level < 0 or level >= UPGRADE_ODDS.size() or tier < 1 or tier > 1_000_000_000_000 or rarity < 0 or rarity >= RARITY_WEIGHTS.size():
		return {}
	var scale := 100 + Economy.UPGRADE_TIER_PREMIUM * (tier - 1) + Economy.UPGRADE_RARITY_PREMIUM * rarity
	@warning_ignore("integer_division")
	var bronze := ((Economy.UPGRADE_BASE + Economy.UPGRADE_STEP * level) * scale + 99) / 100
	@warning_ignore("integer_division")
	var gels := tier + (tier - 1) / 2 + rarity * 2 + maxi(0, rarity - 2) + level / 3
	return {"from": level, "tier": tier, "rarity": rarity, "bronze": bronze,
		"material": UPGRADE_MATERIAL, "quantity": gels, "chance": UPGRADE_ODDS[level]}

static func upgrade_problem(slot: Dictionary, quote: Dictionary) -> String:
	if quote.is_empty():
		return "Upgrade needs equipment below +10."
	var coins_missing: int = maxi(0, quote.bronze - slot.bronze)
	var items_missing: int = maxi(0, quote.quantity - slot.items.get(quote.material, 0))
	var shortages := PackedStringArray()
	if coins_missing > 0:
		shortages.append("coins")
	if items_missing > 0:
		shortages.append("%d %s" % [items_missing, quote.material])
	return "" if shortages.is_empty() else "Missing " + " and ".join(shortages) + "."

static func upgrade(slot: Dictionary, gear: Dictionary, roll: int) -> String:
	var quote := upgrade_quote(gear)
	var problem := upgrade_problem(slot, quote)
	if not problem.is_empty():
		return problem
	slot.bronze -= quote.bronze
	GameRules.add(slot.items, quote.material, -quote.quantity)
	if roll >= quote.chance:
		return "Upgrade failed. Equipment intact."
	Achievements.seed_legacy(slot)
	gear.upgrade += 1
	Achievements.record_upgrade(slot, gear.upgrade)
	return "Upgrade succeeded."

# Equipment panels and combat read the same contributions.
# Shop tiers are unbounded. Saturating tier steps keep every rarity band disjoint.
static func raw_stat(gear: Dictionary, attack: bool) -> int:
	var base := 0
	if attack:
		base = 5 if gear.slot == "Weapon" else int(gear.slot in ["Ring", "Necklace", "Gloves"])
	elif gear.slot in ["Shield", "Helmet", "Armor", "Gloves", "Boots"]:
		base = 4
	if base == 0:
		return 0
	var step := int(gear.tier > 1) + int(gear.tier > 3) + int(gear.tier > 9)
	return base + 4 * int(gear.rarity) + step

static func attack_bonus(gear: Dictionary) -> int:
	var raw := raw_stat(gear, true)
	return raw + gear.bonus + gear.enchant + (4 * gear.upgrade if gear.slot == "Weapon" else 0) if raw > 0 else 0

static func defense_bonus(gear: Dictionary) -> int:
	var raw := raw_stat(gear, false)
	return raw + gear.upgrade * 2 + gear.bonus if raw > 0 else 0

static func enchant_bones(gear: Dictionary) -> int:
	return 1 + int(gear.rarity) + mini(8, int(gear.tier) - 1) + floori(gear.upgrade / 3.0)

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

static func protected_gear(slot: Dictionary, gear: Dictionary) -> bool:
	if gear.get("locked", false) or gear.get("favorite", false) or gear.get("unsellable", false) or gear.id in slot.equipped.values():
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
				Achievements.add(slot, "equipment_sales")
			gear.sold_once = true
			record.gear = gear
		else:
			var id: String = line.item
			GameRules.add(slot.items, id, -quantity)
			if Economy.MATERIAL_RESALE.has(id) and merchant == 1:
				var restored: int = mini(quantity, slot.restored_trophies.get(id, 0))
				GameRules.add(slot.restored_trophies, id, -restored)
				Achievements.add(slot, "trophy_sales", quantity - restored)
			record.item = id
		slot.buyback.entries["%d:%d" % [slot.revision, index]] = record
		index += 1
	slot.bronze += quote.total
	Achievements.add(slot, "sales")
	return true

static func buyback(slot: Dictionary, merchant: int, id: String, epoch: int) -> bool:
	if not slot.raid.is_empty() or slot.get("buyback", {}).get("epoch", -1) != epoch:
		return false
	var entry: Dictionary = slot.buyback.entries.get(id, {})
	if entry.is_empty() or entry.merchant != merchant or slot.bronze < entry.price:
		return false
	if entry.has("gear"):
		var gear: Dictionary = entry.gear
		if slot.gear.size() >= GEAR_CAPACITY or (slot.gear + slot.overflow + slot.get("stored_gear", [])).any(func(piece): return piece.id == gear.id):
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
