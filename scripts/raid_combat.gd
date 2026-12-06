extends RefCounted

const Loot = preload("res://scripts/loot_rates.gd")
const RaidLoot = preload("res://scripts/raid_loot.gd")
var summon_reward_assigned := false

const Expeditions = preload("res://scripts/expeditions.gd")
const RPGArt = preload("res://scripts/rpg_art.gd")
const Items = preload("res://scripts/consumables.gd")

const Economy = preload("res://scripts/economy.gd")

const Rules = preload("res://scripts/rules.gd")
const Maze = preload("res://scripts/maze.gd")
const AchievementRules = preload("res://scripts/achievement_rules.gd")
const GuildRules = preload("res://scripts/guild.gd")
const Equipment = preload("res://scripts/equipment.gd")
const MarketRules = preload("res://scripts/market.gd")
const ATTACK_DELAY := 0.48
const DODGE_COST := 15.0
const BLOCK_COST := 10.0
const DODGE_COOLDOWN := 1.0
const SKILL_REACH_BONUS := 35.0
const FROST_RADIUS := 85.0
const FROST_SLOW_SECONDS := 3.0
const FROST_WINDUP := 0.10
const FROST_SPEED := 720.0
const FROST_FLIGHT_LIMIT := 0.52
const SKILL_VISUAL_DURATIONS := {"Taunt": 4.0, "Iron Defense": 5.0, "Shadow Step": 0.35}
const ACTIVE_RADIUS := 260.0
const ACTIVE_REFRESH := 0.16
const REINFORCEMENT_LIMIT := 5
const SKILL_DELAYS := {
	"Warrior": [8.0, 5.0], "Guardian": [10.0, 14.0], "Assassin": [8.0, 6.0],
	"Marksman": [5.0, 10.0], "Mage": [6.0, 10.0], "Cleric": [5.0, 12.0]
}
const RANGE := {"Marksman": 180.0, "Mage": 158.0, "Cleric": 130.0}
const RETREAT := {"Guardian": 0.20, "Warrior": 0.30, "Assassin": 0.35,
	"Marksman": 0.45, "Mage": 0.5, "Cleric": 0.55}

var game
var party := {}
var player := {}
var casting := ""
var cast_until := 0.0
var cast_started := 0.0
var cast_origin := Vector2.ZERO
var recovery_wave := -20.0
var last_attack_critical := false
var frost_projectiles: Array[Dictionary] = []
var stamina := 100.0
var serial := 0
var active_enemies: Array = []
var next_activation := -1.0
var boss_engaged := false
var groups := {}
var visited_rooms := {}
var party_rescue := {}
var pending_boss_alert := ""
var sight_tiles := {}

func _init(owner) -> void:
	game = owner
	reset()

func reset() -> void:
	player = _actor(Vector2.ZERO)
	party.clear()
	casting = ""
	cast_until = 0.0
	recovery_wave = -20.0
	stamina = 100.0
	serial = 0
	clear_floor()

func clear_floor() -> void:
	summon_reward_assigned = false
	game.view.clear_combat_visuals()
	frost_projectiles.clear()
	active_enemies.clear()
	boss_engaged = false
	groups.clear()
	visited_rooms.clear()
	party_rescue.clear()
	sight_tiles.clear()
	pending_boss_alert = ""
	next_activation = -1.0
	for actor in party.values() + [player]:
		for field in ["recovery", "visual_started", "visual_until", "walk_until", "hit_until", "skill_effects"]:
			actor.erase(field)
	recovery_wave = -20.0

func refresh_active_enemies() -> void:
	next_activation = game.active_time + ACTIVE_REFRESH
	var locations: Array[Vector2] = [game.pos]
	var bounds := Rect2(game.pos, Vector2.ZERO)
	for entry in game.slot.contracts:
		if entry.down <= 0.0 and party.has(entry.id):
			locations.append(party[entry.id].pos)
			bounds = bounds.expand(party[entry.id].pos)
	# Rect2 excludes the far edge; keep exact-radius targets for the distance check.
	bounds = bounds.grow(ACTIVE_RADIUS + 1.0)
	for enemy in active_enemies:
		enemy.active = false
	active_enemies.clear()
	for enemy in game.enemies:
		if not bounds.has_point(enemy.pos) or (enemy.boss and not boss_engaged):
			enemy.wind = 0.0
			continue
		for location in locations:
			if enemy.pos.distance_squared_to(location) <= ACTIVE_RADIUS * ACTIVE_RADIUS:
				enemy.active = true
				active_enemies.append(enemy)
				break
		if not enemy.active:
			enemy.wind = 0.0

func reinforcement_count() -> int:
	var total := 0
	for enemy in game.enemies:
		if enemy.role in ["summon", "reinforcement"]:
			total += 1
	return total

func reinforcement_spawn(position: Vector2, role: String) -> bool:
	if (not game.maze.can_stand(position) or position.distance_squared_to(game.pos) < 100.0 * 100.0
			or game.enemies.any(func(enemy): return enemy.pos.distance_squared_to(position) < 22.0 * 22.0)):
		return false
	for actor in party.values():
		if Vector2(actor.pos).distance_squared_to(position) < 52.0 * 52.0:
			return false
	var spawned := spawn(position, false, true, role)
	if role == "summon" and not summon_reward_assigned:
		spawned.reward_summon = true
		summon_reward_assigned = true
	next_activation = -1.0
	return true

func _actor(position: Vector2) -> Dictionary:
	return {"pos": position, "ready": [0.0, 0.0, 0.0], "guard": 0.0, "dodge": 0.0,
		"potion": 0.0, "slow": 0.0, "dot": 0.0, "dot_tick": 0.0,
		"retreat": false, "path": [], "goal": Vector2.ZERO, "plan": 0.0}

func place_party() -> void:
	var plan: Dictionary = game.slot.raid.get("groups", {})
	var previous := party.duplicate()
	party.clear()
	var used := 0
	for group_id in plan:
		var group: Dictionary = plan[group_id]
		if group_id != Expeditions.MAIN:
			groups[group_id] = {"name": group.name, "members": group.members, "leader": group.leader,
				"mode": "Explore", "status": "Exploring", "goal": game.pos, "room": Vector2i(-1, -1),
				"ready": used * 0.13, "index": used}
		for index in group.members.size():
			var id: String = group.members[index]
			if contract(game.slot, id).is_empty():
				continue
			var formation := [Vector2(-29, 24), Vector2(29, 24), Vector2(-42, 46), Vector2(42, 46)]
			var spawn_position: Vector2 = game.pos + (formation[index] if group_id == Expeditions.MAIN else Vector2((used % 5 - 2) * 27, (floori(used / 5.0) - 1) * 25))
			party[id] = previous.get(id, _actor(game.pos))
			party[id].pos = spawn_position if game.maze.can_stand(spawn_position) else game.pos
			party[id].path.clear()
			party[id].plan = 0.0
			party[id].group = group_id
			party[id].index = index
			used += 1
	visited_rooms[game.maze.entrance] = true

func command_groups(id: String, action_name: String, waypoint: Vector2 = Vector2.INF) -> void:
	if action_name not in Expeditions.COMMANDS:
		return
	for group_id in groups:
		if not id.is_empty() and group_id != id:
			continue
		var group: Dictionary = groups[group_id]
		group.mode = action_name
		group.waypoint = waypoint if waypoint.is_finite() and game.maze.can_stand(waypoint) and (
			boss_engaged or not game.maze.arena.has_point(Maze.tile_at(waypoint))) else Vector2.INF
		group.ready = 0.0
		group.room = Vector2i(-1, -1)
		if action_name == "Hold":
			group.goal = party.get(group.leader, {}).get("pos", game.pos)
		if action_name == "Rally":
			group.goal = game.pos

func observe(position: Vector2, id: String) -> void:
	var tile := Maze.tile_at(position)
	if sight_tiles.get(id) == tile:
		return
	sight_tiles[id] = tile
	for y in range(-4, 5):
		for x in range(-4, 5):
			var cell := tile + Vector2i(x, y)
			if x * x + y * y <= 16 and not game.revealed.has(cell) and game.maze.open.has(cell) and game.maze.visible(position, Maze.center_at(cell)):
				game.revealed[cell] = true

func discover_boss(group: Dictionary, staging: Vector2) -> void:
	if game.slot.raid.get("boss_discovered", -1) == game.slot.raid.floor or game.slot.raid.cleared or boss_engaged:
		return
	var next: Dictionary = game.slot.duplicate(true)
	next.raid.boss_discovered = next.raid.floor
	AchievementRules.add(next, "ai_discoveries")
	if game.commit(next):
		game.revealed[game.maze.boss] = true
		group.mode = "Hold"
		group.goal = staging
		group.room = Vector2i(-1, -1)
		group.status = "Holding"
		pending_boss_alert = group.name
		game.notify_user("%s located the boss chamber." % group.name)
		game.ui.present_boss_alert.call_deferred()

func choose_room(group: Dictionary, position: Vector2) -> void:
	var logic_grid: AStarGrid2D = game.maze.approach_grid
	var origin := Maze.tile_at(position)
	if logic_grid.is_point_solid(origin):
		return
	var nearest_room := Vector2i(-1, -1)
	var distance := INF
	var reservations := {}
	for other in groups.values():
		if other != group:
			reservations[other.room] = true
	for room in game.maze.rooms:
		if visited_rooms.has(room) or game.revealed.has(room) or reservations.has(room) or room == game.maze.boss:
			continue
		var offset: Vector2i = (room - origin).abs()
		if maxi(offset.x, offset.y) + 1 >= distance:
			continue
		var route := logic_grid.get_id_path(origin, room)
		if not route.is_empty() and route.size() < distance:
			distance = route.size()
			nearest_room = room
	if distance < INF:
		group.room = nearest_room
		group.goal = Maze.center_at(nearest_room)
	else:
		var staging: Array[Vector2i] = game.maze.staging_tiles()
		if not staging.is_empty():
			group.goal = Maze.center_at(staging[group.index % staging.size()])

func update_groups() -> void:
	var time: float = game.active_time
	if not boss_engaged and game.maze.arena.has_point(Maze.tile_at(game.pos)):
		boss_engaged = true
		next_activation = -1.0
	for group in groups.values():
		if group.ready > time:
			continue
		group.ready = time + 0.48 + group.index * 0.07
		var active: Array = group.members.filter(func(id):
			return party.has(id) and contract(game.slot, id).get("down", 1.0) <= 0.0)
		if active.is_empty():
			group.status = "Downed"
			continue
		if group.leader not in active:
			group.leader = active.front()
		var leader: Dictionary = party[group.leader]
		var position: Vector2 = leader.pos
		observe(position, group.leader)
		var staging: Array[Vector2i] = game.maze.staging_tiles()
		if not staging.is_empty() and not game.slot.raid.cleared and not boss_engaged:
			var entrance := Maze.center_at(staging.front())
			if position.distance_to(entrance) <= 120.0 and game.maze.visible(position, entrance):
				discover_boss(group, Maze.center_at(staging[group.index % staging.size()]))
		for id in active:
			var from: Vector2 = party[id].pos
			for chest in game.chests:
				if from.distance_squared_to(chest) < 34.0 * 34.0 and game.maze.visible(from, chest):
					game.open_chest(chest)
					break
		var threat := nearest(position, 135.0, boss_engaged and group.mode in ["Engage", "Rally", "Follow"])
		var aid := ""
		if game.slot.items.get(Items.FEATHER, 0) > 0:
			for id in group.members:
				if party.has(id) and contract(game.slot, id).get("down", 0.0) > 0.0:
					aid = id
					break
		if not aid.is_empty() and threat.is_empty() and group.mode != "Retreat":
			group.goal = party[aid].pos
			group.status = "Rescuing"
			if position.distance_to(group.goal) <= 47.0 and game.maze.visible(position, group.goal):
				var deadline: float = party_rescue.get(aid, time + Items.DEFINITIONS[Items.FEATHER].channel)
				party_rescue[aid] = deadline
				if time >= deadline:
					var next: Dictionary = game.slot.duplicate(true)
					var target := contract(next, aid)
					if Rules.rescue(next, target) and game.commit(next):
						recovery_effect(party[aid], target.hp, "revive")
					party_rescue.erase(aid)
			else:
				party_rescue.erase(aid)
			continue
		for id in group.members:
			party_rescue.erase(id)
		if not threat.is_empty() and group.mode != "Retreat":
			group.status = "In Combat"
			continue
		match group.mode:
			"Explore":
				group.status = "Exploring"
				if position.distance_to(group.goal) < 42.0 or group.room == Vector2i(-1, -1):
					if group.room != Vector2i(-1, -1):
						visited_rooms[group.room] = true
					choose_room(group, position)
			"Hold":
				group.status = "Holding"
			"Retreat":
				group.status = "Retreating"
				group.goal = Maze.center_at(game.maze.entrance)
			"Rally":
				group.status = "Holding" if position.distance_to(group.goal) < 40.0 else "Rallying"
				if group.get("waypoint", Vector2.INF).is_finite():
					group.goal = group.waypoint
				elif boss_engaged and not game.slot.raid.cleared:
					group.goal = Maze.center_at(game.maze.boss)
				elif game.slot.raid.get("boss_discovered", -1) == game.slot.raid.floor and not staging.is_empty():
					group.goal = Maze.center_at(staging[group.index % staging.size()])
			"Follow":
				group.status = "Following"
				group.goal = game.pos
			"Engage":
				group.status = "Engaging"
				if group.get("waypoint", Vector2.INF).is_finite():
					group.goal = group.waypoint
				else:
					group.goal = Maze.center_at(game.maze.boss) if boss_engaged and not game.slot.raid.cleared else game.pos

func spawn(position: Vector2, boss: bool, reinforcement: bool = false, role: String = "regular") -> Dictionary:
	var floor_details: Array = game.content.levels[game.slot.raid.floor]
	var species: String = floor_details[1] if boss else floor_details[2][game.rng.randi_range(0, floor_details[2].size() - 1)]
	var data: Array = [floor_details[3], floor_details[4], 12 + game.slot.raid.floor * 4, 100 * (game.slot.raid.floor + 1), floor_details[5] / 2.0, floor_details[5], floor_details[6]] if boss else game.content.enemies[species]
	var difficulty: float = pow(2.0, game.slot.raid.difficulty)
	var scaling := Expeditions.factors(game.slot.raid.party_size)
	serial += 1
	var enemy := {"id": serial, "pos": position, "species": species, "boss": boss, "reinforcement": reinforcement,
		"role": "boss" if boss else role, "ranged": false, "active": false, "alive": true, "patrol": false,
		"next_target": -1.0, "movement": Vector2.ZERO,
		"base_hp": data[0] * difficulty * (scaling.w if boss else scaling.y), "ratio": 1.0, "attack": data[1] * difficulty * (1.0 if boss else scaling.z),
		"defense": data[2] * difficulty, "xp": data[3], "low": int(data[4]), "high": int(data[5]),
		"material": data[6], "wind": 0.0, "ready": 0.0, "aim": position, "pattern": 0,
		"slow": 0.0, "taunt": "", "taunt_until": 0.0, "origin": position}
	game.enemies.append(enemy)
	return enemy

func multiplier() -> float:
	return game.frozen_corruption if game.slot.raid.cleared else Rules.corruption(game.slot.raid.elapsed)

func start_return() -> void:
	if game.world != "Dungeon" or game.save_blocked or not casting.is_empty():
		return
	if game.slot.items.get(Items.RETURN, 0) < 1:
		game.notify_user("A Scroll of Return is required.")
		return
	casting = "Return"
	cast_started = game.active_time
	cast_origin = game.pos
	cast_until = cast_started + Items.DEFINITIONS[Items.RETURN].channel
	game.notify_user("Channeling return. Stay still for 5 seconds.")

func rescue_target() -> Dictionary:
	for companion in game.slot.contracts:
		if can_rescue(companion):
			return companion
	return {}

func can_rescue(companion: Dictionary) -> bool:
	if companion.is_empty() or companion.down <= 0.0 or not party.has(companion.id):
		return false
	var position: Vector2 = party[companion.id].pos
	return game.pos.distance_squared_to(position) <= 52.0 * 52.0 and game.maze.visible(game.pos, position)

func cast_fraction() -> float:
	return clampf((game.active_time - cast_started) / maxf(0.01, cast_until - cast_started), 0.0, 1.0)

func immune_remaining(actor: Dictionary) -> float:
	return maxf(0.0, actor.get("immune_until", 0.0) - game.active_time)

func grant_immunity(actor: Dictionary) -> void:
	actor.immune_until = game.active_time + Items.IMMUNITY_SECONDS

func recovery_effect(actor: Dictionary, amount: float, effect: String) -> void:
	actor.recovery = {"start": game.active_time, "amount": maxi(0, roundi(amount)), "effect": effect}

func stairs_recovery(previous: Dictionary) -> void:
	recovery_wave = game.active_time
	grant_immunity(player)
	recovery_effect(player, game.slot.hp - previous.hp, "elixir")
	for ally in game.slot.contracts:
		if ally.down <= 0.0 and party.has(ally.id):
			var actor: Dictionary = party[ally.id]
			grant_immunity(actor)
			recovery_effect(actor, ally.hp - contract(previous, ally.id).get("hp", ally.hp), "elixir")
	game.audio.play_sound("loot")

func apply_feather(id: String) -> void:
	var next: Dictionary = game.slot.duplicate(true)
	var target := contract(next, id)
	if can_rescue(target) and Rules.rescue(next, target) and game.commit(next):
		party[id].potion = game.active_time + Items.POTION_COOLDOWN
		recovery_effect(party[id], target.hp, "revive")
		game.notify_user("%s revived." % id)
		game.audio.play_sound("loot")

func start_rescue() -> bool:
	var companion := rescue_target()
	if companion.is_empty() or not casting.is_empty():
		return false
	if game.slot.items.get(Items.FEATHER, 0) < 1:
		game.notify_user("A Phoenix Feather is required.")
		return true
	casting = companion.id
	cast_started = game.active_time
	cast_origin = game.pos
	cast_until = cast_started + Items.DEFINITIONS[Items.FEATHER].channel
	game.notify_user("Rescuing %s. Stay still for 3 seconds." % companion.id)
	return true

func stop_casting() -> void:
	if not casting.is_empty():
		casting = ""
		game.notify_user("Channel interrupted.")

func move_speed(base: float) -> float:
	if player.dodge > game.active_time:
		return base * 2.5
	if player.slow > game.active_time or player.dot > game.active_time:
		return base * 0.65
	return base

func action(name: String) -> void:
	var job: String = game.slot["class"]
	match name:
		"Dodge":
			if stamina >= DODGE_COST and game.active_time >= player.get("dodge_ready", 0.0):
				stamina -= DODGE_COST
				player.dodge = game.active_time + 0.20
				player.dodge_ready = game.active_time + DODGE_COOLDOWN
				var from: Vector2 = game.pos
				game.pos = game.move_actor(game.pos, game.facing * 12.0)
				game.view.push_fx("Dodge", from, game.pos)
				stop_casting()
		"Block":
			if job == "Guardian" and stamina >= BLOCK_COST:
				stamina -= BLOCK_COST
				player.guard = game.active_time + 1.0
				show_pose(player, 22, 0.28)
		"Potion":
			potion("", player)
		"Attack", "Skill 1", "Skill 2":
			var index: int = {"Attack": 0, "Skill 1": 1, "Skill 2": 2}[name]
			execute("", player, job, game.pos, index)

func potion(id: String, actor: Dictionary, requested: String = "") -> bool:
	if game.world != "Dungeon" or game.save_blocked or game.active_time < actor.potion:
		return false
	var target: Dictionary = game.slot if id.is_empty() else contract(game.slot, id)
	if target.is_empty() or target.get("down", 0.0) > 0.0:
		return false
	var maximum := Rules.max_hp(game.slot)
	for item in Items.HEALING:
		if not requested.is_empty() and item != requested:
			continue
		if target.hp >= maximum and (item != Items.SUPERIOR or requested.is_empty()):
			continue
		var reserved := 1 if not id.is_empty() and item == "Small Healing Potion" else 0
		if game.slot.items.get(item, 0) <= reserved:
			continue
		var next: Dictionary = game.slot.duplicate(true)
		target = next if id.is_empty() else contract(next, id)
		Rules.use(next, item)
		var old: float = target.hp
		target.hp = minf(maximum, target.hp + maximum * Items.DEFINITIONS[item].heal)
		if not game.commit(next):
			return false
		actor.potion = game.active_time + Items.POTION_COOLDOWN
		if Items.DEFINITIONS[item].get("immune", false):
			grant_immunity(actor)
		var shade: String = ["small", "medium", "large", "superior"][Items.HEALING.find(item)]
		recovery_effect(actor, target.hp - old, shade)
		game.audio.play_sound("loot")
		return true
	return false

func quick_item_problem(item: String) -> String:
	if game.slot.items.get(item, 0) <= 0:
		return "None in your pack."
	if Items.HEALING.has(item):
		if game.active_time < player.potion:
			return "Potion ready in %ds." % ceili(player.potion - game.active_time)
		if item != Items.SUPERIOR and game.slot.hp >= Rules.max_hp(game.slot):
			return "Health is full."
	elif item == Items.STAMINA and stamina >= Rules.max_stamina(game.slot):
		return "Stamina is full."
	elif item == Items.ANTIDOTE and player.dot <= game.active_time:
		return "You are not poisoned."
	elif item in [Items.RETURN, Items.FEATHER]:
		if not casting.is_empty():
			return "A channel is already active."
		if item == Items.FEATHER and rescue_target().is_empty():
			return "Move closer to a downed companion."
	return ""

func use_quick_item(item: String) -> bool:
	if not Rules.QUICK_ITEMS.has(item) or not quick_item_problem(item).is_empty():
		return false
	if Items.HEALING.has(item):
		return potion("", player, item)
	if item == Items.FEATHER:
		return start_rescue()
	if item == Items.RETURN:
		return false # The UI confirms extraction before starting its channel.
	return utility_item(item)

func utility_item(id: String) -> bool:
	var maximum: float = Rules.max_stamina(game.slot)
	if id not in [Items.STAMINA, Items.ANTIDOTE]:
		return false
	if (id == Items.STAMINA and stamina >= maximum) or (id == Items.ANTIDOTE and player.dot <= game.active_time):
		game.notify_user("No recovery needed.")
		return false
	var next: Dictionary = game.slot.duplicate(true)
	if not Rules.use(next, id) or not game.commit(next):
		return false
	if id == Items.STAMINA:
		stamina = minf(maximum, stamina + maximum * Items.DEFINITIONS[id].stamina)
		recovery_effect(player, 0.0, "stamina")
	else:
		player.dot = 0.0
		recovery_effect(player, 0.0, "antidote")
	return true

func contract(snapshot: Dictionary, id: String) -> Dictionary:
	for entry in snapshot.contracts:
		if entry.id == id:
			return entry
	return {}

func nearest(position: Vector2, reach: float, allow_boss: bool = true) -> Dictionary:
	var best := {}
	for enemy in game.enemies:
		if enemy.boss and not allow_boss:
			continue
		var distance: float = position.distance_squared_to(enemy.pos)
		if enemy.alive and distance <= reach * reach and game.maze.visible(position, enemy.pos):
			best = enemy
			reach = sqrt(distance)
	return best

func execute(id: String, actor: Dictionary, job: String, position: Vector2, index: int) -> bool:
	var time: float = game.active_time
	if time < actor.ready[index]:
		return false
	var reach: float = RANGE.get(job, 52.0)
	var allow_boss := id.is_empty() or boss_engaged
	var target := nearest(position, reach + (SKILL_REACH_BONUS if index > 0 else 0.0), allow_boss)
	var skill: String = "Attack" if index == 0 else game.content.classes[job][index - 1]
	var radius := 0.0
	var strength := 1.0
	var center := position
	var visual_target := position
	match skill:
		"Heal", "Holy Sanctuary":
			if not heal(position, 165.0, 0.30 if skill == "Heal" else 0.22, skill == "Holy Sanctuary", id):
				return false
		"Taunt":
			for enemy in game.enemies:
				if (not enemy.boss or allow_boss) and position.distance_to(enemy.pos) < 155 and game.maze.visible(position, enemy.pos):
					enemy.taunt = id
					enemy.taunt_until = time + 4.0
		"Iron Defense":
			actor.guard = time + 5.0
		"Shadow Step":
			var aim: Vector2 = game.facing if target.is_empty() else position.direction_to(target.pos)
			var moved: Vector2 = position
			for step in range(8):
				moved = ally_move(moved, aim * 9.0, allow_boss)
			if id.is_empty():
				game.pos = moved
			else:
				actor.pos = moved
			actor.dodge = time + 0.35
			visual_target = moved
		"Whirlwind":
			radius = 85.0
			strength = 1.3
		"Arrow Rain", "Fireball", "Frost Nova":
			if target.is_empty():
				return false
			center = target.pos
			radius = FROST_RADIUS if skill == "Frost Nova" else 64.0
			strength = 1.3 if skill == "Frost Nova" else 1.6
		"Piercing Arrow":
			if target.is_empty():
				return false
			strength = 1.5
		"Power Strike", "Fatal Strike":
			strength = 2.3
	var pose := 22 if skill in ["Taunt", "Iron Defense"] else 4 if job in ["Mage", "Cleric", "Marksman"] else 3
	show_pose(actor, pose, 0.38 if pose == 4 else 0.32 if pose == 22 else 0.24)
	if id.is_empty():
		actor.face = game.facing
	if not target.is_empty() and position.distance_squared_to(target.pos) > 1.0:
		actor.face = position.direction_to(target.pos)
	actor.ready[index] = time + (ATTACK_DELAY if index == 0 else SKILL_DELAYS[job][index - 1])
	if index > 0:
		mark_skill_effect(actor, index, SKILL_VISUAL_DURATIONS.get(skill, 0.40))
	if skill == "Frost Nova":
		var raw := attack_power(job, id.is_empty(), id) * strength
		var aim := position.direction_to(center)
		var at := position + aim * minf(10.0, position.distance_to(center) * 0.5)
		if not game.maze.visible(position, at):
			at = position
		frost_projectiles.append({"source": id, "target": target, "at": at, "aim": center,
			"started": time, "release": time + FROST_WINDUP, "end": time + FROST_WINDUP + FROST_FLIGHT_LIMIT,
			"raw": raw, "critical": last_attack_critical, "allow_boss": allow_boss})
		return true
	if skill not in ["Heal", "Holy Sanctuary"]:
		var key: String = {"Marksman": "Arrow", "Mage": "Bolt", "Cleric": "Bolt"}.get(job, "Melee") if skill == "Attack" else skill
		var destination := visual_target
		if skill == "Piercing Arrow":
			destination = position + position.direction_to(target.pos) * (reach + 65.0)
			# The trace ends at the first wall, like the existing line-of-sight test.
			for distance in range(8, int(reach + 65.0), 8):
				var check := position + position.direction_to(target.pos) * distance
				if not game.maze.open.has(Maze.tile_at(check)):
					destination = check
					break
		elif skill in ["Whirlwind", "Taunt", "Iron Defense"]:
			destination = position
		elif skill != "Shadow Step":
			var facing: Vector2 = actor.get("face", game.facing)
			destination = target.pos if not target.is_empty() else position + facing * (reach if key in ["Bolt", "Arrow"] else 31.0)
		game.view.push_fx(key, position, destination, 155.0 if skill == "Taunt" else radius,
			"impact" if not target.is_empty() else "")
	if skill in ["Heal", "Holy Sanctuary", "Taunt", "Iron Defense", "Shadow Step"]:
		return true
	var raw := attack_power(job, id.is_empty(), id) * strength
	var critical := last_attack_critical
	if radius > 0.0:
		hit_area(center, radius, raw, id, critical, allow_boss)
		return true
	if skill == "Piercing Arrow":
		var line_end: Vector2 = position + position.direction_to(target.pos) * (reach + 65.0)
		for enemy in game.enemies.duplicate():
			if game.world != "Dungeon" or game.save_blocked:
				break
			if enemy.boss and not allow_boss:
				continue
			if is_same(enemy, target) or (Geometry2D.get_closest_point_to_segment(enemy.pos, position, line_end).distance_to(enemy.pos) < 22.0
					and game.maze.visible(position, enemy.pos)):
				hit_enemy(enemy, raw, id, critical)
	elif not target.is_empty():
		hit_enemy(target, raw, id, critical)
	elif skill == "Attack" and id.is_empty():
		game.view.push_fx("Miss", position, position + game.facing * 24.0, 0.0, "Miss")
	return true

func mark_skill_effect(actor: Dictionary, index: int, seconds: float) -> void:
	if not actor.has("skill_effects"):
		actor.skill_effects = {}
	actor.skill_effects[index] = game.active_time + seconds

func hit_area(at: Vector2, radius: float, raw: float, source: String, critical: bool,
		allow_boss: bool, slow_seconds: float = 0.0) -> int:
	var count := 0
	for enemy in game.enemies.duplicate():
		if game.world != "Dungeon" or game.save_blocked:
			break
		if (enemy.boss and not allow_boss) or at.distance_squared_to(enemy.pos) > radius * radius:
			continue
		if not game.maze.visible(at, enemy.pos):
			continue
		if slow_seconds > 0.0:
			enemy.slow = game.active_time + slow_seconds
		hit_enemy(enemy, raw, source, critical)
		count += 1
	return count

func tick_frost_projectiles(delta: float) -> void:
	var time: float = game.active_time
	var index := 0
	while index < frost_projectiles.size() and game.world == "Dungeon" and not game.save_blocked:
		var projectile := frost_projectiles[index]
		if time < projectile.release:
			index += 1
			continue
		var at: Vector2 = projectile.at
		if projectile.target.alive and game.maze.visible(at, projectile.target.pos):
			projectile.aim = projectile.target.pos
		var aim: Vector2 = projectile.aim
		var step := FROST_SPEED * minf(delta, maxf(0.0, time - projectile.release))
		projectile.at = at.move_toward(aim, step)
		if projectile.at != aim and time < projectile.end:
			index += 1
			continue
		# Remove before damage to allow the final boss to end the raid safely.
		frost_projectiles.remove_at(index)
		var impact: Vector2 = projectile.at
		game.view.push_fx("Frost Nova", impact, impact, FROST_RADIUS)
		var affected := hit_area(impact, FROST_RADIUS, projectile.raw, projectile.source,
			projectile.critical, projectile.allow_boss, FROST_SLOW_SECONDS)
		if affected > 0 and projectile.source.is_empty() and game.world == "Dungeon":
			mark_skill_effect(player, 2, FROST_SLOW_SECONDS)

func player_skill_available(job: String) -> bool:
	if job in ["Mage", "Marksman"]:
		return not nearest(game.pos, RANGE[job] + SKILL_REACH_BONUS).is_empty()
	if job == "Cleric":
		return not wounded_allies(game.slot, game.pos, 165.0).is_empty()
	return true

func show_pose(actor: Dictionary, pose: int, duration: float) -> void:
	actor.visual = pose
	actor.visual_started = game.active_time
	actor.visual_until = game.active_time + duration

func base_attack(snapshot: Dictionary, job: String, is_player: bool, id: String = "") -> float:
	var scaling: String = {"Guardian": "DEF", "Assassin": "AGI", "Marksman": "AGI",
		"Mage": "INT", "Cleric": "VIT"}.get(job, "ATK")
	var equipment: Dictionary = snapshot.equipped if is_player else contract(snapshot, id).get("equipped", {})
	var invested: int = snapshot.attributes.get(scaling, 0) if is_player else (snapshot.level - 1) * 2
	var attack: float = 30.0 + (snapshot.level - 1) * 2.0 + 2.0 * invested
	attack += Equipment.equipped_bonus(snapshot, equipment, "ATK")
	if scaling != "ATK":
		attack += 2.0 * Equipment.equipped_bonus(snapshot, equipment, scaling)
	return attack

func attack_power(job: String, is_player: bool, id: String = "") -> float:
	var luck := Rules.attribute(game.slot, "LUK") if is_player else gear_contribution(game.slot, id, false, "LUK")
	last_attack_critical = game.rng.randf() < minf(0.6, 0.05 + luck * 0.003)
	return base_attack(game.slot, job, is_player, id) * (1.5 if last_attack_critical else 1.0)

func gear_contribution(snapshot: Dictionary, id: String, attack: bool, stat: String = "") -> int:
	if id.is_empty():
		return 0
	var equipped: Dictionary = contract(snapshot, id).get("equipped", {})
	return Equipment.equipped_bonus(snapshot, equipped, stat if not stat.is_empty() else ("ATK" if attack else "DEF"))

func defense_rating(snapshot: Dictionary) -> float:
	return 10.0 + Rules.attribute(snapshot, "DEF") + Rules.attribute(snapshot, "VIT")

func wounded_allies(snapshot: Dictionary, origin: Vector2, reach: float) -> Array:
	var maximum := Rules.max_hp(snapshot)
	var candidates: Array = []
	if origin.distance_to(game.pos) <= reach and snapshot.hp < maximum:
		candidates.append(snapshot)
	for entry in snapshot.contracts:
		if party.has(entry.id) and entry.down <= 0.0 and entry.hp < maximum and origin.distance_to(party[entry.id].pos) <= reach and game.maze.visible(origin, party[entry.id].pos):
			candidates.append(entry)
	return candidates

func heal(origin: Vector2, reach: float, portion: float, all: bool, source: String = "") -> bool:
	var next: Dictionary = game.slot.duplicate(true)
	var maximum := Rules.max_hp(next)
	var candidates := wounded_allies(next, origin, reach)
	if candidates.is_empty():
		return false
	candidates.sort_custom(func(a, b): return a.hp < b.hp)
	var healed := {}
	for entry in candidates:
		var old: float = entry.hp
		entry.hp = minf(maximum, entry.hp + maximum * portion)
		healed[entry.get("id", "")] = entry.hp - old
		if not all:
			break
	if not game.commit(next):
		return false
	if all:
		game.view.push_fx("Holy Sanctuary", origin, origin, reach)
	for id in healed:
		var actor: Dictionary = player if id.is_empty() else party[id]
		var recipient: Vector2 = game.pos if id.is_empty() else actor.pos
		recovery_effect(actor, healed[id], "sanctuary" if all else "heal")
		if not all:
			game.view.push_fx("Heal", origin, recipient, 20.0)
	if boss_engaged and game.maze.arena.grow(1).has_point(Maze.tile_at(origin)):
		for enemy in game.enemies:
			if enemy.boss and enemy.alive:
				register_contributor(enemy, source)
				break
	return true

func register_contributor(enemy: Dictionary, source: String) -> void:
	if not enemy.has("contributors"):
		enemy.contributors = {}
	enemy.contributors[source] = party.get(source, {}).get("group", Expeditions.MAIN)

func hit_enemy(enemy: Dictionary, raw: float, source: String = "", critical: bool = false) -> void:
	if game.save_blocked or game.slot.raid.is_empty() or not game.enemies.has(enemy):
		return
	if enemy.boss and not boss_engaged:
		if not source.is_empty():
			return
		boss_engaged = true
		next_activation = -1.0
	register_contributor(enemy, source)
	var scale := multiplier()
	if game.pos.distance_squared_to(enemy.pos) < 620.0 * 620.0:
		game.audio.play_sound("hit")
	var damage := maxf(1.0, roundf(raw * 100.0 / (100.0 + enemy.defense * scale)))
	game.view.push_fx("Critical" if critical else "Damage", enemy.pos, enemy.pos, 0.0, str(roundi(damage)))
	if enemy.ratio > damage / (enemy.base_hp * scale):
		enemy.hit_until = game.active_time + 0.20
		enemy.ratio -= damage / (enemy.base_hp * scale)
		return
	if enemy.reinforcement and enemy.role != "guardian":
		if enemy.get("reward_summon", false):
			var reward: Dictionary = game.slot.duplicate(true)
			award_raid_gear(reward, scale, str(enemy.id), game.rng, "guaranteed")
			complete_kill(reward, enemy, scale)
		else:
			remove_enemy(enemy)
		return
	var next: Dictionary = game.slot.duplicate(true)
	var raid: Dictionary = next.raid
	var minion: bool = enemy.role == "minion"
	if not enemy.reinforcement:
		var coin_roll: int = game.rng.randi_range(enemy.low, enemy.high)
		if enemy.boss:
			raid.coins += Economy.enemy_coins(coin_roll, raid.difficulty, scale)
		else:
			raid.coins += Economy.mob_coins(coin_roll, raid.difficulty, scale, minion, game.rng.randf())
	var xp_scale := 1.0 if enemy.boss else (0.45 if minion else 0.60)
	var experience := maxi(1, floori(enemy.xp * xp_scale * (1.0 + raid.difficulty * 0.35) * (1.0 + minf(1.0, 0.4 * (scale - 1.0)))))
	var participating := {}
	for id in enemy.contributors:
		participating[enemy.contributors[id]] = true
		if not id.is_empty():
			var entry := contract(next, id)
			if not entry.is_empty():
				entry.xp = entry.get("xp", 0) + experience
	# Main-party support keeps the existing shared player progression.
	if participating.has(Expeditions.MAIN):
		Rules.gain_xp(next, experience)
	if enemy.boss and participating.size() >= 2:
		AchievementRules.add(next, "joint_bosses")
	next.kills += 1
	raid.kills += 1
	Rules.achievement(next, "First Kill")
	var material_chance := Loot.BOSS_MATERIAL if enemy.boss else (Loot.MINION_MATERIAL if minion else Loot.REGULAR_MATERIAL)
	var gear_chance := Loot.BOSS_GEAR if enemy.boss else (Loot.MINION_GEAR if minion else Loot.REGULAR_GEAR)
	var loot_source := RaidLoot.BOSS if enemy.boss else RaidLoot.MONSTERS
	if not enemy.reinforcement and Loot.rolls(material_chance, game.rng):
		Rules.add(raid.materials, enemy.material, 1)
		RaidLoot.record_item(raid, loot_source, enemy.material)
	if enemy.role == "guardian":
		award_raid_gear(next, scale, str(enemy.id), game.rng, "guaranteed")
	elif not enemy.reinforcement and Loot.rolls(gear_chance, game.rng):
		award_raid_gear(next, scale, str(enemy.id), game.rng, "default" if enemy.boss or minion else "regular", loot_source)
	GuildRules.advance(next, "Kills")
	if scale > 1.0:
		GuildRules.advance(next, "Corruption")
		AchievementRules.add(next, "corrupted")
	if enemy.boss:
		GuildRules.advance(next, "Bosses")
		AchievementRules.add(next, "bosses")
		AchievementRules.add(next, "floors")
		raid.bosses += 1
		raid.cleared = true
	complete_kill(next, enemy, scale)

func award_raid_gear(next: Dictionary, scale: float, source: String,
		rng: RandomNumberGenerator, table: String = "default", loot_source: String = RaidLoot.MONSTERS) -> void:
	var raid: Dictionary = next.raid
	var required: int = raid.floor + 1 + raid.difficulty
	while rng.randf() < 0.18:
		required += 1
	var boost := minf(1.8, 1.0 + raid.floor * 0.12 + raid.difficulty * 0.2
		+ (scale - 1.0) * 0.2 + Rules.attribute(next, "LUK") * 0.01)
	var weights: Array = MarketRules.RARITY_WEIGHTS
	if table == "guaranteed":
		weights = Loot.GUARANTEED_WEIGHTS
		boost = 1.0
	elif table == "regular":
		weights = Loot.REGULAR_WEIGHTS
	var rarity := Loot.rarity(weights, boost, rng)
	var gear_id := "%s-%d-%s" % [raid.id, raid.floor, source]
	var gear := MarketRules.roll_gear(rng, required, rarity, next["class"], gear_id)
	if MarketRules.award_gear(next, gear):
		RaidLoot.record_gear(raid, loot_source, gear)
		if rarity == 5:
			Rules.achievement(next, "Mythic Find")

func remove_enemy(enemy: Dictionary) -> void:
	enemy.alive = false
	game.view.record_fall(enemy)
	game.enemies.erase(enemy)

func complete_kill(next: Dictionary, enemy: Dictionary, scale: float) -> void:
	next.raid.last_activity = game.time()
	var old_level: int = game.slot.level
	var loot := ""
	if next.raid.materials.get(enemy.material, 0) > game.slot.raid.materials.get(enemy.material, 0):
		loot = RPGArt.item_icon(enemy.material)
	if next.gear.size() + next.overflow.size() > game.slot.gear.size() + game.slot.overflow.size():
		loot = RPGArt.gear_art(next.overflow.back() if next.overflow.size() > game.slot.overflow.size() else next.gear.back())
	if loot.is_empty() and next.raid.coins > game.slot.raid.coins:
		loot = "bronze_coin"
	if game.commit(next):
		remove_enemy(enemy)
		if not loot.is_empty():
			game.view.push_fx("Loot", enemy.pos, enemy.pos, 18.0, loot)
		if next.level > old_level:
			game.view.push_fx("Level", game.pos, game.pos, 46.0)
		game.audio.play_sound("loot")
		if enemy.boss:
			game.frozen_corruption = scale
			game.notify_user("Dungeon cleared! Collect loot, then use the exit." if next.raid.floor == 4 else "Boss defeated. Find the stairs in the chamber.")
	else:
		game.lock_for_retry(func(): complete_kill(next, enemy, scale))

func tick(delta: float, moved: bool) -> void:
	stamina = minf(Rules.max_stamina(game.slot), stamina + delta * 9.0)
	if moved or (not casting.is_empty() and game.pos.distance_squared_to(cast_origin) > 0.25):
		stop_casting()
	var expired := PackedStringArray()
	for companion in game.slot.contracts:
		if party.has(companion.id) and companion.down > 0.0:
			if companion.down <= delta:
				expired.append(companion.id)
			else:
				companion.down -= delta
	if not expired.is_empty():
		expire_contracts(expired)
		if game.save_blocked:
			return
	if not casting.is_empty() and casting != "Return" and (not can_rescue(contract(game.slot, casting))
			or game.slot.items.get(Items.FEATHER, 0) <= 0):
		stop_casting()
	if not casting.is_empty() and game.active_time >= cast_until:
		var id := casting
		casting = ""
		if id == "Return":
			game.finish_raid("Extracted")
			if game.world != "Dungeon" or game.save_blocked:
				return
		else:
			apply_feather(id)
	if not game.slot.raid.cleared and game.slot.raid.elapsed >= game.next_spawn:
		game.next_spawn += 32.0
		if reinforcement_count() < REINFORCEMENT_LIMIT:
			for attempt in 9:
				var tile: Vector2i = game.maze.rooms[game.rng.randi_range(0, game.maze.rooms.size() - 1)]
				var location := Maze.center_at(tile)
				if tile in [game.maze.entrance, game.maze.boss] or location == game.encounter.room_position:
					continue
				var distance: float = game.pos.distance_to(location)
				if distance > 270.0 and distance < 620.0 and reinforcement_spawn(location, "reinforcement"):
					break
	tick_poison("", player)
	if game.world != "Dungeon" or game.save_blocked:
		return
	update_groups()
	if game.active_time >= next_activation:
		refresh_active_enemies()
	for enemy in active_enemies:
		if game.world != "Dungeon" or game.save_blocked:
			return
		if enemy.alive:
			enemy_tick(enemy, delta)
	if game.world != "Dungeon" or game.save_blocked:
		return
	tick_frost_projectiles(delta)
	if game.world != "Dungeon" or game.save_blocked:
		return
	# A heal, kill or down can replace the save snapshot mid-tick.
	var roster: Array = game.slot.contracts
	for entry in roster:
		var id: String = entry.id
		if not party.has(id):
			continue
		var companion: Dictionary = entry if is_same(roster, game.slot.contracts) else contract(game.slot, id)
		if not companion.is_empty() and companion.down <= 0.0:
			var before_poison: Dictionary = game.slot
			tick_poison(id, party[id])
			if not is_same(before_poison, game.slot):
				companion = contract(game.slot, id)
			if companion.get("down", 1.0) <= 0.0 and not game.save_blocked:
				ally_tick(companion, delta)
		if game.world != "Dungeon" or game.save_blocked:
			return

func expire_contracts(expired: PackedStringArray) -> void:
	var next: Dictionary = game.slot.duplicate(true)
	for id in expired:
		next.contracts.erase(contract(next, id))
	if game.commit(next):
		for id in expired:
			party.erase(id)
		game.notify_user("%s returned to the Guild." % ", ".join(expired))
	else:
		game.lock_for_retry(func(): expire_contracts(expired))

func enemy_tick(enemy: Dictionary, delta: float) -> void:
	var time: float = game.active_time
	if enemy.wind > 0.0:
		if time >= enemy.wind:
			enemy.wind = 0.0
			show_pose(enemy, 4 if enemy.ranged else 3, 0.24)
			resolve_strike(enemy)
		return
	if time >= enemy.next_target:
		enemy.next_target = time + 0.11 + (enemy.id % 7) * 0.017
		enemy_intent(enemy, time)
	if enemy.wind <= 0.0 and enemy.movement != Vector2.ZERO:
		var old: Vector2 = enemy.pos
		var speed := 63.0 if enemy.slow <= time else 34.0
		enemy.pos = game.move_actor(old, enemy.movement * speed * delta)
		mark_walk(enemy, old)

func enemy_intent(enemy: Dictionary, time: float) -> void:
	var position: Vector2 = enemy.pos
	var target: Vector2 = game.pos
	var id := ""
	var distance: float = position.distance_to(target)
	var limit := 238.0
	if distance > limit or not game.maze.visible(position, target):
		distance = INF
	for entry in game.slot.contracts:
		if entry.down > 0.0 or not party.has(entry.id) or (enemy.boss and not boss_engaged):
			continue
		var candidate: Vector2 = party[entry.id].pos
		var gap := position.distance_to(candidate)
		if gap < limit and (gap < distance or (enemy.taunt_until > time and entry.id == enemy.taunt)):
			if game.maze.visible(position, candidate):
				distance = gap
				target = candidate
				id = entry.id
	if enemy.taunt_until > time and enemy.taunt.is_empty() and position.distance_to(game.pos) < limit and game.maze.visible(position, game.pos):
		target = game.pos
		distance = position.distance_to(target)
		id = ""
	var reach := 156.0 if enemy.ranged else (66.0 if enemy.boss else 42.0)
	enemy.movement = Vector2.ZERO
	if distance < reach and time >= enemy.ready and (enemy.boss or has_attack_opening(id, time)):
		enemy.aim = target
		enemy.face = position.direction_to(target)
		enemy.target = id
		enemy.pattern += 1
		if enemy.boss and enemy.pattern % 3 == 0:
			enemy.aim = position
		enemy.wind_duration = 0.83 if enemy.boss else (0.70 if enemy.ranged else 0.45)
		enemy.wind = time + enemy.wind_duration
		enemy.ready = time + (2.6 if enemy.boss else (2.35 if enemy.ranged else 1.65))
		return
	var travel := Vector2.ZERO
	if enemy.ranged and distance < 67.0:
		travel = target.direction_to(position)
	elif distance > reach - 10.0 and distance < limit:
		travel = position.direction_to(target)
	elif is_inf(distance) and enemy.patrol:
		var phase: int = int(time * 0.40) + enemy.id
		var desired: Vector2 = enemy.origin + Vector2(Maze.DIRECTIONS[phase % 4]) * 23.0
		if position.distance_to(desired) > 7.0 and game.maze.visible(position, desired):
			travel = position.direction_to(desired) * 0.40
	if travel != Vector2.ZERO:
		for other in active_enemies:
			var delta: Vector2 = position - other.pos
			if not other.alive or other.id == enemy.id or delta.length_squared() >= 21.0 * 21.0:
				continue
			var push := delta.normalized() if not delta.is_zero_approx() else Vector2(1 if enemy.id % 2 == 0 else -1, 0)
			travel += push * 0.32
		enemy.movement = travel.limit_length()

func has_attack_opening(target: String, time: float) -> bool:
	var attacks := 0
	for other in active_enemies:
		if other.alive and not other.boss and other.wind > time and other.get("target", "") == target:
			attacks += 1
			if attacks >= 3:
				return false
	return true

func status_text(actor: Dictionary) -> PackedStringArray:
	var status := PackedStringArray()
	var immune := immune_remaining(actor)
	if immune > 0.0:
		status.append("Immune %ds" % ceili(immune))
	if actor.get("dot", 0.0) > game.active_time:
		status.append("Poisoned")
	if actor.get("slow", 0.0) > game.active_time:
		status.append("Slowed")
	if actor.get("guard", 0.0) > game.active_time:
		status.append("Guarded")
	return status

func shown_hp(actor: Dictionary, hp: float) -> float:
	var recovery: Dictionary = actor.get("recovery", {})
	if recovery.is_empty():
		return hp
	var fraction := clampf((game.active_time - recovery.start) / 0.48, 0.0, 1.0)
	return clampf(hp - float(recovery.amount) * (1.0 - fraction), 0.0, hp)

func strike_radius(enemy: Dictionary) -> float:
	return 96.0 if enemy.boss and enemy.pattern % 3 == 0 else (48.0 if enemy.boss else (22.0 if enemy.ranged else 30.0))

func resolve_strike(enemy: Dictionary) -> void:
	var radius := strike_radius(enemy)
	var visual := "Enemy strike"
	if enemy.ranged:
		visual = "Heavy shot" if enemy.species in ["Stone Golem", "Ogre", "Slime"] else "Enemy arrow"
	if enemy.ranged and game.slot.raid.floor == 1 and enemy.species in ["Giant Spider", "Spider Queen", "Slime"]:
		visual = "Venom"
	if enemy.boss and enemy.pattern % 3 == 0:
		visual = ["Boss pulse", "Venom burst", "Boss pulse", "Broken armor", "Summoning"][game.slot.raid.floor]
	game.view.push_fx(visual, enemy.pos, enemy.aim, radius)
	var raw: float = enemy.attack * multiplier() * (0.74 if enemy.ranged else 1.0)
	if game.pos.distance_to(enemy.aim) < radius and game.maze.visible(enemy.pos, game.pos):
		hurt("", player, raw)
		if game.world == "Dungeon" and not game.save_blocked:
			apply_venom(enemy, player)
	if game.world != "Dungeon" or game.save_blocked:
		return
	for entry in game.slot.contracts.duplicate():
		if not party.has(entry.id):
			continue
		var actor: Dictionary = party[entry.id]
		if entry.down <= 0.0 and actor.pos.distance_to(enemy.aim) < radius and game.maze.visible(enemy.pos, actor.pos):
			hurt(entry.id, actor, raw)
			apply_venom(enemy, actor)
		if game.save_blocked:
			return
	if enemy.boss and enemy.pattern % 3 == 0:
		match game.slot.raid.floor:
			0, 4:
				if reinforcement_count() < REINFORCEMENT_LIMIT:
					for direction in Maze.DIRECTIONS:
						var added: Vector2 = enemy.pos + Vector2(direction) * 112.0
						if game.maze.arena.has_point(Maze.tile_at(added)) and reinforcement_spawn(added, "summon"):
							game.view.push_fx("Summoning", added, added, 25.0)
							break
			1:
				if game.pos.distance_to(enemy.aim) < radius:
					player.slow = game.active_time + 4.0
			2:
				var from: Vector2 = enemy.pos
				enemy.pos = game.move_actor(enemy.pos, enemy.pos.direction_to(game.pos) * 20.0)
				game.view.push_fx("Charge", from, enemy.pos)
			3:
				enemy.defense = maxf(1.0, enemy.defense * 0.86)

func apply_venom(enemy: Dictionary, actor: Dictionary) -> void:
	if actor.dodge > game.active_time:
		return
	if game.slot.raid.floor == 1 and enemy.species in ["Giant Spider", "Spider Queen", "Slime"]:
		if actor.dot <= game.active_time:
			actor.dot_tick = game.active_time + 1.0
		actor.dot = game.active_time + 6.0

func tick_poison(id: String, actor: Dictionary) -> void:
	if actor.dot > game.active_time and actor.dot_tick <= game.active_time:
		actor.dot_tick += 1.0
		hurt(id, actor, 3.5 * multiplier())

func hurt(id: String, actor: Dictionary, raw: float) -> void:
	if actor.dodge > game.active_time:
		return
	var target: Dictionary = game.slot if id.is_empty() else contract(game.slot, id)
	if target.is_empty() or target.get("down", 0.0) > 0.0 or raw <= 0.0:
		return
	if immune_remaining(actor) > 0.0:
		actor.immune_impact = game.active_time + 0.30
		return
	if id.is_empty():
		stop_casting()
	var impact: Vector2 = game.pos if id.is_empty() else actor.pos
	var defense := defense_rating(game.slot) + gear_contribution(game.slot, id, false)
	var damage := maxf(1.0, roundf(raw * 100.0 / (100.0 + defense)))
	if actor.guard > game.active_time:
		damage *= 0.35
		game.view.push_fx("Blocked", impact, impact, 0.0, "Guard %d" % ceili(damage))
	else:
		game.view.push_fx("Damage", impact, impact, 0.0, str(ceili(damage)))
	if target.hp > damage:
		actor.hit_until = game.active_time + 0.18
		target.hp -= damage
		return
	if id.is_empty():
		game.finish_raid("Defeat")
		return
	var next: Dictionary = game.slot.duplicate(true)
	var downed := contract(next, id)
	downed.hp = 0.0
	downed.down = Rules.RESCUE
	commit_down(next, id)

func commit_down(next: Dictionary, id: String) -> void:
	next.raid.last_activity = game.time()
	if game.commit(next):
		game.notify_user("%s incapacitated. Rescue within 20s." % id)
	else:
		game.lock_for_retry(func(): commit_down(next, id))

func ally_tick(companion: Dictionary, delta: float) -> void:
	var actor: Dictionary = party[companion.id]
	var position: Vector2 = actor.pos
	var time: float = game.active_time
	var job: String = companion["class"]
	var group: Dictionary = groups.get(actor.group, {})
	var leader: Dictionary = party.get(group.get("leader", ""), {})
	var is_leader: bool = not group.is_empty() and group.leader == companion.id
	var anchor: Vector2 = game.pos if group.is_empty() else group.goal if is_leader else leader.get("pos", group.goal)
	var facing: Vector2 = game.facing if group.is_empty() else leader.get("face", Vector2.DOWN)
	var order: String = game.command if group.is_empty() else group.mode
	var target: Dictionary = actor.get("target_enemy", {})
	if time >= actor.get("target_due", 0.0) or (not target.is_empty() and not target.get("alive", false)):
		target = nearest(position, 230.0, boss_engaged)
		actor.target_enemy = target
		actor.target_due = time + 0.14 + actor.index * 0.022
	var reach: float = RANGE.get(job, 52.0)
	var adjacent := 0
	var danger := 0.0
	for enemy in active_enemies:
		if not enemy.alive:
			continue
		if position.distance_squared_to(enemy.pos) < 82.0 * 82.0:
			adjacent += 1
		if enemy.wind > time and position.distance_to(enemy.aim) < strike_radius(enemy) + 20.0:
			danger += enemy.attack * multiplier()
	var ratio: float = companion.hp / Rules.max_hp(game.slot)
	var threshold: float = RETREAT[job]
	var imminent: bool = immune_remaining(actor) <= 0.0 and danger >= companion.hp * 0.17
	var threatened: bool = reach > 100.0 and adjacent > 0
	actor.retreat = order == "Retreat" or imminent or threatened or adjacent > 2 or ratio <= threshold or (actor.retreat and ratio < threshold + 0.20 and not target.is_empty())
	if ratio < threshold + 0.18:
		potion(companion.id, actor)
	if job == "Cleric":
		if not heal_if_critical(companion, actor, position, 2):
			heal_if_critical(companion, actor, position, 1)
	if game.world != "Dungeon" or game.save_blocked:
		return
	if not target.is_empty() and not actor.retreat and position.distance_to(target.pos) <= reach + 12.0:
		if job != "Cleric":
			if not execute(companion.id, actor, job, position, 1):
				execute(companion.id, actor, job, position, 2)
		execute(companion.id, actor, job, position, 0)
	elif job == "Mage" and not actor.retreat and not target.is_empty() and position.distance_to(target.pos) <= reach + SKILL_REACH_BONUS:
		execute(companion.id, actor, job, position, 2)
	if game.world != "Dungeon" or game.save_blocked:
		return
	var position_index: int = actor.index
	var flank := [-30.0, 30.0, -53.0, 53.0]
	var lateral: Vector2 = facing.orthogonal() * float(flank[clampi(position_index, 0, 3)])
	var desired: Vector2 = anchor if is_leader else anchor - facing * (33.0 if position_index < 2 else 51.0) + lateral * (1.0 if group.is_empty() else 0.67)
	var regroup: bool = position.distance_squared_to(anchor) > 250.0 * 250.0
	if actor.retreat and (not regroup or is_leader) and order != "Retreat":
		desired = retreat_location(position, desired) if time >= actor.plan else actor.goal
	elif not regroup and not target.is_empty() and order in ["Follow", "Engage", "Explore", "Rally", "Hold"]:
		var gap: float = position.distance_to(target.pos)
		if reach > 100.0 and gap < reach * 0.57:
			desired = position + target.pos.direction_to(position) * 58.0 + lateral * 0.40
		elif gap > reach * 0.9 and (order in ["Engage", "Explore"] or gap < 145.0):
			desired = target.pos + target.pos.direction_to(position) * reach * 0.68 + lateral * 0.42
		elif gap <= reach:
			desired = position + lateral * 0.65
	elif order == "Defend" and job == "Guardian":
		desired = guarded_position(position, lateral)
	var speed := 135.0 if regroup or actor.retreat else 108.0
	if actor.dot > time or actor.slow > time:
		speed *= 0.65
	follow_path(actor, desired, delta, speed, boss_engaged or group.is_empty(), anchor)

func guarded_position(position: Vector2, lateral: Vector2) -> Vector2:
	var protect: Vector2 = game.pos
	var hp: float = game.slot.hp
	for ally in game.slot.contracts:
		if party.has(ally.id) and ally.down <= 0.0 and ally["class"] in ["Mage", "Marksman", "Cleric"] and ally.hp < hp:
			hp = ally.hp
			protect = party[ally.id].pos
	var threat := nearest(protect, 170.0)
	if not threat.is_empty() and position.distance_to(protect) < 220.0:
		return protect + protect.direction_to(threat.pos) * 30.0
	return game.pos + game.facing * 34.0 + lateral * 0.4

func heal_if_critical(companion: Dictionary, actor: Dictionary, position: Vector2, index: int) -> bool:
	var maximum := Rules.max_hp(game.slot)
	if game.slot.hp < maximum * 0.74 and position.distance_squared_to(game.pos) < 165.0 * 165.0:
		return execute(companion.id, actor, "Cleric", position, index)
	for other in game.slot.contracts:
		if party.has(other.id) and other.down <= 0.0 and other.hp < maximum * 0.74 and position.distance_squared_to(party[other.id].pos) < 165.0 * 165.0:
			return execute(companion.id, actor, "Cleric", position, index)
	return false

func retreat_location(origin: Vector2, regroup: Vector2) -> Vector2:
	var start := Maze.tile_at(origin)
	var best := origin
	var best_score := -INF
	for direction in Maze.DIRECTIONS:
		var straight := true
		for distance in range(1, 5):
			var tile: Vector2i = start + direction * distance
			if not game.maze.open.has(tile):
				straight = false
				continue
			# An unobstructed cardinal run is already a shortest path.
			var path_size := distance + 1
			if not straight:
				path_size = game.maze.grid.get_id_path(start, tile).size()
				if path_size == 0 or path_size > 7:
					continue
			var exits := 0
			for exit in Maze.DIRECTIONS:
				if game.maze.open.has(tile + exit):
					exits += 1
			var location := Maze.center_at(tile)
			var score := -location.distance_to(regroup) * 0.3 - path_size * 4.0 + exits * 9.0
			for enemy in active_enemies:
				var gap: float = location.distance_to(enemy.pos)
				score -= maxf(0.0, 152.0 - gap)
				if enemy.wind > game.active_time and location.distance_to(enemy.aim) < strike_radius(enemy) + 12.0:
					score -= 260.0
			for other in party.values():
				if other.pos != origin:
					score -= maxf(0.0, 31.0 - location.distance_to(other.pos))
			if score > best_score:
				best_score = score
				best = location
	return best

func ally_move(position: Vector2, offset: Vector2, allow_arena: bool) -> Vector2:
	var destination: Vector2 = game.move_actor(position, offset)
	if not allow_arena and game.maze.arena.has_point(Maze.tile_at(destination)):
		return position
	return destination

func follow_path(actor: Dictionary, target: Vector2, delta: float, speed: float,
		allow_arena: bool = true, fallback: Vector2 = Vector2.INF) -> void:
	var position: Vector2 = actor.pos
	var nav: AStarGrid2D = game.maze.grid if allow_arena else game.maze.approach_grid
	if position.distance_to(target) <= 10.0:
		return
	if game.active_time >= actor.plan:
		actor.plan = game.active_time + 0.35 + fposmod(position.x + position.y, 8.0) * 0.018
		actor.goal = target
		var from := Maze.tile_at(position)
		var to := Maze.tile_at(target)
		if not nav.is_in_boundsv(to) or nav.is_point_solid(to):
			target = fallback if fallback.is_finite() else game.pos
			to = Maze.tile_at(target)
		actor.path = nav.get_id_path(from, to) if nav.is_in_boundsv(from) and nav.is_in_boundsv(to) and not nav.is_point_solid(from) and not nav.is_point_solid(to) else []
		if not actor.path.is_empty():
			actor.path.pop_front()
	if not actor.path.is_empty():
		var waypoint := Maze.center_at(actor.path.front())
		actor.pos = ally_move(position, position.direction_to(waypoint) * minf(speed * delta, position.distance_to(waypoint)), allow_arena)
		if actor.pos.distance_to(waypoint) < 4.0:
			actor.path.pop_front()
	elif game.maze.visible(position, target):
		actor.pos = ally_move(position, position.direction_to(target) * minf(speed * delta, position.distance_to(target)), allow_arena)
	mark_walk(actor, position)

func mark_walk(actor: Dictionary, old: Vector2) -> void:
	var position: Vector2 = actor.pos
	if old.distance_squared_to(position) > 0.03:
		actor.face = old.direction_to(position)
		actor.walk_until = game.active_time + 0.10
