extends RefCounted

const Items = preload("res://scripts/consumables.gd")

const SIZE := 48
const ICON_SIZE := 24
const POSES := ["idle", "step_a", "step_b", "strike", "cast", "hit", "down",
	"idle_b", "idle_c", "step_bend_a", "step_pass_a", "step_bend_b", "step_pass_b",
	"attack_draw", "attack_release", "attack_follow", "attack_recover", "cast_prepare",
	"cast_charge", "cast_release", "cast_recover", "recoil", "brace", "fall", "settle"]
const IDLE := [0, 7, 8, 7]
const WALK := [10, 1, 9, 11, 2, 12]
const MELEE := [13, 14, 3, 15, 16, 0]
const CAST := [17, 18, 4, 19, 20, 0]
const HIT := [5, 21, 0]
const GUARD := [13, 22, 22, 13]
const DOWN := [6, 24, 24, 6]
const DEATH := [5, 21, 23, 6, 24, 6]
const REVIVE := [24, 6, 23, 21, 17, 0]
const ATLAS_POSES := 7
const POSE_SOURCE := [0, 1, 2, 3, 4, 5, 6, 0, 0, 1, 0, 2, 0, 3, 3, 3, 3, 4, 4, 4, 4, 5, 4, 5, 6]
# Additional poses reuse atlas art with a transform around the feet.
const POSE_DEFORM := [
	Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO,
	Vector3(0, 1, 0), Vector3(0, 2, 0),
	Vector3(0, 1, -4), Vector3(0, 0, -3), Vector3(0, 1, 4), Vector3(0, 0, 3),
	Vector3(-1, 0, -12), Vector3(0, -1, 17), Vector3(1, 0, -15), Vector3(0, 1, 5),
	Vector3(0, 1, -6), Vector3(0, -1, 8), Vector3(1, 0, 12), Vector3(0, 1, 16),
	Vector3(-1, 1, 8), Vector3(0, 3, 0), Vector3(-1, 1, 32), Vector3(0, 1, -5)
]
const CLASSES := ["Warrior", "Guardian", "Assassin", "Marksman", "Mage", "Cleric"]
const COMPANIONS := {
	"Alden": "Warrior", "Brynn": "Warrior", "Cora": "Guardian", "Dain": "Guardian",
	"Edra": "Assassin", "Fen": "Assassin", "Garr": "Marksman", "Hana": "Marksman",
	"Iris": "Mage", "Jory": "Mage", "Kara": "Cleric", "Lys": "Cleric"
}
const COMPANION_ROWS := {
	"Alden": 0, "Brynn": 1, "Cora": 2, "Dain": 3, "Edra": 4, "Fen": 5,
	"Garr": 6, "Hana": 7, "Iris": 8, "Jory": 9, "Kara": 10, "Lys": 11,
	"Maren": 12, "Niall": 13, "Orla": 14, "Perrin": 15, "Rhea": 16, "Soren": 17,
	"Tess": 18, "Una": 19, "Valea": 20, "Wren": 21, "Yara": 22, "Zev": 23
}
const GUILD_ICON_KEYS := ["guild_combat", "guild_dungeon", "guild_progress",
	"guild_equipment", "guild_party", "guild_economy", "achievement_earned"]
const NPC := [
	["Hesta Reed", "Hearthkeeper", "You’re home. Rest by the fire or set down anything you want to keep safe."],
	["Tovin Moss", "Village provisioner", "Count your potions before you leave. I buy monster trophies and spare supplies."],
	["Branna Ironhand", "Blacksmith", "Bring your gear to the anvil. I buy upgrade materials and can strengthen your equipment."],
	["Oren Vial", "Apothecary", "The caverns leave a bite. Take an antidote, and keep a return scroll dry."],
	["Captain Vale", "Guild quartermaster", "Need another sword at your side? Review your contracts here. The Guild buys spare combat equipment."],
	["Sable Wren", "Enchanter", "Ancient bone takes a rune well. Show me the piece you want marked."],
]
const NPC_KEYS := ["npc_home", "npc_shop", "npc_smith", "npc_brew", "npc_guild", "npc_rune"]
const SPECIES := ["Slime", "Goblin", "Giant Spider", "War Wolf", "Orc", "Ogre", "Stone Golem",
	"Skeleton", "Undead Knight", "Goblin King", "Spider Queen", "Orc Warlord", "Ancient Golem", "Undead Sovereign"]
const ICONS := ["sword", "shield", "helmet", "armor", "gloves", "boots", "ring", "necklace",
	"potion", "stamina", "antidote", "scroll", "elixir", "feather", "ore", "coin",
	"bed", "chest", "pack", "hammer", "fire", "flask", "banner", "rune",
	"book", "door", "map", "sliders", "spark", "heart", "bow", "staff",
	"gel", "bone", "fang", "ear", "silk", "crown", "crest", "seal", "axe", "dagger", "hourglass", "pause",
	"venom", "tusk", "ogre_bone", "golem_core", "ancient_bone", "cursed_steel", "ancient_heart"]

const COMPANION_ATLAS = preload("res://assets/companions.png")
const GUILD_ICONS = preload("res://assets/guild_icons.png")
const ACTORS = preload("res://assets/actors.png")
const COMBAT_ICONS = preload("res://assets/combat_icons.png")
const COMBAT_ICON_KEYS := ["attack", "dodge", "block", "whirlwind", "power_strike",
	"taunt", "iron_defense", "shadow_step", "fatal_strike", "piercing_arrow", "arrow_rain",
	"fireball", "frost_nova", "heal", "holy_sanctuary", "ice_crystal"]
const ITEMS = preload("res://assets/items.png")
const EQUIPMENT = preload("res://assets/equipment_icons.png")
const GEAR_ICONS := ["sword", "bow", "dagger", "staff", "shield", "helmet", "armor", "gloves", "boots", "ring", "necklace"]

static var icon_cache := {}
const SUPPLIES = preload("res://assets/consumables.png")
const SUPPLY_ICONS := ["heal_small", "heal_medium", "heal_large", "heal_superior", "stamina", "antidote",
	"scroll", "elixir", "feather", "gold_coin", "silver_coin", "bronze_coin"]

static func face(facing: Vector2) -> int:
	if absf(facing.x) > absf(facing.y):
		return 1 if facing.x > 0.0 else 3
	return 2 if facing.y < 0.0 else 0

static func region(id: String, direction: int = 0, pose: int = 0) -> Rect2:
	var row: int = COMPANION_ROWS.get(id, -1)
	if row < 0:
		row = CLASSES.find(id)
	if row < 0 and id.begins_with("ally_"):
		row = 6 + CLASSES.find(id.trim_prefix("ally_"))
	if row < 0 and id in NPC_KEYS:
		row = 12 + NPC_KEYS.find(id)
	if row < 0 and id in SPECIES:
		row = 18 + SPECIES.find(id)
	return Rect2((direction * ATLAS_POSES + POSE_SOURCE[pose]) * SIZE, maxi(0, row) * SIZE, SIZE, SIZE)

static func actor_atlas(id: String) -> Texture2D:
	return COMPANION_ATLAS if COMPANION_ROWS.has(id) else ACTORS

static func portrait(id: String) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = actor_atlas(id)
	texture.region = region(id)
	texture.filter_clip = true
	return texture

static func icon(id: String) -> AtlasTexture:
	if not icon_cache.has(id):
		var texture := make_icon(id)
		if texture.atlas in [ITEMS, SUPPLIES, EQUIPMENT]:
			center_icon(texture)
		icon_cache[id] = texture
	return icon_cache[id]

static var icon_images := {}

static func center_icon(texture: AtlasTexture) -> void:
	if not icon_images.has(texture.atlas):
		icon_images[texture.atlas] = texture.atlas.get_image()
	var sheet: Image = icon_images[texture.atlas]
	if sheet == null:
		return
	var frame := Rect2i(texture.region)
	var bounds := sheet.get_region(frame).get_used_rect()
	if bounds.has_area():
		var padding := Vector2(frame.size - bounds.size)
		texture.region = Rect2(frame.position + bounds.position, bounds.size)
		texture.margin = Rect2((padding * 0.5).floor(), padding)

static func make_icon(id: String) -> AtlasTexture:
	if id.begins_with("combat:"):
		var action := AtlasTexture.new()
		action.atlas = COMBAT_ICONS
		action.region = Rect2(COMBAT_ICON_KEYS.find(id.trim_prefix("combat:")) * ICON_SIZE, 0, ICON_SIZE, ICON_SIZE)
		action.filter_clip = true
		return action
	if id.begins_with("gear:"):
		var parts := id.split(":")
		var equipment := AtlasTexture.new()
		equipment.atlas = EQUIPMENT
		equipment.region = Rect2(GEAR_ICONS.find(parts[1]) * ICON_SIZE, parts[2].to_int() * ICON_SIZE, ICON_SIZE, ICON_SIZE)
		equipment.filter_clip = true
		return equipment
	var guild_index := GUILD_ICON_KEYS.find(id)
	if guild_index >= 0:
		var emblem := AtlasTexture.new()
		emblem.atlas = GUILD_ICONS
		emblem.region = Rect2(guild_index * ICON_SIZE, 0, ICON_SIZE, ICON_SIZE)
		emblem.filter_clip = true
		return emblem
	var supply_index := SUPPLY_ICONS.find(id)
	if supply_index >= 0:
		var supply := AtlasTexture.new()
		supply.atlas = SUPPLIES
		supply.region = Rect2(supply_index * ICON_SIZE, 0, ICON_SIZE, ICON_SIZE)
		supply.filter_clip = true
		return supply
	var index := maxi(0, ICONS.find(id))
	@warning_ignore("integer_division")
	var row := index / 11
	var texture := AtlasTexture.new()
	texture.atlas = ITEMS
	texture.region = Rect2((index % 11) * ICON_SIZE, row * ICON_SIZE, ICON_SIZE, ICON_SIZE)
	texture.filter_clip = true
	return texture

static func item_icon(id: String) -> String:
	if Items.DEFINITIONS.has(id):
		return Items.DEFINITIONS[id].icon
	match id:
		"Venom Sac": return "venom"
		"Slime Gel": return "gel"
		"Goblin Ear": return "ear"
		"Wolf Fang": return "fang"
		"Orc Tusk": return "tusk"
		"Ancient Bone": return "ancient_bone"
		"Ogre Bone": return "ogre_bone"
		"Golem Core": return "golem_core"
		"Cursed Steel": return "cursed_steel"
		"Ancient Heart": return "ancient_heart"
		"Queen's Silk": return "silk"
		"King's Crown": return "crown"
		"Warlord's Crest": return "crest"
		"Sovereign's Seal": return "seal"
		_: return "ore"

static func gear_icon(gear: Dictionary) -> String:
	if gear.slot == "Weapon":
		return {"Marksman": "bow", "Mage": "staff", "Cleric": "staff", "Assassin": "dagger"}.get(gear["class"], "sword")
	return String(gear.slot).to_lower()


static func gear_art(gear: Dictionary) -> String:
	var kind := gear_icon(gear)
	return "gear:%s:%d" % [kind, clampi(gear.get("rarity", 0), 0, 5)] if kind in GEAR_ICONS else "armor"

static func animated_frame(sequence: Array, progress: float) -> int:
	return sequence[clampi(int(progress * sequence.size()), 0, sequence.size() - 1)]
