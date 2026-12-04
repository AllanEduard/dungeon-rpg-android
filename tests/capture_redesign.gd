extends SceneTree

var game
var folder := "res://build/screens"

func _initialize() -> void:
	call_deferred("capture")

func shot(filename: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image == null or image.save_png(folder.path_join(filename + ".png")) != OK:
		push_error("Could not save screenshot " + filename)
		quit(1)

func capture() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	game = load("res://scenes/game.tscn").instantiate()
	game.saves = preload("res://scripts/save_store.gd").new("user://screens-%d" % Time.get_ticks_usec())
	root.add_child(game)
	while game.ui.start_screen.loading:
		await process_frame
	game.select_slot(1, "Warrior", "Aldren")
	game.ui.start_screen.hide()
	game.ui.start_screen.loading = false
	game.ui.close_panel()
	game.ui.open_profile(game.ui.close_panel)
	await shot("character-profile")
	game.ui.switch_profile_tab("Attributes")
	await shot("character-attributes")
	game.ui.audio_settings(game.ui.close_panel)
	await shot("settings-floor-recovery")
	game.ui.close_panel()
	var services := ["home", "general-shop", "blacksmith", "alchemist", "adventurers-guild", "enchanter"]
	for building in services.size():
		game.world = "Interior"
		game.building = building
		game.pos = game.NPC + Vector2(0, 34)
		game.frame_camera(1.0)
		game.view.queue_redraw()
		game.ui.refresh()
		game.ui.service()
		await shot(services[building])
		if building == 2:
			var craft_tile: Button = game.ui.rows.find_children("*", "Button", true, false)[2]
			craft_tile.pressed.emit()
			await shot("craft-weapon-quote")
		if building == 4:
			if not await check_guild_services():
				quit(1)
				return
		else:
			game.ui.close_panel()
	game.load_village(game.GATE)
	game.rng.seed = 24057
	game.raid_entry()
	game.ui.close_panel()
	game.ui.refresh()
	await shot("dungeon-hud")
	game.queue_free()
	await process_frame
	await process_frame
	quit()

func check_guild_services() -> bool:
	var labels := ["Adventurers", "Quests", "Manage Expedition", "Achievements", "Sell Loot", "Change Class", "Reset Attributes"]
	var headings := ["Adventurer Recruitment", "Adventurers’ Guild", "Expedition Management", "Adventurers’ Guild", "Adventurers’ Guild", "Change class", "Adventurers’ Guild"]
	for index in labels.size():
		await process_frame
		await process_frame
		var grid: GridContainer = game.ui.body.get_child(-1) as GridContainer
		if grid == null or grid.columns != 5 or grid.get_child_count() != labels.size():
			push_error("Guild grid is missing services")
			return false
		var button := grid.get_child(index) as Button
		if button == null or button.text != labels[index] or not game.ui.panel.get_global_rect().encloses(button.get_global_rect()):
			push_error("Missing or clipped guild tile: " + str(labels[index]))
			return false
		button.pressed.emit()
		if game.ui.heading_text != headings[index]:
			push_error("Wrong guild destination: " + str(labels[index]))
			return false
		if index in [1, 3, 4] and game.ui.quest_tab != {1: "Available", 3: "Achievements", 4: "Sell Loot"}[index]:
			push_error("Wrong guild tab: " + str(labels[index]))
			return false
		if index == 6 and not is_instance_valid(game.ui.confirmation):
			push_error("Missing attribute reset confirmation")
			return false
		if not game.ui.back() or not game.blocked:
			push_error("Guild back navigation failed: " + str(labels[index]))
			return false
	if not game.ui.back() or game.blocked:
		push_error("Closing the guild did not release modal input")
		return false
	return true
