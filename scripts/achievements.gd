class_name AchievementCatalog
extends RefCounted

const CATEGORIES := {
	"Combat": "guild_combat", "Dungeon": "guild_dungeon", "Progression": "guild_progress",
	"Equipment": "guild_equipment", "Party": "guild_party", "Economy": "guild_economy", "Expedition": "banner"
}
# ID, title, category, full criterion, icon, metric, target.
const ENTRIES := [
	["First Kill", "First Kill", "Combat", "Defeat your first eligible dungeon enemy.", "sword", "kills", 1],
	["monster_hunter_1", "Monster Hunter I", "Combat", "Defeat 100 eligible dungeon enemies.", "bone", "kills", 100],
	["monster_hunter_2", "Monster Hunter II", "Combat", "Defeat 500 eligible dungeon enemies.", "bone", "kills", 500],
	["monster_hunter_3", "Monster Hunter III", "Combat", "Defeat 1,000 eligible dungeon enemies.", "bone", "kills", 1000],
	["monster_hunter_4", "Monster Hunter IV", "Combat", "Defeat 5,000 eligible dungeon enemies.", "bone", "kills", 5000],
	["monster_hunter_5", "Monster Hunter V", "Combat", "Defeat 10,000 eligible dungeon enemies.", "bone", "kills", 10000],
	["boss_hunter_1", "Boss Hunter I", "Combat", "Defeat 10 dungeon bosses.", "crown", "bosses", 10],
	["boss_hunter_2", "Boss Hunter II", "Combat", "Defeat 50 dungeon bosses.", "crown", "bosses", 50],
	["boss_hunter_3", "Boss Hunter III", "Combat", "Defeat 100 dungeon bosses.", "crown", "bosses", 100],
	["corruption_hunter_1", "Corruption Hunter I", "Combat", "Defeat 100 eligible enemies after corruption begins.", "rune", "corrupted", 100],
	["corruption_hunter_2", "Corruption Hunter II", "Combat", "Defeat 500 eligible enemies after corruption begins.", "rune", "corrupted", 500],
	["corruption_hunter_3", "Corruption Hunter III", "Combat", "Defeat 1,000 eligible enemies after corruption begins.", "rune", "corrupted", 1000],

	["First Clear", "First Clear", "Dungeon", "Clear all five floors in a single raid.", "door", "clears", 1],
	["floor_explorer_1", "Floor Explorer I", "Dungeon", "Clear 10 dungeon floors.", "map", "floors", 10],
	["floor_explorer_2", "Floor Explorer II", "Dungeon", "Clear 50 dungeon floors.", "map", "floors", 50],
	["floor_explorer_3", "Floor Explorer III", "Dungeon", "Clear 100 dungeon floors.", "map", "floors", 100],
	["floor_explorer_4", "Floor Explorer IV", "Dungeon", "Clear 500 dungeon floors.", "map", "floors", 500],
	["veteran_raider_1", "Veteran Raider I", "Dungeon", "Complete 10 full five-floor raids.", "crest", "clears", 10],
	["veteran_raider_2", "Veteran Raider II", "Dungeon", "Complete 25 full five-floor raids.", "crest", "clears", 25],
	["veteran_raider_3", "Veteran Raider III", "Dungeon", "Complete 100 full five-floor raids.", "crest", "clears", 100],
	["against_clock", "Against the Clock", "Dungeon", "Complete a full raid in 25 active minutes or less.", "hourglass", "raid_25", 1],
	["swift_descent", "Swift Descent", "Dungeon", "Complete a full raid in 20 active minutes or less.", "hourglass", "raid_20", 1],
	["lightning_conquest", "Lightning Conquest", "Dungeon", "Complete a full raid within 15 active minutes.", "hourglass", "raid_15", 1],
	["safe_return_1", "Safe Return I", "Dungeon", "Successfully extract voluntarily 10 times.", "scroll", "extracts", 10],
	["safe_return_2", "Safe Return II", "Dungeon", "Successfully extract voluntarily 50 times.", "scroll", "extracts", 50],

	["Level 10", "Level 10", "Progression", "Reach character level 10.", "spark", "level", 10],
	["rising_adventurer", "Rising Adventurer", "Progression", "Reach character level 25.", "guild_progress", "level", 25],
	["seasoned_adventurer", "Seasoned Adventurer", "Progression", "Reach character level 50.", "guild_progress", "level", 50],
	["elite_adventurer", "Elite Adventurer", "Progression", "Reach character level 100.", "guild_progress", "level", 100],
	["beyond_limits_1", "Beyond Limits I", "Progression", "Reach character level 250.", "spark", "level", 250],
	["beyond_limits_2", "Beyond Limits II", "Progression", "Reach character level 500.", "spark", "level", 500],
	["beyond_limits_3", "Beyond Limits III", "Progression", "Reach character level 1,000.", "spark", "level", 1000],
	["guild_regular", "Guild Regular", "Progression", "Claim rewards for 10 repeatable guild quests.", "book", "quest_claims", 10],
	["guild_veteran", "Guild Veteran", "Progression", "Claim rewards for 50 repeatable guild quests.", "book", "quest_claims", 50],
	["guild_legend", "Guild Legend", "Progression", "Claim rewards for 100 repeatable guild quests.", "book", "quest_claims", 100],

	["Masterwork +10", "Masterwork +10", "Equipment", "Successfully upgrade a piece of equipment to +10.", "hammer", "best_upgrade", 10],
	["Mythic Find", "Mythic Find", "Equipment", "Find Mythic equipment as dungeon loot.", "crown", "", 1],
	["first_upgrade", "First Upgrade", "Equipment", "Complete one successful equipment upgrade.", "hammer", "best_upgrade", 1],
	["improving_arsenal", "Improving Arsenal", "Equipment", "Upgrade a piece of equipment to +3.", "sword", "best_upgrade", 3],
	["refined_arsenal", "Refined Arsenal", "Equipment", "Upgrade a piece of equipment to +5.", "sword", "best_upgrade", 5],
	["forged_veteran_1", "Forged Veteran I", "Equipment", "Complete 25 successful equipment upgrades.", "guild_equipment", "upgrades", 25],
	["forged_veteran_2", "Forged Veteran II", "Equipment", "Complete 100 successful equipment upgrades.", "guild_equipment", "upgrades", 100],
	["gear_collector_1", "Gear Collector I", "Equipment", "Obtain 25 pieces of equipment.", "armor", "gear_found", 25],
	["gear_collector_2", "Gear Collector II", "Equipment", "Obtain 100 pieces of equipment.", "armor", "gear_found", 100],
	["gear_collector_3", "Gear Collector III", "Equipment", "Obtain 500 pieces of equipment.", "armor", "gear_found", 500],

	["Party Intact", "Party Intact", "Party", "Clear a full raid with a companion and all starting contracts intact.", "shield", "", 1],
	["Full Party", "Full Party", "Party", "Fill all four companion slots.", "banner", "party_size", 4],
	["first_companion", "First Companion", "Party", "Successfully hire a companion.", "guild_party", "hires", 1],
	["reliable_allies_1", "Reliable Allies I", "Party", "Complete 10 full raids with at least one starting companion still under contract at the end.", "banner", "ally_raids", 10],
	["reliable_allies_2", "Reliable Allies II", "Party", "Complete 50 full raids with at least one starting companion still under contract at the end.", "banner", "ally_raids", 50],
	["united_we_stand", "United We Stand", "Party", "Complete a full raid with all four starting companions active when the final boss falls.", "crest", "full_survival", 1],
	["full_formation_1", "Full Formation I", "Party", "Complete 10 full raids with all four starting companions active at the finish.", "guild_party", "full_survival", 10],
	["full_formation_2", "Full Formation II", "Party", "Complete 25 full raids with all four starting companions active at the finish.", "guild_party", "full_survival", 25],
	["lifesaver_1", "Lifesaver I", "Party", "Successfully revive a downed companion 10 times.", "feather", "rescues", 10],
	["lifesaver_2", "Lifesaver II", "Party", "Successfully revive a downed companion 50 times.", "feather", "rescues", 50],

	["first_purchase", "First Purchase", "Economy", "Complete one successful shop purchase.", "pack", "purchases", 1],
	["first_sale", "First Sale", "Economy", "Complete one successful shop sale.", "coin", "sales", 1],
	["merchant_friend_1", "Merchant’s Friend I", "Economy", "Complete 25 shop purchase transactions.", "pack", "purchases", 25],
	["merchant_friend_2", "Merchant’s Friend II", "Economy", "Complete 100 shop purchase transactions.", "pack", "purchases", 100],
	["trader_1", "Trader I", "Economy", "Complete 25 shop sale transactions.", "coin", "sales", 25],
	["trader_2", "Trader II", "Economy", "Complete 100 shop sale transactions.", "coin", "sales", 100],
	["growing_fortune", "Growing Fortune", "Economy", "Hold at least 10 gold in your wallet.", "guild_economy", "wallet", 1000],
	["prosperous_adventurer", "Prosperous Adventurer", "Economy", "Hold at least 50 gold in your wallet.", "guild_economy", "wallet", 5000],
	["wealthy_adventurer", "Wealthy Adventurer", "Economy", "Hold at least 100 gold in your wallet.", "guild_economy", "wallet", 10000],
	["village_magnate", "Village Magnate", "Economy", "Hold at least 500 gold in your wallet.", "guild_economy", "wallet", 50000],
	["party_commander", "Party Commander", "Expedition", "Create a second valid, nonempty party.", "guild_party", "second_party", 1],
	["expedition_leader", "Expedition Leader", "Expedition", "Deploy at least 10 adventurers including player.", "banner", "deployed_max", 10],
	["grand_expedition", "Grand Expedition", "Expedition", "Deploy 20 adventurers including player.", "banner", "deployed_max", 20],
	["scout_discovery_1", "Scout's Discovery I", "Expedition", "AI parties discover 10 boss chambers.", "map", "ai_discoveries", 10],
	["scout_discovery_2", "Scout's Discovery II", "Expedition", "AI parties discover 50 boss chambers.", "map", "ai_discoveries", 50],
	["scout_discovery_3", "Scout's Discovery III", "Expedition", "AI parties discover 100 boss chambers.", "map", "ai_discoveries", 100],
	["combined_forces_1", "Combined Forces I", "Expedition", "Defeat 10 bosses with multiple parties participating.", "sword", "joint_bosses", 10],
	["combined_forces_2", "Combined Forces II", "Expedition", "Defeat 50 bosses with multiple parties participating.", "sword", "joint_bosses", 50],
	["combined_forces_3", "Combined Forces III", "Expedition", "Defeat 100 bosses with multiple parties participating.", "sword", "joint_bosses", 100],
	["nobody_left_behind_1", "Nobody Left Behind I", "Expedition", "Complete a full expedition of at least 10 characters without casualties.", "shield", "survival_10", 1],
	["nobody_left_behind_2", "Nobody Left Behind II", "Expedition", "Complete a full expedition of 20 characters without casualties.", "shield", "survival_20", 1],
	["master_commander", "Master Commander", "Expedition", "Complete 50 full expeditions of 20 characters without casualties.", "crown", "survival_20", 50],
	["equipment_dealer_1", "Equipment Dealer I", "Economy", "Sell 50 equipment items.", "armor", "equipment_sales", 50],
	["equipment_dealer_2", "Equipment Dealer II", "Economy", "Sell 250 equipment items.", "armor", "equipment_sales", 250],
	["equipment_dealer_3", "Equipment Dealer III", "Economy", "Sell 1,000 equipment items.", "armor", "equipment_sales", 1000],
	["trophy_merchant_1", "Trophy Merchant I", "Economy", "Sell 100 monster materials.", "guild_economy", "trophy_sales", 100],
	["trophy_merchant_2", "Trophy Merchant II", "Economy", "Sell 500 monster materials.", "guild_economy", "trophy_sales", 500],
	["trophy_merchant_3", "Trophy Merchant III", "Economy", "Sell 2,500 monster materials.", "guild_economy", "trophy_sales", 2500],
]


# Family label, gallery icon, and existing member IDs in display order.
const FAMILIES := [
	["Monster Hunter", "guild_combat", ["monster_hunter_1", "monster_hunter_2", "monster_hunter_3",
		"monster_hunter_4", "monster_hunter_5"]],
	["Boss Hunter", "crown", ["boss_hunter_1", "boss_hunter_2", "boss_hunter_3"]],
	["Corruption Hunter", "rune", ["corruption_hunter_1", "corruption_hunter_2", "corruption_hunter_3"]],
	["Floor Explorer", "map", ["floor_explorer_1", "floor_explorer_2", "floor_explorer_3", "floor_explorer_4"]],
	["Veteran Raider", "crest", ["veteran_raider_1", "veteran_raider_2", "veteran_raider_3"]],
	["Timed Raids", "hourglass", ["against_clock", "swift_descent", "lightning_conquest"]],
	["Safe Return", "scroll", ["safe_return_1", "safe_return_2"]],
	["Character Level", "guild_progress", ["Level 10", "rising_adventurer", "seasoned_adventurer",
		"elite_adventurer", "beyond_limits_1", "beyond_limits_2", "beyond_limits_3"]],
	["Guild Quest Milestones", "book", ["guild_regular", "guild_veteran", "guild_legend"]],
	["Upgrade Milestones", "hammer", ["first_upgrade", "improving_arsenal", "refined_arsenal", "Masterwork +10"]],
	["Forged Veteran", "guild_equipment", ["forged_veteran_1", "forged_veteran_2"]],
	["Gear Collector", "armor", ["gear_collector_1", "gear_collector_2", "gear_collector_3"]],
	["Reliable Allies", "banner", ["reliable_allies_1", "reliable_allies_2"]],
	["Full Formation", "guild_party", ["united_we_stand", "full_formation_1", "full_formation_2"]],
	["Lifesaver", "feather", ["lifesaver_1", "lifesaver_2"]],
	["Shop Purchases", "pack", ["first_purchase", "merchant_friend_1", "merchant_friend_2"]],
	["Shop Sales", "coin", ["first_sale", "trader_1", "trader_2"]],
	["Wallet Milestones", "guild_economy", ["growing_fortune", "prosperous_adventurer",
		"wealthy_adventurer", "village_magnate"]],
	["Scout’s Discovery", "map", ["scout_discovery_1", "scout_discovery_2", "scout_discovery_3"]],
	["Combined Forces", "sword", ["combined_forces_1", "combined_forces_2", "combined_forces_3"]],
	["Nobody Left Behind", "shield", ["nobody_left_behind_1", "nobody_left_behind_2"]],
	["Equipment Dealer", "armor", ["equipment_dealer_1", "equipment_dealer_2", "equipment_dealer_3"]],
	["Trophy Merchant", "guild_economy", ["trophy_merchant_1", "trophy_merchant_2", "trophy_merchant_3"]]
]

# Integer bronze, unspent attribute points, optional inventory item and quantity.
const REWARDS := {
	"First Kill": [30, 0],
	"monster_hunter_1": [20, 0],
	"monster_hunter_2": [100, 0],
	"monster_hunter_3": [300, 0],
	"monster_hunter_4": [1000, 0],
	"monster_hunter_5": [2500, 5],
	"boss_hunter_1": [200, 0],
	"boss_hunter_2": [1300, 0],
	"boss_hunter_3": [2500, 5],
	"corruption_hunter_1": [200, 0],
	"corruption_hunter_2": [800, 0],
	"corruption_hunter_3": [2000, 5],
	"First Clear": [200, 0],
	"floor_explorer_1": [100, 0],
	"floor_explorer_2": [500, 0],
	"floor_explorer_3": [1000, 0],
	"floor_explorer_4": [5000, 0],
	"veteran_raider_1": [500, 0],
	"veteran_raider_2": [1500, 0],
	"veteran_raider_3": [6000, 10],
	"against_clock": [300, 0],
	"swift_descent": [700, 0],
	"lightning_conquest": [1200, 0],
	"safe_return_1": [0, 0, "Scroll of Return", 1],
	"safe_return_2": [0, 0, "Scroll of Return", 3],
	"Level 10": [50, 0],
	"rising_adventurer": [100, 2],
	"seasoned_adventurer": [300, 3],
	"elite_adventurer": [1000, 5],
	"beyond_limits_1": [2500, 10],
	"beyond_limits_2": [5000, 15],
	"beyond_limits_3": [10000, 25],
	"guild_regular": [200, 0],
	"guild_veteran": [1000, 0],
	"guild_legend": [2500, 0],
	"Masterwork +10": [1500, 0],
	"Mythic Find": [1000, 0],
	"first_upgrade": [10, 0],
	"improving_arsenal": [50, 0],
	"refined_arsenal": [200, 0],
	"forged_veteran_1": [500, 0],
	"forged_veteran_2": [2000, 0],
	"gear_collector_1": [50, 0],
	"gear_collector_2": [200, 0],
	"gear_collector_3": [1000, 0],
	"Party Intact": [300, 0],
	"Full Party": [50, 0],
	"first_companion": [20, 0],
	"reliable_allies_1": [500, 0],
	"reliable_allies_2": [2500, 0],
	"united_we_stand": [300, 0],
	"full_formation_1": [800, 0],
	"full_formation_2": [2000, 0],
	"lifesaver_1": [0, 0, "Phoenix Feather", 1],
	"lifesaver_2": [0, 0, "Phoenix Feather", 3],
	"first_purchase": [10, 0],
	"first_sale": [10, 0],
	"merchant_friend_1": [20, 0],
	"merchant_friend_2": [200, 0],
	"trader_1": [20, 0],
	"trader_2": [200, 0],
	"growing_fortune": [0, 0, "Medium Healing Potion", 5],
	"prosperous_adventurer": [0, 0, "Large Healing Potion", 5],
	"wealthy_adventurer": [0, 0, "Superior Healing Potion", 5],
	"village_magnate": [0, 0, "Elixir of Recovery", 3],
	"party_commander": [100, 0],
	"expedition_leader": [300, 0],
	"grand_expedition": [1000, 0],
	"scout_discovery_1": [200, 0],
	"scout_discovery_2": [1000, 0],
	"scout_discovery_3": [2000, 0],
	"combined_forces_1": [500, 0],
	"combined_forces_2": [2000, 0],
	"combined_forces_3": [4000, 0],
	"nobody_left_behind_1": [500, 0],
	"nobody_left_behind_2": [1500, 0],
	"master_commander": [10000, 15],
	"equipment_dealer_1": [100, 0],
	"equipment_dealer_2": [500, 0],
	"equipment_dealer_3": [1500, 0],
	"trophy_merchant_1": [100, 0],
	"trophy_merchant_2": [500, 0],
	"trophy_merchant_3": [1500, 0],
}

static func claimed(slot: Dictionary, id: String) -> bool:
	return slot.get("achievement_claims", {}).has(id)

static func claim(slot: Dictionary, id: String) -> bool:
	if not slot.raid.is_empty() or id not in slot.achievements or claimed(slot, id) or not REWARDS.has(id):
		return false
	var reward: Array = REWARDS[id]
	if slot.bronze > 9223372036854775807 - reward[0] or slot.points > 9223372036854775807 - reward[1]:
		return false
	if reward.size() == 4:
		var owned: int = slot.items.get(reward[2], 0)
		if owned > 9223372036854775807 - reward[3]:
			return false
		slot.items[reward[2]] = owned + reward[3]
	slot.bronze += reward[0]
	slot.points += reward[1]
	if not slot.has("achievement_claims"):
		slot.achievement_claims = {}
	slot.achievement_claims[id] = true
	return true

static func gallery_groups() -> Array[Dictionary]:
	var family_by_id := {}
	for family in FAMILIES:
		var group := {"label": family[0], "icon": family[1], "members": family[2].map(find)}
		for id in family[2]:
			family_by_id[id] = group
	var groups: Array[Dictionary] = []
	var shown := {}
	for entry in ENTRIES:
		var id: String = entry[0]
		if not family_by_id.has(id):
			groups.append({"label": entry[1], "icon": entry[4], "members": [entry]})
			continue
		var family: Dictionary = family_by_id[id]
		if not shown.has(family.label):
			shown[family.label] = true
			groups.append(family)
	return groups

static func next_tier(members: Array, earned: Array) -> Array:
	for member in members:
		if member[0] not in earned:
			return member
	return members.back()

static func seed_legacy(slot: Dictionary) -> void:
	if slot.get("achievement_stats") is Dictionary:
		if not slot.achievement_stats.has("raid_15") and slot.last_result.get("outcome") == "Clear" and slot.last_result.get("seconds", INF) <= 900.0:
			slot.achievement_stats.raid_15 = 1
		if not slot.get("achievement_dates") is Dictionary:
			slot.achievement_dates = {}
		return
	# Cleared raids prove five boss and floor clears apiece. Current gear and contracts
	# provide conservative lower bounds for counters the old saves did not retain.
	var gear: Array = slot.gear + slot.overflow
	var upgrade_steps := 0
	var best := 0
	for item in gear:
		var upgrade: int = item.get("upgrade", 0)
		upgrade_steps += upgrade
		best = maxi(best, upgrade)
	var last: Dictionary = slot.last_result
	var partial: int = last.get("bosses", 0) if last.get("outcome") in ["Extracted", "Defeat"] else 0
	var confirmed_floors: int = slot.clears * 5 + slot.raid.get("bosses", 0) + partial
	var last_clear: bool = last.get("outcome") == "Clear"
	var last_seconds: float = last.get("seconds", INF)
	slot.achievement_stats = {
		"best_upgrade": best, "upgrades": upgrade_steps, "gear_found": gear.size(),
		"hires": slot.contracts.size(), "floors": confirmed_floors, "bosses": confirmed_floors,
		"raid_25": int(last_clear and last_seconds <= 1500.0),
		"raid_20": int(last_clear and last_seconds <= 1200.0),
		"extracts": int(last.get("outcome") == "Extracted"),
		"rescues": last.get("rescued", []).size(),
		"quest_claims": slot.get("quests", []).filter(func(quest): return quest.get("claimed", false)).size()
	}
	slot.achievement_dates = {}

static func add(slot: Dictionary, metric: String, amount: int = 1) -> void:
	seed_legacy(slot)
	slot.achievement_stats[metric] = slot.achievement_stats.get(metric, 0) + amount

static func record_upgrade(slot: Dictionary, step: int) -> void:
	add(slot, "upgrades")
	slot.achievement_stats.best_upgrade = maxi(slot.achievement_stats.best_upgrade, step)

static func record_raid(slot: Dictionary, raid: Dictionary, outcome: String) -> void:
	if outcome == "Extracted":
		add(slot, "extracts")
	if outcome != "Clear":
		return
	var seconds: float = raid.total + raid.elapsed
	if seconds <= 1500.0:
		add(slot, "raid_25")
	if seconds <= 1200.0:
		add(slot, "raid_20")
	if seconds <= 900.0:
		add(slot, "raid_15")
	var deployed: Array = raid.get("deployed_companions", [])
	var active_deployed: int = slot.contracts.filter(func(entry):
		return entry.id in deployed and entry.down <= 0.0 and entry.hp > 0.0).size()
	if not deployed.is_empty() and active_deployed == deployed.size():
		if deployed.size() >= 9:
			add(slot, "survival_10")
		if deployed.size() == 19:
			add(slot, "survival_20")
	var starting: Array = raid.get("starting_companions", [])
	var active := 0
	for contract in slot.contracts:
		if contract.id in starting and contract.down <= 0.0 and contract.hp > 0.0:
			active += 1
	if active == 4 and starting.size() == 4:
		add(slot, "full_survival")

static func record_company(slot: Dictionary, raid: Dictionary) -> void:
	if slot.contracts.any(func(contract): return contract.id in raid.get("starting_companions", [])):
		add(slot, "ally_raids")

static func progress(slot: Dictionary, entry: Array) -> int:
	if entry[0] in slot.achievements:
		return entry[6]
	match entry[5]:
		"kills": return slot.kills
		"clears": return slot.clears
		"level": return slot.level
		"wallet": return slot.bronze
		"party_size": return mini(4, slot.get("party_assignments", {}).get("main", slot.contracts).size())
		_: return slot.get("achievement_stats", {}).get(entry[5], 0)

static func evaluate(slot: Dictionary, timestamp: int = 0) -> void:
	for entry in ENTRIES:
		# The existing event hooks own all seven original unlocks.
		if entry[0] != entry[1] and entry[0] not in slot.achievements and progress(slot, entry) >= entry[6]:
			slot.achievements.append(entry[0])
			if timestamp > 0:
				slot.achievement_dates[entry[0]] = timestamp

static func find(id: String) -> Array:
	for entry in ENTRIES:
		if entry[0] == id:
			return entry
	return []
