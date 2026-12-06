extends RefCounted

const Items = preload("res://scripts/consumables.gd")
const UiSkin = preload("res://scripts/ui_skin.gd")
const Art = preload("res://scripts/rpg_art.gd")

const PanelNavigation = preload("res://scripts/panel_navigation.gd")

var ui
var navigation: PanelNavigation

func _init(interface) -> void:
	ui = interface
	navigation = interface.navigation

func title() -> void:
	navigation.close_panel()
	ui.game.world = "Title"
	ui.game.view.hide()
	ui.start_screen.show_menu()
	ui.start_screen.animate_page()
	ui.refresh()

func start_settings() -> void:
	audio_settings(title)
	navigation.button_on(navigation.footer, "Controls", controls_help.bind(start_settings))

func start_credits() -> void:
	navigation.open_panel("Credits")
	navigation.illustrated_line(navigation.rows, "banner", "Beneath the Village", "An indie dungeon RPG by Allan Eduard Alibo Jr.", 28)
	navigation.illustrated_line(navigation.rows, "book", "Type and engine", "Flavia Regular by Rautan Studio. Built with Godot.", 28)
	navigation.option("Back", title)

func request_title_quit() -> void:
	var leave := func(): ui.get_tree().quit()
	var prompt := "Close the game?"
	if is_instance_valid(navigation.panel):
		navigation.show_confirmation("Quit Beneath the Village?", prompt, "Quit", leave, "", "door")
	else:
		navigation.standalone_confirmation("Quit Beneath the Village?", prompt, "Quit", leave, "door")

func confirm_character_deletion(index: int, character: String) -> void:
	var name_text := character + " · Slot %d" % index
	navigation.standalone_confirmation("Delete this save?", name_text + "\nProgress in this slot will be permanently removed.",
		"Delete save", func():
			navigation.close_panel()
			ui.start_screen.deleted(index), "chest")
	navigation.footer.get_child(1).grab_focus()

func controls_help(origin: Callable = Callable()) -> void:
	navigation.open_panel("Controls")
	for row in [
		["boots", "Move", "Drag the joystick. On keyboard, use WASD or the arrow keys."],
		["door", "Interact", "Use the contextual button at doors, shops, loot and stairs. Keyboard E."],
		["sword", "Combat", "Use Attack and your two class skills. Keyboard Space, Q and R. Shift dodges. Guardians can block with C."],
		["pack", "Items and profile", "Tap an assigned hotbar slot to use it. Tap the portrait to open your profile. F uses a potion."],
		["map", "Map and pause", "Use the map and pause buttons. Keyboard M and Escape."],
	]:
		navigation.illustrated_line(navigation.rows, row[0], row[1], row[2], 33)
	navigation.option("Back", origin if origin.is_valid() else title)

func class_picker(slot: int) -> void:
	ui.start_screen.new_character(slot)

func pause_menu() -> void:
	navigation.open_panel("Paused")
	var actions := navigation.grid()
	navigation.tile(actions, "Adventurer’s pack", "pack", "", ui.bag.inventory)
	navigation.tile(actions, "Character profile", ui.game.slot["class"], "", ui.character.open_profile.bind(pause_menu), true, UiSkin.LINE, false, true)
	navigation.tile(actions, "Settings", "sliders", "", audio_settings.bind(pause_menu))
	navigation.tile(actions, "Controls", "book", "", controls_help.bind(pause_menu))
	if ui.game.world == "Dungeon":
		navigation.tile(actions, "Map", "map", "", ui.expedition.show_map.bind(pause_menu))
		navigation.tile(actions, "Return scroll", "scroll", "Channel for 5 seconds", ui.hud.request_return, ui.game.slot.items.get("Scroll of Return", 0) > 0)
		navigation.tile(actions, "Leave raid", "door", "Counts as defeat", confirm_quit)
		navigation.info("Party orders")
		var orders := navigation.grid()
		var icons := {"Follow": "boots", "Engage": "sword", "Defend": "shield", "Retreat": "banner"}
		for order in icons:
			var active: bool = ui.game.command == order
			navigation.tile(orders, order, icons[order], "Active" if active else "", ui.game.set_command.bind(order), true, UiSkin.LINE, active)
	else:
		navigation.tile(actions, "Return to title", "door", "", title)
	navigation.option("Resume", navigation.close_panel)

func confirm_quit() -> void:
	var consequence := "Leaving counts as defeat. You lose 30% of the currency and materials acquired during this raid."
	var action := func(): ui.game.finish_raid("Defeat")
	if is_instance_valid(navigation.panel):
		navigation.show_confirmation("Leave this raid?", consequence, "Leave raid", action, "", "door")
	else:
		navigation.standalone_confirmation("Leave this raid?", consequence, "Leave raid", action, "door")

func show_save_retry() -> void:
	navigation.open_panel("Save could not be written", Vector2(550, 230))
	navigation.illustrated_line(navigation.rows, "chest", "Check available storage", "Gameplay pauses until the save succeeds.")
	navigation.button_on(navigation.footer, "Retry save", ui.game.try_retry, true, true)

func show_result(raid_materials: Dictionary = {}) -> void:
	var result: Dictionary = ui.game.slot.last_result
	var outcome: String = {"Clear":"Completed", "Defeat":"Defeated", "Extracted":"Extracted"}.get(result.outcome, result.outcome)
	var tone := UiSkin.BAD if result.outcome == "Defeat" else UiSkin.GOLD
	navigation.open_panel(outcome + " · Raid summary")
	navigation.shell_title.add_theme_color_override("font_color", tone)
	var stats := HBoxContainer.new()
	stats.mouse_filter = Control.MOUSE_FILTER_PASS
	navigation.rows.add_child(stats)
	var seconds := floori(result.seconds)
	@warning_ignore("integer_division")
	var duration := "%dm %02ds" % [seconds / 60, seconds % 60]
	for detail in [["map", "Floor reached", str(result.floor)], ["crown", "Bosses", str(result.bosses)],
			["sword", "Enemies", str(result.kills)], ["hourglass", "Duration", duration]]:
		navigation.stat_card(stats, detail[0], detail[1], detail[2], tone)
	navigation.rows.add_child(UiSkin.title("Raid earnings", 19))
	var loot := HBoxContainer.new()
	loot.mouse_filter = Control.MOUSE_FILTER_PASS
	navigation.rows.add_child(loot)
	var retained := navigation.inset_column(loot)
	retained.add_child(UiSkin.label("Retained", 14, UiSkin.GOOD))
	retained.add_child(navigation.currency_row(result.coins, 16, 19))
	var lost := navigation.inset_column(loot)
	lost.get_parent().visible = result.lost_coins > 0 or not result.lost_materials.is_empty()
	lost.add_child(UiSkin.label("Lost", 14, UiSkin.BAD))
	lost.add_child(navigation.currency_row(result.lost_coins, 16, 19))
	if result.outcome == "Clear":
		var acquired: Dictionary = result.get("loot", {"items": raid_materials, "gear": []})
		if acquired.items.is_empty() and acquired.gear.is_empty():
			navigation.info("No items or equipment acquired during this run.")
		else:
			ui.expedition.show_loot(acquired, "Items and equipment acquired")
	else:
		for item in raid_materials:
			var kept: int = raid_materials[item] - result.lost_materials.get(item, 0)
			if kept > 0:
				navigation.value_line(retained, Art.item_icon(item), item, "×%d" % kept, UiSkin.TEXT, 14)
	if not result.lost_materials.is_empty():
		for item in result.lost_materials:
			navigation.value_line(lost, Art.item_icon(item), item, "×%d" % result.lost_materials[item], UiSkin.TEXT, 14)
	if not result.rescued.is_empty():
		navigation.illustrated_line(navigation.rows, "feather", "Rescued", ", ".join(result.rescued), 32)
	if not result.terminated.is_empty():
		navigation.illustrated_line(navigation.rows, "banner", "Returned to Guild", ", ".join(result.terminated), 32)
	navigation.modal_back = navigation.close_panel
	navigation.header_exit(navigation.close_panel, "Back to village")
	navigation.add_wallet()
	navigation.button_on(navigation.footer, "Back to village", navigation.close_panel, true, true)

func toggle_recovery(enabled: bool, toggle: CheckButton) -> void:
	var next: Dictionary = ui.game.slot.duplicate(true)
	next.recover_on_stairs = enabled
	ui.game.commit(next)
	toggle.set_pressed_no_signal(ui.game.slot.recover_on_stairs)
	toggle.text = "Enabled" if ui.game.slot.recover_on_stairs else "Disabled"

func audio_settings(back: Callable) -> void:
	var in_game: bool = ui.game.world != "Title" and not ui.game.slot.is_empty()
	navigation.open_panel("Settings" if in_game else "Audio & graphics")
	var quality_row := navigation.top_row()
	quality_row.add_child(UiSkin.label("Combat graphics", 16))
	navigation.dropdown(quality_row, ["Performance", "Balanced", "High"], ui.game.audio.quality, ui.game.audio.set_quality, 188)
	var damage := navigation.inset_column(navigation.rows)
	var damage_row := navigation.top_row(damage)
	var damage_label := UiSkin.title("Damage text", 17)
	damage_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	damage_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	damage_row.add_child(damage_label)
	var damage_toggle := CheckButton.new()
	damage_toggle.custom_minimum_size = Vector2(148, UiSkin.TOUCH_HEIGHT)
	damage_toggle.accessibility_name = "Damage text"
	damage_toggle.button_pressed = ui.game.audio.damage_text
	damage_toggle.text = "On" if damage_toggle.button_pressed else "Off"
	damage_toggle.toggled.connect(func(enabled: bool):
		ui.game.audio.set_damage_text(enabled)
		damage_toggle.text = "On" if ui.game.audio.damage_text else "Off")
	damage_row.add_child(damage_toggle)
	if in_game:
		var recovery := navigation.inset_column(navigation.rows)
		var row := HBoxContainer.new()
		recovery.add_child(row)
		var heading := UiSkin.title("Floor Recovery", 17)
		heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(heading)
		var toggle := CheckButton.new()
		toggle.custom_minimum_size = Vector2(148, UiSkin.TOUCH_HEIGHT)
		toggle.accessibility_name = "Floor Recovery"
		toggle.button_pressed = ui.game.slot.recover_on_stairs
		toggle.text = "Enabled" if toggle.button_pressed else "Disabled"
		toggle.toggled.connect(toggle_recovery.bind(toggle))
		row.add_child(toggle)
		navigation.inspect_line(recovery, "Uses one Elixir of Recovery when you descend to the next floor.")
	for key in ["Ambience", "Effects"]:
		var column := navigation.inset_column(navigation.rows)
		var heading := UiSkin.title(key, 17)
		column.add_child(heading)
		var slider := HSlider.new()
		slider.max_value = 1.0
		slider.step = 0.05
		slider.value = ui.game.audio.volume(key)
		slider.custom_minimum_size.y = 46
		heading.text = "%s · %d%%" % [key, roundi(slider.value * 100)]
		slider.value_changed.connect(func(value):
			ui.game.audio.set_volume(key, value)
			heading.text = "%s · %d%%" % [key, roundi(value * 100)])
		column.add_child(slider)
	navigation.option("Mute all", func(): ui.game.audio.set_volume("Ambience", 0.0); ui.game.audio.set_volume("Effects", 0.0); audio_settings(back))
	navigation.option("Back", back)
