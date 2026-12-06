extends Node2D

const Expeditions = preload("res://scripts/expeditions.gd")
const Items = preload("res://scripts/consumables.gd")

const Economy = preload("res://scripts/economy.gd")
const RaidLoot = preload("res://scripts/raid_loot.gd")

const WearableMigration = preload("res://scripts/wearable_migration.gd")
const Rules = preload("res://scripts/rules.gd")
const Saves = preload("res://scripts/save_store.gd")
const Maze = preload("res://scripts/maze.gd")
const Shop = preload("res://scripts/market.gd")
const Combat = preload("res://scripts/raid_combat.gd")
const AchievementRules = preload("res://scripts/achievement_rules.gd")
const GuildRules = preload("res://scripts/guild.gd")
const Interface = preload("res://scripts/game_ui.gd")
const Layout = preload("res://scripts/world_layout.gd")
const World = preload("res://scripts/game_world.gd")
const Sound = preload("res://scripts/game_audio.gd")
const Encounter = preload("res://scripts/dungeon_encounter.gd")
const EXIT := Vector2(480, 455)
var NPC: Vector2:
	get:
		var counter: Rect2 = layout.counters[building]
		return Vector2(counter.get_center().x, counter.end.y)

var content: Dictionary
var layout := Layout.new()
var DOORS: Array[Vector2] = layout.doors
var GATE: Vector2 = layout.gate
var saves := Saves.new()
var slot := {}
var world := "Title"
var building := 0
var pos := Vector2(660, 385)
var respawn := Vector2(660, 385)
var facing := Vector2.DOWN
var walking := false
var camera := Camera2D.new()
var ui: CanvasLayer
var view: Node2D
var combat: RefCounted
var maze: DungeonMaze
var enemies: Array = []
var encounter := Encounter.new(self)
var chests: Array = []
var last_fog_position := Vector2.INF
var opened_chests: Array[Vector2] = []
var revealed := {}
var rng := RandomNumberGenerator.new()
var hud_elapsed := 0.0
var hud_world := ""
var active_time := 0.0
var last_journal := 0.0
var next_spawn := 0.0
var frozen_corruption := 1.0
var background := false
var direction := Vector2.ZERO
var blocked := false
var save_blocked := false
var message := ""
var message_amount := -1
var message_until := 0
var command := "Follow"
var teleport_until := 0
var retry_action := Callable()
var audio := Sound.new()

func _ready() -> void:
	content = Rules.load_content()
	add_child(audio)
	add_child(camera)
	frame_camera(1.0)
	camera.make_current()
	view = World.new(self)
	add_child(view)
	ui = Interface.new(self)
	add_child(ui)
	combat = Combat.new(self)
	rng.randomize()
	ui.title()
	ui.start_screen.splash()

func time() -> int:
	return Rules.now(slot, int(Time.get_unix_time_from_system()))

func notify_user(text: String, amount: int = -1) -> void:
	message = text
	message_amount = amount
	message_until = Time.get_ticks_msec() + 4200

func commit(candidate: Dictionary, announce: bool = true) -> bool:
	var voided: int = candidate.get("_gear_voided", 0)
	candidate.erase("_gear_voided")
	candidate.last_seen = Rules.now(candidate, int(Time.get_unix_time_from_system()))
	if candidate.has("buyback"):
		Shop.prune_buyback(candidate, Shop.window(candidate.last_seen))
	for id in candidate.get("restored_trophies", {}).keys():
		var remaining: int = candidate.items.get(id, 0)
		if remaining <= 0:
			candidate.restored_trophies.erase(id)
		else:
			candidate.restored_trophies[id] = mini(remaining, candidate.restored_trophies[id])
	Expeditions.normalize(candidate)
	AchievementRules.seed_legacy(candidate)
	AchievementRules.evaluate(candidate, candidate.last_seen if announce else 0)
	var earned: Array = []
	if announce and slot.get("slot") == candidate.slot:
		for id in candidate.achievements:
			if id not in slot.achievements:
				earned.append(id)
				candidate.achievement_dates[id] = candidate.last_seen
	if not saves.write(candidate):
		if voided > 0:
			candidate["_gear_voided"] = voided
		notify_user(saves.write_error)
		return false
	slot = candidate
	if voided > 0:
		notify_user("Equipment category full. %d reward(s) could not be received." % voided)
	if not earned.is_empty():
		ui.announce_achievements(earned)
	return true

func read_character(index: int) -> Dictionary:
	var saved := saves.read(index)
	if not saved.is_empty() and saved.get("wearable_version", 0) < WearableMigration.VERSION:
		AchievementRules.seed_legacy(saved)
		WearableMigration.migrate(saved)
	return saved if content.classes.has(saved.get("class", "")) else {}

func select_slot(index: int, job: String = "", character_name: String = "") -> bool:
	if index < 1 or index > 3:
		return false
	var saved := read_character(index)
	var new_character := saved.is_empty()
	if not saved.is_empty():
		Expeditions.normalize(saved)
		AchievementRules.seed_legacy(saved)
		AchievementRules.evaluate(saved)
	if new_character:
		if saves.has_files(index):
			notify_user("This save could not be read.")
			return false
		if job.is_empty():
			ui.class_picker(index)
			return false
		if not content.classes.has(job):
			return false
		saved = Rules.new_slot(index, job, int(Time.get_unix_time_from_system()))
		saved.name = character_name.strip_edges().left(24) if not character_name.strip_edges().is_empty() else "Adventurer"
		var gear := Shop.roll_gear(rng, 1, 0, job, "starter")
		gear.slot = "Weapon"
		Shop.award_gear(saved, gear)
		Shop.equip(saved, gear)
	var grant_gold: bool = OS.is_debug_build() and OS.has_feature("playtest_gold") and not saved.get("playtest_gold_granted", false)
	if grant_gold:
		saved.bronze += Economy.PLAYTEST_GRANT_BRONZE
		saved.playtest_gold_granted = true
	if not saved.raid.is_empty():
		var end_time := mini(Rules.now(saved, int(Time.get_unix_time_from_system())), saved.raid.last_activity)
		if not commit(Rules.finish(saved, "Defeat", end_time), false):
			return false
		notify_user("Unfinished raid resolved as defeat.")
	elif new_character or grant_gold or saves.read(index).get("wearable_version", 0) < WearableMigration.VERSION:
		if not commit(saved, false):
			return false
	else:
		slot = saved
	ui.clear_achievement_toast()
	saves.record_played(slot)
	command = slot.get("command", "Follow")
	load_village(Vector2(660, 385))
	if not saved.raid.is_empty():
		ui.show_result(saved.raid.materials)
	return true

func load_village(location: Vector2) -> void:
	if world == "Title":
		ui.start_screen.hide()
	view.show()
	view.equipment_revision = -1
	world = "Village"
	audio.set_area(false)
	pos = location
	frame_camera(1.0)
	enemies.clear()
	maze = null
	combat.reset()
	ui.close_panel()

func raid_entry() -> void:
	var candidate := slot.duplicate(true)
	if not Rules.start_raid(candidate, time(), rng.randi()):
		notify_user("Dungeon resets in %ds." % maxi(0, slot.available_at - time()))
		return
	if commit(candidate):
		active_time = 0.0
		combat.reset()
		prepare_floor()

func prepare_floor() -> void:
	var floor_index: int = slot.raid.floor
	world = "Dungeon"
	audio.set_area(true)
	maze = Maze.new(slot.raid.seed, floor_index, slot.raid.party_size)
	pos = Maze.center_at(maze.entrance)
	revealed.clear()
	enemies.clear()
	chests.clear()
	opened_chests.clear()
	next_spawn = 32.0
	last_journal = active_time
	frozen_corruption = 1.0
	rng.seed = slot.raid.seed ^ (floor_index * 1301 + 349)
	combat.clear_floor()
	combat.spawn(Maze.center_at(maze.boss), true)
	encounter.prepare()
	populate_floor(floor_index)
	last_fog_position = Vector2.INF
	combat.place_party()
	frame_camera(1.0)
	ui.close_panel()

func populate_floor(floor_index: int) -> void:
	var regular_range: Vector2i = Maze.REGULAR_RANGE[floor_index]
	var minion_range: Vector2i = Maze.MINION_RANGE[floor_index]
	var size_factor := Expeditions.factors(slot.raid.party_size).x
	var regular := roundi(rng.randi_range(regular_range.x, regular_range.y) * size_factor)
	var minions := roundi(rng.randi_range(minion_range.x, minion_range.y) * size_factor)
	var occupied := {}
	for enemy in enemies:
		occupied[Maze.tile_at(enemy.pos)] = true
	var room_packs: Array[Array] = []
	for room in maze.rooms:
		if room in [maze.boss, maze.entrance] or (not encounter.kind.is_empty() and Maze.center_at(room) == encounter.room_position):
			continue
		var crate: Vector2i = room + Vector2i.RIGHT
		if rng.randf() < 0.24:
			chests.append(Maze.center_at(crate))
			occupied[crate] = true
		var candidates := maze.room_spawn_tiles(room)
		candidates = candidates.filter(func(cell): return not occupied.has(cell))
		room_packs.append(candidates)
	var passage := maze.corridors.filter(func(cell):
		return not maze.arena.grow(1).has_point(cell) and Maze.center_at(cell).distance_squared_to(pos) > 150.0 * 150.0)
	var corridor_count := mini(passage.size(), 10 + floor_index * 2)
	for index in corridor_count:
		var pick := rng.randi_range(0, passage.size() - 1)
		var cell: Vector2i = passage.pop_at(pick)
		var enemy: Dictionary = combat.spawn(monster_spawn_point(cell), false, false, "ambush")
		enemy.ranged = index % 4 == 0
	for index in regular - corridor_count:
		var pack := room_packs[index % room_packs.size()]
		var cell: Vector2i = pack.pop_at(rng.randi_range(0, pack.size() - 1))
		var enemy: Dictionary = combat.spawn(monster_spawn_point(cell), false, false, "regular")
		enemy.ranged = (index + floor_index) % 5 == 1
		enemy.patrol = index % 3 == 0
	var arena_tiles := maze.minion_tiles()
	for index in mini(minions, arena_tiles.size()):
		var cell: Vector2i = arena_tiles.pop_at(rng.randi_range(0, arena_tiles.size() - 1))
		var enemy: Dictionary = combat.spawn(monster_spawn_point(cell), false, false, "minion")
		enemy.ranged = index % 3 == 1

func monster_spawn_point(cell: Vector2i) -> Vector2:
	return Maze.center_at(cell) + Vector2((cell.x * 17 + cell.y * 13) % 11 - 5, (cell.x * 7 + cell.y * 19) % 9 - 4)

func finish_raid(outcome: String, candidate: Dictionary = {}) -> void:
	if slot.raid.is_empty():
		return
	if candidate.is_empty():
		candidate = slot.duplicate(true)
	if outcome == "Extracted" and not Rules.use(candidate, Items.RETURN):
		notify_user("A Scroll of Return is required.")
		return
	var finished := Rules.finish(candidate, outcome, time())
	if not finished.raid.is_empty():
		return
	if outcome == "Clear":
		GuildRules.raid_result(finished, candidate.raid)
	if commit(finished):
		save_blocked = false
		retry_action = Callable()
		load_village(Vector2(660, 385) if outcome == "Defeat" else GATE - Vector2(48, 0))
		ui.show_result(candidate.raid.materials)
		if outcome == "Extracted":
			teleport_until = Time.get_ticks_msec() + 420
			audio.play_sound("loot")
	else:
		var retry_snapshot := candidate.duplicate(true)
		if outcome == "Extracted":
			Rules.add(retry_snapshot.items, Items.RETURN, 1)
		lock_for_retry(func(): finish_raid(outcome, retry_snapshot))

func lock_for_retry(action: Callable) -> void:
	save_blocked = true
	retry_action = action
	ui.show_save_retry()

func try_retry() -> void:
	if retry_action.is_valid():
		var action := retry_action
		save_blocked = false
		retry_action = Callable()
		ui.close_panel()
		action.call()

func change_floor() -> void:
	var previous := slot
	var candidate := slot.duplicate(true)
	if not Rules.next_floor(candidate):
		notify_user("Rescue downed allies or wait for their contracts to end.")
		return
	candidate.raid.last_activity = time()
	if commit(candidate):
		prepare_floor()
		if slot.items.get(Items.ELIXIR, 0) < previous.items.get(Items.ELIXIR, 0):
			combat.stairs_recovery(previous)

func journal() -> void:
	if world != "Dungeon" or save_blocked:
		return
	var candidate := slot.duplicate(true)
	candidate.raid.last_activity = time()
	if commit(candidate):
		last_journal = active_time
	else:
		lock_for_retry(journal)

func interaction_target() -> Dictionary:
	match world:
		"Village":
			for index in DOORS.size():
				if pos.distance_to(DOORS[index]) < 48:
					return {"action": "building", "id": index, "label": "Enter"}
			if pos.distance_to(GATE) < 56:
				return {"action": "gate", "label": "Dungeon"}
		"Interior":
			if pos.distance_to(EXIT) < 48:
				return {"action": "exit", "label": "Leave"}
			if pos.distance_to(NPC) < 65:
				return {"action": "npc", "label": "Talk"}
		"Dungeon":
			if not combat.rescue_target().is_empty():
				return {"action": "rescue", "label": "Rescue"}
			if slot.raid.cleared and pos.distance_to(Maze.center_at(maze.stairs)) < 49:
				if slot.raid.floor == 4:
					return {"action": "clear_exit", "label": "Exit dungeon"}
				return {"action": "stairs", "label": "Descend"}
			var special := encounter.target()
			if not special.is_empty():
				return special
			for chest in chests:
				if pos.distance_to(chest) < 42:
					return {"action": "chest", "pos": chest, "label": "Open chest"}
	return {}

func interact() -> void:
	var target := interaction_target()
	match target.get("action", ""):
		"building":
			building = target.id
			respawn = DOORS[building] + Vector2(0, 36)
			pos = EXIT - Vector2(0, 35)
			world = "Interior"
			frame_camera(1.0)
		"gate": ui.dungeon_gate()
		"exit": load_village(respawn)
		"npc": ui.service()
		"rescue": combat.start_rescue()
		"clear_exit", "stairs": ui.review_descent()
		"encounter": encounter.interact()
		"chest":
			open_chest(target.pos)
		_:
			if world == "Dungeon":
				notify_user("Use Return in the pause menu to extract.")

func open_chest(location: Vector2) -> void:
	if not chests.has(location) or world != "Dungeon":
		return
	var candidate := slot.duplicate(true)
	candidate.raid.coins += Economy.chest_coins(candidate.raid.floor)
	combat.award_raid_gear(candidate, combat.multiplier(), "chest-%s" % str(location), rng, "guaranteed", RaidLoot.CHESTS)
	if commit(candidate):
		chests.erase(location)
		opened_chests.append(location)
		view.push_fx("Chest", location, location, 19.0, "chest")
		if pos.distance_squared_to(location) < 350.0 * 350.0:
			audio.play_sound("loot")
		notify_user("Chest opened · Equipment and coins", Economy.chest_coins(slot.raid.floor))

func move_actor(location: Vector2, offset: Vector2) -> Vector2:
	var result := location
	if offset.x != 0.0 and can_stand(result + Vector2(offset.x, 0)):
		result.x += offset.x
	if offset.y != 0.0 and can_stand(result + Vector2(0, offset.y)):
		result.y += offset.y
	return result

func can_stand(location: Vector2) -> bool:
	if world == "Dungeon":
		return maze.can_stand(location)
	if world == "Village":
		return layout.walkable(location, layout.village_bounds, layout.village_obstacles)
	return layout.walkable(location, layout.room_bounds, layout.interiors[building])

func frame_camera(weight: float) -> void:
	var size := get_viewport_rect().size
	var target := pos
	var zoom_value := Vector2.ONE * 1.18 if world == "Interior" else Vector2.ONE
	if camera.zoom != zoom_value:
		camera.zoom = zoom_value
	match world:
		"Village", "Title":
			target = layout.village_camera(pos, size)
			camera.position = layout.village_camera(camera.position.lerp(target, weight), size)
			return
		"Interior":
			target = Vector2(480, 270)
	camera.position = camera.position.lerp(target, weight)

func set_command(name: String) -> void:
	var candidate := slot.duplicate(true)
	candidate.command = name
	if commit(candidate):
		command = name
		ui.close_panel()

func controls(name: String) -> void:
	if world == "Title" or blocked or background or save_blocked or ui.start_screen.loading:
		return
	match name:
		"Interact":
			interact()
		"Pause":
			ui.pause_menu()
		"Map":
			if world == "Dungeon":
				ui.show_map()
		_:
			if world == "Dungeon":
				combat.action(name)

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if ui.start_screen.loading:
		return
	if event.physical_keycode == KEY_ESCAPE and ui.back():
		get_viewport().set_input_as_handled()
		return
	var action: String = {KEY_E: "Interact", KEY_SPACE: "Attack", KEY_Q: "Skill 1", KEY_R: "Skill 2",
		KEY_SHIFT: "Dodge", KEY_F: "Potion", KEY_C: "Block", KEY_M: "Map", KEY_ESCAPE: "Pause"}.get(event.physical_keycode, "")
	if not action.is_empty():
		controls(action)

func _physics_process(delta: float) -> void:
	if world == "Title":
		return
	if not blocked and not background and not save_blocked and not ui.start_screen.loading:
		var keyboard := Vector2(
			int(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - int(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
			int(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) - int(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
		var motion := (keyboard + direction).limit_length()
		if motion.length() > 0.1:
			facing = motion.normalized()
		var speed := 154.0
		if world == "Dungeon":
			speed = combat.move_speed(speed)
		var previous := pos
		pos = move_actor(pos, motion * speed * delta)
		walking = pos.distance_squared_to(previous) > 0.01
		if world == "Dungeon":
			active_time += delta
			slot.raid.elapsed += delta
			combat.tick(delta, motion.length() > 0.1)
			if world == "Dungeon" and not save_blocked:
				update_fog()
				if active_time - last_journal >= 5.0:
					journal()
	frame_camera(1.0 - exp(-delta * 15.0))
	view.refresh_ground()
	view.queue_redraw()
	hud_elapsed += delta
	# Keep moving interaction prompts and the short teleport flash responsive.
	if hud_elapsed >= 0.09 or world != hud_world or (world != "Dungeon" and (walking or teleport_until > Time.get_ticks_msec())):
		hud_world = world
		hud_elapsed = 0.0
		ui.refresh()
	else:
		ui.overlay.queue_redraw()

func update_fog() -> void:
	if last_fog_position.is_finite() and last_fog_position.distance_squared_to(pos) < 14.0 * 14.0:
		return
	last_fog_position = pos
	var middle := Maze.tile_at(pos)
	var reach := 8 if maze.arena.has_point(middle) else 5
	for y in range(-reach, reach + 1):
		for x in range(-reach, reach + 1):
			var tile := middle + Vector2i(x, y)
			if x * x + y * y <= reach * reach and not revealed.has(tile) and maze.open.has(tile) and maze.visible(pos, Maze.center_at(tile)):
				revealed[tile] = true

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		background = true
		direction = Vector2.ZERO
		if is_instance_valid(ui):
			ui.release_touch()
			journal()
	elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		background = false
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		if world == "Dungeon":
			ui.confirm_quit()
		elif is_instance_valid(ui):
			ui.request_title_quit()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST and is_instance_valid(ui):
		if not ui.back():
			controls("Pause")
