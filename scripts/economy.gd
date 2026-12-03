extends RefCounted

# Values are integer bronze. Loot values are independent of retail markups.
const STARTING_BRONZE := 225
const GEAR_PRICES := [165, 425, 1220, 3390, 8650, 18900]
const GEAR_TIER_STEP := [140, 475, 1240, 2900, 6250, 13000]
const GEAR_RESALE := [15, 23, 36, 62, 104, 175]
const RESALE_TIER_STEP := [4, 5, 6, 8, 10, 13]
const MATERIAL_RESALE := {
	"Slime Gel": 1, "Goblin Ear": 1, "Venom Sac": 2, "Wolf Fang": 2,
	"Orc Tusk": 2, "Ogre Bone": 3, "Golem Core": 3, "Ancient Bone": 3, "Cursed Steel": 4,
	"King's Crown": 6, "Queen's Silk": 9, "Warlord's Crest": 12,
	"Ancient Heart": 16, "Sovereign's Seal": 22,
}
const RECRUIT := 360
const CHANGE_CLASS := 500
const RESET_ATTRIBUTES := 200
const CRAFT_WEAPON := 70
const ENCHANT := 95

const REGULAR_COIN_SCALE := 0.28
const MINION_COIN_SCALE := 0.12
const REGULAR_DROP_CHANCE := 0.045
const MINION_DROP_CHANCE := 0.020
const REGULAR_MATERIAL_CHANCE := 0.30
const MINION_MATERIAL_CHANCE := 0.15
const UPGRADE_BASE := 32
const UPGRADE_STEP := 14
const UPGRADE_TIER_PREMIUM := 42
const UPGRADE_RARITY_PREMIUM := 32

static func gear_price(tier: int, rarity: int) -> int:
	return GEAR_PRICES[rarity] + GEAR_TIER_STEP[rarity] * (tier - 1)

static func gear_resale(tier: int, rarity: int) -> int:
	return GEAR_RESALE[rarity] + RESALE_TIER_STEP[rarity] * (tier - 1)

static func material_value(id: String) -> int:
	return MATERIAL_RESALE.get(id, 1)

static func chest_coins(floor_index: int) -> int:
	return 4 + floor_index * 2

static func enemy_coins(base: int, difficulty: int, corruption: float) -> int:
	var difficulty_bonus := minf(2.0, 1.0 + difficulty * 0.25)
	return floori(base * difficulty_bonus * (1.0 + minf(0.5, 0.2 * (corruption - 1.0))))

static func mob_coins(raw: int, difficulty: int, corruption: float, minion: bool, rounding: float) -> int:
	var value := raw * (MINION_COIN_SCALE if minion else REGULAR_COIN_SCALE)
	value *= minf(2.0, 1.0 + difficulty * 0.25) * (1.0 + minf(0.5, 0.2 * (corruption - 1.0)))
	return floori(value) + int(rounding < fposmod(value, 1.0))
