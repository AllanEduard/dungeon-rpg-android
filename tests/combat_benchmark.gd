extends SceneTree

const Expeditions = preload("res://scripts/expeditions.gd")
const Art = preload("res://scripts/rpg_art.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var game = load("res://scenes/game.tscn").instantiate()
	game.saves = preload("res://scripts/save_store.gd").new("user://bench-%d" % Time.get_ticks_usec())
	root.add_child(game)
	await process_frame
	game.set_physics_process(false)
	for large in [false, true]:
		game.select_slot(2 if large else 1, "Guardian")
		if large:
			var slot: Dictionary = game.slot
			slot.level = 12
			for id in Art.COMPANIONS.keys() + Expeditions.REINFORCEMENTS.keys():
				var job: String = Art.COMPANIONS.get(id, Expeditions.REINFORCEMENTS.get(id, "Warrior"))
				slot.contracts.append({"id": id, "class": job, "down": 0.0, "hp": 250.0})
			Expeditions.normalize(slot)
			for i in 4:
				Expeditions.assign(slot, slot.contracts[i].id, Expeditions.MAIN)
			for group_index in 3:
				slot.revision += 1
				Expeditions.create(slot, "Survey %d" % group_index)
				var group: String = slot.party_assignments.keys().back()
				for i in 5:
					Expeditions.assign(slot, slot.contracts[4 + 5 * group_index + i].id, group)
				Expeditions.deploy(slot, group)
		game.rng.seed = 24057
		game.raid_entry()
		game.ui.close_panel()
		game.ui.start_screen.loading = false
		game.background = false
		for arena in [false, true]:
			game.pos = game.maze.center_at(game.maze.boss if arena else game.maze.entrance)
			game.combat.boss_engaged = arena
			var samples := PackedFloat64Array()
			for tick in 600:
				game.slot.hp = 1e8
				var start := Time.get_ticks_usec()
				game._physics_process(1.0 / 60.0)
				samples.append((Time.get_ticks_usec() - start) / 1000.0)
			samples.sort()
			print("party=%d arena=%s enemies=%d median=%.3f p95=%.3f p99=%.3f worst=%.3f ms" % [game.slot.raid.party_size, arena, game.enemies.size(), samples[300], samples[569], samples[593], samples[599]])
	quit()
