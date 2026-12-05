extends RefCounted

const CATEGORIES := ["Helmet", "Armor", "Gloves", "Boots", "Weapon", "Shield", "Ring", "Necklace"]
const PRIMARY := {"Helmet": "VIT", "Armor": "DEF", "Gloves": "ATK", "Boots": "AGI",
	"Weapon": "ATK", "Shield": "DEF", "Ring": "LUK", "Necklace": "INT"}
const BASE := {"Helmet": 4, "Armor": 4, "Gloves": 1, "Boots": 4,
	"Weapon": 5, "Shield": 4, "Ring": 1, "Necklace": 1}
const CAPACITY := 100
const STAT_COLUMNS := [["ATK", "DEF", "INT"], ["AGI", "VIT", "LUK"]]
const SORT_STATS := {"Attack": "ATK", "Defense": "DEF", "Agility": "AGI",
	"Vitality": "VIT", "Intelligence": "INT", "Luck": "LUK"}
const SORT_OPTIONS := ["Rarity", "Advancement", "Attack", "Defense", "Agility", "Vitality", "Intelligence", "Luck"]

static func category_name(category: String) -> String:
	return "Weapons" if category == "Weapon" else category

static func primary_value(piece: Dictionary) -> int:
	var category: String = piece.get("slot", "")
	return int(piece.get("primary", BASE.get(category, 0) + 4 * int(piece.get("rarity", 0))))

static func substat(piece: Dictionary, stat: String) -> int:
	var value: int = piece.get("modifiers", {}).get(stat, 0)
	if stat == "ATK" and piece.get("slot") in ["Weapon", "Ring", "Necklace", "Gloves"]:
		value += int(piece.get("enchant", 0))
	return value

static func contribution(piece: Dictionary, stat: String) -> int:
	var fixed := primary_value(piece) if PRIMARY.get(piece.get("slot")) == stat else 0
	return fixed + substat(piece, stat) + int(piece.get("advance_bonus", {}).get(stat, 0))

static func equipped_bonus(snapshot: Dictionary, equipped: Dictionary, stat: String) -> int:
	var remaining := equipped.size()
	if remaining == 0:
		return 0
	var seen := {}
	var total := 0
	for piece in snapshot.gear:
		if equipped.get(piece.slot) == piece.id and not seen.has(piece.id):
			total += contribution(piece, stat)
			seen[piece.id] = true
			remaining -= 1
			if remaining == 0:
				break
	return total

static func owned(snapshot: Dictionary, category: String = "") -> Array:
	var seen := {}
	var pieces := []
	for piece in snapshot.gear + snapshot.overflow + snapshot.get("stored_gear", []):
		if not seen.has(piece.id):
			seen[piece.id] = true
			if category.is_empty() or piece.slot == category:
				pieces.append(piece)
	return pieces

static func can_acquire(snapshot: Dictionary, piece: Dictionary) -> bool:
	if not PRIMARY.has(piece.slot):
		return false
	var count := 0
	for existing in owned(snapshot):
		if existing.id == piece.id:
			return false
		if existing.slot == piece.slot:
			count += 1
	return count < CAPACITY

static func unique_id(snapshot: Dictionary, id: String) -> bool:
	var found := false
	for piece in snapshot.gear + snapshot.overflow + snapshot.get("stored_gear", []):
		if piece.id == id:
			if found:
				return false
			found = true
	return found

static func sort_value(piece: Dictionary, order: String) -> int:
	match order:
		"Rarity": return piece.rarity
		"Advancement": return piece.upgrade
	return contribution(piece, SORT_STATS[order])

static func sort(pieces: Array, order: String) -> void:
	pieces.sort_custom(func(a, b):
		var left := sort_value(a, order)
		var right := sort_value(b, order)
		return str(a.id) < str(b.id) if left == right else left > right)
