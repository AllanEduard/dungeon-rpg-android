extends RefCounted

const Rules = preload("res://scripts/rules.gd")
const Maze = preload("res://scripts/maze.gd")
const CHANCE := 0.30
const KINDS := ["Guarded Treasure", "Cursed Altar", "Abandoned Supply Cache"]
const SUPPLIES := ["Small Healing Potion", "Stamina Potion", "Medium Healing Potion", "Antidote", "Large Healing Potion"]
const GUARDED_GEAR_CHANCE := 0.18
const ALTAR_GEAR_CHANCE := 0.32

var game
var kind := ""
var position := Vector2.ZERO
var room_position := Vector2.ZERO
var guards: Array[int] = []
var active := false

func _init(owner) -> void:
	game = owner

func prepare() -> void:
	kind = ""
	active = false
	guards.clear()
	var raid: Dictionary = game.slot.raid
	var rng := RandomNumberGenerator.new()
	rng.seed = raid.seed ^ (99877 + raid.floor * 7919)
	if rng.randf() >= CHANCE:
		return
	var candidates: Array[Vector2i] = []
	for room in game.maze.rooms:
		if room == game.maze.entrance or room == game.maze.boss:
			continue
		var center := Maze.center_at(room)
		if game.chests.has(center + Vector2(Maze.TILE, 0)):
			continue
		if game.enemies.any(func(enemy): return enemy.origin == center):
			continue
		candidates.append(room)
	if candidates.is_empty():
		return
	var room := candidates[rng.randi_range(0, candidates.size() - 1)]
	room_position = Maze.center_at(room)
	position = Maze.center_at(room + Vector2i.UP)
	kind = KINDS[rng.randi_range(0, KINDS.size() - 1)]
	if kind == "Guarded Treasure":
		start_guards()

func start_guards() -> void:
	if active:
		return
	active = true
	var count: int = 3 + floori(game.slot.raid.floor / 2.0)
	var offsets := [Vector2(-1, 0), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 1), Vector2(1, 1)]
	for index in count:
		var enemy: Dictionary = game.combat.spawn(room_position + offsets[index] * Maze.TILE, false, true, "guardian")
		guards.append(enemy.id)
		enemy.ranged = index == 1
		if kind == "Cursed Altar" and index == 0:
			enemy.elite = true
			enemy.base_hp *= 1.45
			enemy.attack *= 1.25
			enemy.defense *= 1.20

func claimed() -> bool:
	return game.slot.raid.get("encounter_claimed_floor", -1) == game.slot.raid.get("floor", -2)

func guarded() -> bool:
	return game.enemies.any(func(enemy): return guards.has(enemy.id))

func target() -> Dictionary:
	if kind.is_empty() or claimed() or game.pos.distance_to(position) >= 42.0 \
			or not game.maze.visible(game.pos, position):
		return {}
	var text: String
	match kind:
		"Guarded Treasure":
			text = "Guarded chest" if guarded() else "Open treasure"
		"Cursed Altar":
			text = "Cursed altar" if not active or guarded() else "Claim boon"
		_:
			text = "Open cache"
	return {"action": "encounter", "label": text}

func interact() -> void:
	if target().is_empty():
		return
	if guarded():
		game.notify_user("Defeat the guardians to unlock the reward.")
		return
	if kind == "Cursed Altar" and not active:
		game.ui.confirm_altar()
		return
	claim()

func activate_altar() -> void:
	if kind == "Cursed Altar" and not active and not target().is_empty():
		start_guards()
		game.notify_user("The altar summons its guardians.")

func claim() -> void:
	if target().is_empty() or guarded() or (kind == "Cursed Altar" and not active):
		return
	var candidate: Dictionary = game.slot.duplicate(true)
	var raid: Dictionary = candidate.raid
	raid.encounter_claimed_floor = raid.floor
	raid.last_activity = game.time()
	var reward_rng := RandomNumberGenerator.new()
	reward_rng.seed = raid.seed ^ (113413 + raid.floor * 3347)
	var reward := ""
	var amount := -1
	if kind == "Abandoned Supply Cache":
		reward = SUPPLIES[raid.floor]
		Rules.add(candidate.items, reward, 1)
		Rules.add(raid.materials, "Slime Gel", 1)
		reward += " and Slime Gel"
	else:
		var altar := kind == "Cursed Altar"
		var coins: int = (14 if altar else 10) + raid.floor * 5
		raid.coins += coins
		Rules.add(raid.materials, "Slime Gel", 2 if altar else 1)
		reward = "coins and Slime Gel"
		amount = coins
		var chance := ALTAR_GEAR_CHANCE if altar else GUARDED_GEAR_CHANCE
		if reward_rng.randf() < chance:
			game.combat.award_raid_gear(candidate, game.combat.multiplier(), "encounter", reward_rng, 0.18 if altar else 0.0)
			reward += " and gear"
	if game.commit(candidate):
		game.audio.play_sound("loot")
		game.notify_user("Recovered " + reward + ".", amount)
