extends RefCounted

const Catalog = preload("res://scripts/achievements.gd")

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
	for entry in Catalog.ENTRIES:
		# The existing event hooks own all seven original unlocks.
		if entry[0] != entry[1] and entry[0] not in slot.achievements and progress(slot, entry) >= entry[6]:
			slot.achievements.append(entry[0])
			if timestamp > 0:
				slot.achievement_dates[entry[0]] = timestamp

static func claimed(slot: Dictionary, id: String) -> bool:
	return slot.get("achievement_claims", {}).has(id)

static func claim(slot: Dictionary, id: String) -> bool:
	if not slot.raid.is_empty() or id not in slot.achievements or claimed(slot, id) or not Catalog.REWARDS.has(id):
		return false
	var reward: Array = Catalog.REWARDS[id]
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
