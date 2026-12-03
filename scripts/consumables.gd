extends RefCounted

const IMMUNITY_SECONDS := 10.0
const POTION_COOLDOWN := 4.0
const SUPERIOR := "Superior Healing Potion"
const RETURN := "Scroll of Return"
const ELIXIR := "Elixir of Recovery"
const FEATHER := "Phoenix Feather"
const STAMINA := "Stamina Potion"
const ANTIDOTE := "Antidote"
const DEFINITIONS := {
	"Small Healing Potion": {"price": 10, "icon":"heal_small", "group":"Healing", "rarity":0, "heal":0.10},
	"Medium Healing Potion": {"price":30, "icon":"heal_medium", "group":"Healing", "rarity":1, "heal":0.30},
	"Large Healing Potion": {"price":70, "icon":"heal_large", "group":"Healing", "rarity":2, "heal":0.50},
	SUPERIOR: {"price":205, "icon":"heal_superior", "group":"Healing", "rarity":3, "heal":1.0, "immune":true},
	STAMINA: {"price":10, "icon":"stamina", "group":"Utility", "rarity":1, "stamina":0.50},
	ANTIDOTE: {"price":100, "icon":"antidote", "group":"Utility", "rarity":2, "description":"Clears poison and its associated slowing effect."},
	RETURN: {"price":705, "icon":"scroll", "group":"Utility", "rarity":3, "channel":5.0},
	ELIXIR: {"price":2500, "icon":"elixir", "group":"Party", "rarity":4, "immune":true},
	FEATHER: {"price":3000, "icon":"feather", "group":"Party", "rarity":4, "channel":3.0, "heal":1.0},
}
const RECIPES := {
	"Small Healing Potion": ["Slime Gel", 2, 0],
	ANTIDOTE: ["Venom Sac", 1, 0],
	RETURN: ["Goblin Ear", 6, 0],
	ELIXIR: ["Venom Sac", 6, 925],
	FEATHER: ["Ancient Bone", 7, 1150],
}
const HEALING := ["Small Healing Potion", "Medium Healing Potion", "Large Healing Potion", SUPERIOR]
const QUICK_ITEMS := HEALING + [STAMINA, ANTIDOTE, RETURN, FEATHER]

static func prices() -> Dictionary:
	var result := {}
	for id in DEFINITIONS:
		result[id] = DEFINITIONS[id].price
	return result

static func description(id: String) -> String:
	if not DEFINITIONS.has(id):
		return "Material recovered in the dungeon. Use it in recipes and guild work, or sell it at the general shop."
	var item: Dictionary = DEFINITIONS[id]
	var immunity := "%d seconds of damage immunity" % IMMUNITY_SECONDS
	if id == ELIXIR:
		return "With auto-recovery on, descending fully heals the player and living companions and grants each %s. Works at full HP." % immunity
	if id == FEATHER:
		return "Channel for %d seconds to revive a nearby downed companion at %d%% max HP." % [item.channel, item.heal * 100]
	if id == RETURN:
		return "Channel for %d seconds to extract the party. Movement or damage interrupts the channel." % item.channel
	if item.has("heal"):
		var effect := "Restores %d%% max HP." % (item.heal * 100)
		return effect + (" Grants %s. Works at full HP." % immunity if item.get("immune", false) else "")
	if item.has("stamina"):
		return "Restores %d%% max stamina." % (item.stamina * 100)
	return item.description
