extends RefCounted

const Rules = preload("res://scripts/rules.gd")
const MAX_STACK := 9223372036854775807

static func stack_limit(slot: Dictionary, item: String, withdraw: bool) -> int:
	if not withdraw and (item in slot.get("protected_items", []) or item in slot.get("non_storable_items", [])):
		return 0
	var source: Dictionary = slot.storage if withdraw else slot.items
	var target: Dictionary = slot.items if withdraw else slot.storage
	return mini(source.get(item, 0), MAX_STACK - int(target.get(item, 0)))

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

static func deposit_all(slot: Dictionary) -> int:
	var moved := 0
	for item in full_stacks(slot):
		if move_stack(slot, item, slot.items[item], false):
			moved += 1
	return moved
