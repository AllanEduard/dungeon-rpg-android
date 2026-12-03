extends RefCounted

const Rules = preload("res://scripts/rules.gd")
const Market = preload("res://scripts/market.gd")
const MAX_STACK := 9223372036854775807

static func stack_limit(slot: Dictionary, item: String, withdraw: bool) -> int:
	if not withdraw and (item in slot.get("protected_items", []) or item in slot.get("non_storable_items", [])):
		return 0
	var source: Dictionary = slot.storage if withdraw else slot.items
	var target: Dictionary = slot.items if withdraw else slot.storage
	return mini(source.get(item, 0), MAX_STACK - int(target.get(item, 0)))

static func movable_gear(slot: Dictionary) -> Array:
	var excluded: Array = slot.equipped.values()
	for entry in slot.contracts:
		excluded.append_array(entry.get("equipped", {}).values())
	for piece in slot.get("stored_gear", []):
		excluded.append(piece.id)
	return slot.gear.filter(func(piece):
		return piece.id not in excluded and not piece.get("locked", false) and not piece.get("non_storable", false))

static func full_stacks(slot: Dictionary) -> Array:
	return slot.items.keys().filter(func(item):
		return slot.items[item] > 0 and stack_limit(slot, item, false) == slot.items[item])

static func move_stack(slot: Dictionary, item: String, count: int, withdraw: bool) -> bool:
	if count <= 0 or count > stack_limit(slot, item, withdraw):
		return false
	var source: Dictionary = slot.storage if withdraw else slot.items
	var target: Dictionary = slot.items if withdraw else slot.storage
	Rules.add(source, item, -count)
	Rules.add(target, item, count)
	var source_ledger := "stored_restored_trophies" if withdraw else "restored_trophies"
	var target_ledger := "restored_trophies" if withdraw else "stored_restored_trophies"
	var ledger: Dictionary = slot.get(source_ledger, {})
	var restored := mini(count, ledger.get(item, 0))
	if restored > 0:
		if not slot.has(target_ledger):
			slot[target_ledger] = {}
		Rules.add(ledger, item, -restored)
		Rules.add(slot[target_ledger], item, restored)
	return true

static func move_gear(slot: Dictionary, id: String, withdraw: bool) -> bool:
	if withdraw and slot.gear.size() >= Market.GEAR_CAPACITY:
		return false
	var stored: Array = slot.get("stored_gear", [])
	var source: Array = stored if withdraw else slot.gear
	var selectable: Array = source if withdraw else movable_gear(slot)
	var index := selectable.find_custom(func(piece): return piece.id == id)
	if index < 0:
		return false
	var target: Array = slot.gear if withdraw else stored
	if withdraw and target.any(func(piece): return piece.id == id):
		return false
	var piece: Dictionary = selectable[index]
	source.erase(piece)
	target.append(piece)
	slot.stored_gear = stored
	return true

static func deposit_all(slot: Dictionary) -> Vector2i:
	var stacks := full_stacks(slot)
	var equipment := movable_gear(slot)
	for item in stacks:
		move_stack(slot, item, slot.items[item], false)
	if not equipment.is_empty():
		if not slot.has("stored_gear"):
			slot.stored_gear = []
		for piece in equipment:
			slot.gear.erase(piece)
		slot.stored_gear.append_array(equipment)
	return Vector2i(stacks.size(), equipment.size())
