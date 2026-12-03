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
	game.ui.audio_settings(game.ui.close_panel)
	await shot("graphics-settings")
	game.ui.close_panel()
	for building in range(6):
		game.world = "Interior"
		game.building = building
		game.pos = game.NPC + Vector2(0, 34)
		game.frame_camera(1.0)
		game.view.queue_redraw()
		game.ui.refresh()
		await shot("interior-%d" % building)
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
