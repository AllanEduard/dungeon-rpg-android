extends RefCounted

const MONSTERS := "Monsters"
const BOSS := "Boss"
const CHESTS := "Chests"
const ENCOUNTERS := "Encounters"
const SOURCES := [MONSTERS, BOSS, CHESTS, ENCOUNTERS]

static func bucket(raid: Dictionary, source: String) -> Dictionary:
	var floors: Dictionary = raid.get_or_add("loot_by_floor", {})
	var sources: Dictionary = floors.get_or_add(raid.floor, {})
	return sources.get_or_add(source, {"items": {}, "gear": []})

static func record_item(raid: Dictionary, source: String, item: String) -> void:
	var items: Dictionary = bucket(raid, source).items
	items[item] = items.get(item, 0) + 1

static func record_gear(raid: Dictionary, source: String, gear: Dictionary) -> void:
	bucket(raid, source).gear.append(gear.duplicate(true))

static func current_floor(raid: Dictionary) -> Dictionary:
	return raid.get("loot_by_floor", {}).get(raid.floor, {})

static func totals(raid: Dictionary) -> Dictionary:
	var result := {"items": {}, "gear": []}
	for floor_loot in raid.get("loot_by_floor", {}).values():
		for source in floor_loot.values():
			for item in source.items:
				result.items[item] = result.items.get(item, 0) + source.items[item]
			result.gear.append_array(source.gear)
	# Materials are also retained in the existing raid journal, including legacy runs.
	result.items.merge(raid.materials, true)
	return result
