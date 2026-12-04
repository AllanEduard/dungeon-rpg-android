class_name Guild
extends RefCounted

const AchievementRules = preload("res://scripts/achievement_rules.gd")
const ACTIVE_LIMIT := 3
const Rules = preload("res://scripts/rules.gd")
const MarketRules = preload("res://scripts/market.gd")
const ROTATION := ["Kills", "Materials", "Bosses", "Corruption", "Clear", "Speed", "Contracts"]
const QUESTS := {
	"Kills": ["Defeat 6 dungeon enemies", 6, 20],
	"Materials": ["Deliver 5 Goblin Ears", 5, 18],
	"Bosses": ["Defeat 2 bosses", 2, 31],
	"Corruption": ["Defeat 4 enemies after corruption begins", 4, 30],
	"Clear": ["Clear a full raid", 1, 60],
	"Speed": ["Clear a full raid in 25 active minutes", 1, 72],
	"Contracts": ["Clear with a companion and all contracts intact", 1, 63]
}

static func offers(slot: Dictionary, time: int) -> Array[String]:
	var window := MarketRules.window(Rules.now(slot, time))
	var result: Array[String] = []
	for offset in 3:
		var id: String = ROTATION[(window + offset) % ROTATION.size()]
		var existing: Dictionary = record(slot, id)
		if existing.is_empty() or (existing.claimed and existing.window != window):
			result.append(id)
	return result

static func record(slot: Dictionary, id: String) -> Dictionary:
	for quest in slot.get("quests", []):
		if quest.id == id:
			return quest
	return {}

static func accept(slot: Dictionary, id: String, time: int) -> bool:
	if not offers(slot, time).has(id):
		return false
	if not slot.has("quests"):
		slot.quests = []
	var active := 0
	for quest in slot.quests:
		if not quest.claimed:
			active += 1
	if active >= ACTIVE_LIMIT:
		return false
	var existing := record(slot, id)
	if not existing.is_empty():
		slot.quests.erase(existing)
	slot.quests.append({"id": id, "window": MarketRules.window(Rules.now(slot, time)),
		"progress": 0, "claimed": false})
	return true

static func advance(slot: Dictionary, id: String) -> void:
	var quest := record(slot, id)
	if not quest.is_empty() and not quest.claimed:
		quest.progress = mini(QUESTS[id][1], quest.progress + 1)

static func progress(slot: Dictionary, quest: Dictionary) -> int:
	if quest.id == "Materials":
		return slot.items.get("Goblin Ear", 0)
	return quest.progress

static func claim(slot: Dictionary, id: String) -> bool:
	var quest := record(slot, id)
	if quest.is_empty() or quest.claimed or progress(slot, quest) < QUESTS[id][1]:
		return false
	if id == "Materials":
		Rules.add(slot.items, "Goblin Ear", -QUESTS[id][1])
	AchievementRules.add(slot, "quest_claims")
	quest.claimed = true
	slot.bronze += QUESTS[id][2]
	return true

static func raid_result(slot: Dictionary, raid: Dictionary) -> void:
	advance(slot, "Clear")
	if raid.total + raid.elapsed <= 25 * 60:
		advance(slot, "Speed")
	var starting: Array = raid.get("starting_companions", [])
	if not starting.is_empty() and slot.contracts.filter(func(entry): return entry.id in starting).size() == starting.size():
		advance(slot, "Contracts")
		Rules.achievement(slot, "Party Intact")
