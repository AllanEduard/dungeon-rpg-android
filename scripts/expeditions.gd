extends RefCounted

const Achievements = preload("res://scripts/achievements.gd")
const MAX_PARTIES := 4
const PARTY_SIZE := 5
const MAIN := "main"
const MAIN_NAME := "Vanguard"
const MAX_NAME_LENGTH := 24
const COLORS := [Color("#75c5f4"), Color("#a0df91"), Color("#f6cd69"), Color("#cf9bf4")]
const COMMANDS := ["Explore", "Rally", "Hold", "Follow", "Retreat", "Engage"]
const REINFORCEMENTS := {
	"Maren": "Warrior", "Niall": "Guardian", "Orla": "Assassin", "Perrin": "Marksman",
	"Rhea": "Mage", "Soren": "Cleric", "Tess": "Warrior",
	"Una": "Guardian", "Valea": "Marksman", "Wren": "Mage", "Yara": "Cleric", "Zev": "Assassin"
}

static var name_edges := RegEx.create_from_string("(*UCP)(^\\s+|\\s+$)")

static func normalize(slot: Dictionary) -> void:
	if not slot.has("party_assignments"):
		slot.party_assignments = {MAIN: slot.contracts.slice(0, PARTY_SIZE - 1).map(func(entry): return entry.id)}
	if not slot.has("expedition_parties"):
		slot.expedition_parties = {}
	var valid := {}
	for entry in slot.contracts:
		valid[entry.id] = true
	var assigned := {}
	for id in [MAIN] + slot.expedition_parties.keys():
		var cleaned: Array = []
		for member in slot.party_assignments.get(id, []):
			if valid.has(member) and not assigned.has(member) and cleaned.size() < capacity(id):
				assigned[member] = true
				cleaned.append(member)
		slot.party_assignments[id] = cleaned
	for id in slot.party_assignments.keys():
		if id != MAIN and not slot.expedition_parties.has(id):
			slot.party_assignments.erase(id)
	for id in slot.expedition_parties:
		var members: Array = slot.party_assignments[id]
		var group: Dictionary = slot.expedition_parties[id]
		if members.is_empty():
			group.deploy = false
		if group.leader not in members:
			group.leader = "" if members.is_empty() else members.front()

static func capacity(id: String) -> int:
	return PARTY_SIZE - int(id == MAIN)

static func available(slot: Dictionary, id: String) -> bool:
	return slot.contracts.any(func(entry): return entry.id == id and entry.hp > 0.0 and entry.down <= 0.0)

static func group_for(slot: Dictionary, id: String) -> String:
	for group in slot.party_assignments:
		if id in slot.party_assignments[group]:
			return group
	return ""

static func party_name(slot: Dictionary, id: String) -> String:
	if id == MAIN:
		return slot.get("main_party_name", MAIN_NAME)
	return slot.expedition_parties.get(id, {}).get("name", "")

static func clean_name(value: String) -> String:
	return name_edges.sub(value, "", true)

static func name_problem(slot: Dictionary, id: String, value: String) -> String:
	var trimmed := clean_name(value)
	if trimmed.is_empty():
		return "Enter a party name."
	if trimmed.length() > MAX_NAME_LENGTH:
		return "Use up to %d characters." % MAX_NAME_LENGTH
	for other in [MAIN] + slot.expedition_parties.keys():
		if other != id and clean_name(party_name(slot, other)).nocasecmp_to(trimmed) == 0:
			return "Another party already uses this name."
	return ""

static func rename(slot: Dictionary, id: String, value: String) -> bool:
	if not slot.raid.is_empty() or (id != MAIN and not slot.expedition_parties.has(id)):
		return false
	if not name_problem(slot, id, value).is_empty():
		return false
	if id == MAIN:
		slot.main_party_name = clean_name(value)
	else:
		slot.expedition_parties[id].name = clean_name(value)
	return true

static func create(slot: Dictionary, name: String) -> bool:
	if not slot.raid.is_empty() or not name_problem(slot, "", name).is_empty():
		return false
	var id := "party-%d" % slot.revision
	if slot.expedition_parties.has(id):
		return false
	slot.expedition_parties[id] = {"name": clean_name(name), "leader": "", "deploy": false}
	slot.party_assignments[id] = []
	return true

static func assign(slot: Dictionary, member: String, to: String) -> bool:
	if not slot.raid.is_empty() or not available(slot, member):
		return false
	var origin := group_for(slot, member)
	if origin == to or (not to.is_empty() and (not slot.party_assignments.has(to) or slot.party_assignments[to].size() >= capacity(to))):
		return false
	if not origin.is_empty():
		slot.party_assignments[origin].erase(member)
	if not to.is_empty():
		slot.party_assignments[to].append(member)
	normalize(slot)
	if not to.is_empty() and to != MAIN:
		slot.achievement_stats.second_party = 1
	if slot.party_assignments[MAIN].size() == 4:
		if "Full Party" not in slot.achievements:
			slot.achievements.append("Full Party")
	return true

static func deploy(slot: Dictionary, id: String) -> bool:
	if not slot.raid.is_empty() or not slot.expedition_parties.has(id):
		return false
	var group: Dictionary = slot.expedition_parties[id]
	if not group.deploy:
		var selected: int = slot.expedition_parties.values().filter(func(entry): return entry.deploy).size()
		if selected >= MAX_PARTIES - 1 or slot.party_assignments[id].is_empty():
			return false
	group.deploy = not group.deploy
	return true

static func plan(slot: Dictionary) -> Dictionary:
	var groups := {}
	var ids: Array = [MAIN] + slot.expedition_parties.keys()
	for id in ids:
		var members: Array = slot.party_assignments[id].filter(func(member): return available(slot, member))
		if id == MAIN:
			groups[id] = {"name": party_name(slot, id), "leader": "", "members": members}
		elif groups.size() < MAX_PARTIES and slot.expedition_parties[id].deploy and not members.is_empty():
			var group: Dictionary = slot.expedition_parties[id]
			groups[id] = {"name": group.name, "leader": group.leader if group.leader in members else members.front(), "members": members}
	return groups

static func deployed(plan_groups: Dictionary) -> Array:
	var result := []
	for group in plan_groups.values():
		result.append_array(group.members)
	return result

static func active(slot: Dictionary, id: String) -> bool:
	return id in slot.raid.get("deployed_companions", slot.raid.get("starting_companions", []))

static func factors(size: int) -> Vector4:
	var extra := clampi(size, 1, MAX_PARTIES * PARTY_SIZE) - 1
	return Vector4(1.0 + 0.12 * extra, 1.0 + 0.08 * extra, 1.0 + 0.025 * extra, 1.0 + 0.20 * extra)
