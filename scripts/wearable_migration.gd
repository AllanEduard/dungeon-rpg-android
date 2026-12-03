extends RefCounted

const VERSION := 1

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
	rename_class(slot)
	convert_stats(slot.attributes)
	var equipment: Array = slot.gear + slot.overflow + slot.get("stored_gear", [])
	for offer in slot.get("merchant", {}).get("offers", []):
		equipment.append(offer.gear)
	for entry in slot.get("buyback", {}).get("entries", {}).values():
		if entry.has("gear"):
			equipment.append(entry.gear)
	for gear in equipment:
		rename_class(gear)
		convert_stats(gear.get("modifiers", {}))
		gear.upgrade = 0
		gear.erase("advance_bonus")
		gear.erase("advance_stats")
	for member in slot.contracts:
		rename_class(member)
		convert_stats(member.get("attributes", {}))
	slot.wearable_version = VERSION
