extends SceneTree

const Market = preload("res://scripts/market.gd")
const Equipment = preload("res://scripts/equipment.gd")
const Advance = preload("res://scripts/advancement.gd")
const Folder := "res://build/equipment-screens"

var game

func _initialize() -> void:
	call_deferred("capture")

func shot(name: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image == null or image.save_png(Folder.path_join(name + ".png")) != OK:
		push_error("Could not save " + name)
		quit(1)

func capture() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Folder))
	game = load("res://scenes/game.tscn").instantiate()
	game.saves = preload("res://scripts/save_store.gd").new("user://equipment-screens-%d" % Time.get_ticks_usec())
	root.add_child(game)
	while game.ui.start_screen.loading:
		await process_frame
	game.select_slot(1, "Warrior", "Aldren")
	game.ui.start_screen.hide()
	var candidate: Dictionary = game.slot.duplicate(true)
	candidate.level = 10
	candidate.points = 5
	candidate.attributes = {"ATK": 12, "DEF": 8, "VIT": 7, "INT": 2, "AGI": 5, "LUK": 4}
	candidate.xp = 45
	candidate.bronze = 1063
	candidate.items.merge({"Goblin Ear": 18, "Wolf Fang": 10, "Venom Sac": 6, "Ancient Bone": 9, "Slime Gel": 5})
	candidate.storage = {"Goblin Ear": 12, "Slime Gel": 5, "Small Healing Potion": 6}
	var rng := RandomNumberGenerator.new()
	rng.seed = 34886
	for material in ["Golem Core", "Slime Gel", "Goblin Ear", "Ancient Bone", "Cursed Steel",
			"Warlord's Crest", "Ancient Heart", "Sovereign's Seal", "King's Crown", "Queen's Silk"]:
		candidate.items[material] = 300
	candidate.bronze = 100000
	for category in Equipment.CATEGORIES:
		var count := 16 if category in ["Helmet", "Weapon"] else 3
		for index in count:
			var gear := Market.roll_gear(rng, 1, index % 6, "Warrior", "%s-%02d" % [category, index])
			gear.slot = category
			Market.award_gear(candidate, gear)
			if index == 3:
				Market.equip(candidate, gear)
			if index == 4 or index == 5:
				Advance.advance(candidate, gear, 15 if index == 4 else 30, rng)
	candidate.bronze = 1063
	candidate.items["Goblin Ear"] = 18
	candidate.hp = GameRules.max_hp(candidate)
	game.commit(candidate, false)
	game.ui.open_profile(game.ui.close_panel)
	await shot("01-profile")
	game.ui.switch_profile_tab("Attributes")
	await shot("02-attributes")
	game.ui.close_panel()
	game.world = "Interior"
	game.building = 0
	game.ui.storage_screen.switch_storage(false)
	await shot("03a-storage-supplies")
	game.ui.storage_screen.switch_category("Helmet")
	await shot("03b-storage-equipment")
	game.ui.storage_screen.browse_equipment("Helmet-04")
	await shot("04-equipment-selection")
	game.building = 2
	game.ui.open_gear_browser("Upgrade")
	game.ui.wearable_picker.choose("Weapon-04")
	game.ui.wearable_picker.set_target(1)
	game.ui.wearable_picker.choose("Weapon-05")
	await shot("05a-weapon-advancement")
	game.ui.wearable_picker.switch_category("Helmet")
	game.ui.wearable_picker.choose("Helmet-04")
	game.ui.wearable_picker.set_target(1)
	game.ui.wearable_picker.choose("Helmet-05")
	await shot("05b-helmet-advancement")
	game.building = 1
	game.ui.service()
	await shot("06a-general-shop-buy")
	game.ui.merchant_screen.open_general(true)
	game.ui.select_offer("item:Goblin Ear")
	await shot("06b-general-shop-sell")
	game.queue_free()
	await process_frame
	quit()
