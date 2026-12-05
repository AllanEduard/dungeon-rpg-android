extends RefCounted

const LIMIT := 30
const STATS := ["ATK", "DEF", "AGI", "VIT", "INT", "LUK"]
const BASE_COST := [5, 10, 20, 30, 50, 75]
const MATERIAL_COST := [1, 1, 2, 2, 3, 3]
const PRICE_NUMERATORS := [2, 3, 4, 6, 8, 12]
const POOLS := [["Goblin Ear", "Slime Gel"], ["Venom Sac", "Slime Gel"],
	["Orc Tusk", "Wolf Fang"], ["Ogre Bone", "Golem Core"],
	["Ancient Bone", "Cursed Steel"], ["Ancient Bone", "Cursed Steel"]]
const TROPHIES := [{}, {}, {30: "Warlord's Crest"}, {15: "Ancient Heart", 30: "Ancient Heart"},
	{10: "Sovereign's Seal", 20: "Sovereign's Seal", 30: "Sovereign's Seal"},
	{5: "King's Crown", 10: "Queen's Silk", 15: "Warlord's Crest", 20: "Ancient Heart",
		25: "Sovereign's Seal", 30: "Sovereign's Seal"}]

@warning_ignore("integer_division")
static func cumulative(level: int, rarity: int) -> int:
	var cost := 0
	for step in range(1, level + 1):
		cost += BASE_COST[(step - 1) / 5]
	return (cost * PRICE_NUMERATORS[rarity] + 1) / 2

@warning_ignore("integer_division")
static func quote(gear: Dictionary, target: int) -> Dictionary:
	var current: int = gear.get("upgrade", 0)
	var rarity: int = gear.get("rarity", -1)
	if current < 0 or target <= current or target > LIMIT or rarity < 0 or rarity >= POOLS.size():
		return {}
	var trophies := {}
	var material := 0
	for step in range(current + 1, target + 1):
		material += MATERIAL_COST[(step - 1) / 5]
		if TROPHIES[rarity].has(step):
			var trophy: String = TROPHIES[rarity][step]
			trophies[trophy] = trophies.get(trophy, 0) + 1
	var materials := {}
	for item in POOLS[rarity]:
		materials[item] = material
	return {"bronze": cumulative(target, rarity) - cumulative(current, rarity),
		"materials": materials, "trophies": trophies}

static func affordable(slot: Dictionary, cost: Dictionary) -> bool:
	if cost.is_empty() or slot.bronze < cost.bronze:
		return false
	var required: Dictionary = cost.materials.merged(cost.trophies)
	for item in required:
		if slot.items.get(item, 0) < required[item]:
			return false
	return true

static func affordable_target(slot: Dictionary, gear: Dictionary, requested: int) -> int:
	var current: int = gear.upgrade
	for level in range(current + 1, mini(requested, LIMIT) + 1):
		if not affordable(slot, quote(gear, level)):
			return level - 1
	return maxi(current, mini(requested, LIMIT))

@warning_ignore("integer_division")
static func advance(slot: Dictionary, gear: Dictionary, target: int, rng: RandomNumberGenerator) -> bool:
	var cost := quote(gear, target)
	if not affordable(slot, cost):
		return false
	slot.bronze -= cost.bronze
	var required: Dictionary = cost.materials.merged(cost.trophies)
	for item in required:
		slot.items[item] -= required[item]
		if slot.items[item] == 0:
			slot.items.erase(item)
	var chosen: Array = gear.get("advance_stats", [])
	var bonuses: Dictionary = gear.get("advance_bonus", {})
	var rarity: int = gear.rarity
	for threshold in range(gear.upgrade / 5, target / 5):
		if chosen.is_empty():
			var pool := STATS.duplicate()
			for index in rarity + 1:
				chosen.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
		var total := rng.randi_range(1 + rarity * 3, 3 + rarity * 3)
		for stat in chosen:
			bonuses[stat] = bonuses.get(stat, 0) + 1
		for point in total - chosen.size():
			var stat: String = chosen[rng.randi_range(0, chosen.size() - 1)]
			bonuses[stat] += 1
	gear.upgrade = target
	gear.advance_stats = chosen
	gear.advance_bonus = bonuses
	return true

static func reset(gear: Dictionary) -> void:
	gear.upgrade = 0
	gear.erase("advance_stats")
	gear.erase("advance_bonus")
