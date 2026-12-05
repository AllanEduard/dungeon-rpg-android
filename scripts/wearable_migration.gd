extends RefCounted

const Equipment = preload("res://scripts/equipment.gd")
const VERSION := 2

static func convert_stats(stats: Dictionary) -> void:
	for pair in [["STR", "ATK"], ["END", "DEF"]]:
		if stats.has(pair[0]):
			stats[pair[1]] = stats.get(pair[1], 0) + stats[pair[0]]
			stats.erase(pair[0])

static func rename_class(record: Dictionary) -> void:
	if record.get("class") == "Ranger":
		record["class"] = "Marksman"

static func migrate(slot: Dictionary) -> void:
	if slot.get("wearable_version", 0) >= VERSION:
		return
	var previous: int = slot.get("wearable_version", 0)
	if previous == 0:
		rename_class(slot)
		convert_stats(slot.attributes)
	var equipment: Array = slot.gear + slot.overflow + slot.get("stored_gear", [])
	for offer in slot.get("merchant", {}).get("offers", []):
		equipment.append(offer.gear)
	for entry in slot.get("buyback", {}).get("entries", {}).values():
		if entry.has("gear"):
			equipment.append(entry.gear)
	for gear in equipment:
		if previous == 0:
			rename_class(gear)
			convert_stats(gear.get("modifiers", {}))
		convert_equipment(gear)
	if previous == 0:
		for member in slot.contracts:
			rename_class(member)
			convert_stats(member.get("attributes", {}))
	slot.gear.append_array(slot.overflow)
	slot.gear.append_array(slot.get("stored_gear", []))
	slot.overflow.clear()
	slot.erase("stored_gear")
	slot.wearable_version = VERSION

static func convert_equipment(gear: Dictionary) -> void:
	if not gear.has("tier"):
		return
	var category: String = gear.slot
	var rank: int = gear.rarity
	var tier: int = gear.tier
	var step := int(tier > 1) + int(tier > 3) + int(tier > 9)
	var old_attack := 5 if category == "Weapon" else int(category in ["Ring", "Necklace", "Gloves"])
	var old_defense := 4 if category in ["Shield", "Helmet", "Armor", "Gloves", "Boots"] else 0
	var modifiers: Dictionary = gear.get("modifiers", {})
	# Retain the old attack and defense values, including their historical boosts.
	for stat in ["ATK", "DEF"]:
		var old_base := old_attack if stat == "ATK" else old_defense
		if old_base > 0:
			var value := old_base + rank * 4 + step + int(gear.get("bonus", 0))
			if Equipment.PRIMARY.get(category) == stat:
				value -= Equipment.primary_value(gear)
			modifiers[stat] = modifiers.get(stat, 0) + value
	gear.modifiers = modifiers
	gear.erase("tier")
	if gear.get("advance_stats", []).is_empty() and not gear.get("advance_bonus", {}).is_empty():
		gear.advance_stats = gear.advance_bonus.keys()
