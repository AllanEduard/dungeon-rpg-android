extends RefCounted

const Expeditions = preload("res://scripts/expeditions.gd")
const RaidLoot = preload("res://scripts/raid_loot.gd")
const Items = preload("res://scripts/consumables.gd")
const Rules = preload("res://scripts/rules.gd")
const UiSkin = preload("res://scripts/ui_skin.gd")
const ChoiceGrid = preload("res://scripts/ui_choice_grid.gd")
const Art = preload("res://scripts/rpg_art.gd")
const EDIT_ICON = preload("res://assets/edit.png")
const Maze = preload("res://scripts/maze.gd")

const PanelNavigation = preload("res://scripts/panel_navigation.gd")

var ui
var navigation: PanelNavigation

var expedition_return: Callable
var party_selected := ""

func _init(interface) -> void:
	ui = interface
	navigation = interface.navigation

func dungeon_gate() -> void:
	navigation.open_panel("Dungeon entrance")
	navigation.illustrated_line(navigation.rows, "rune", "Choose difficulty", "Find the boss on each floor. Corruption grows after 15 active minutes. Leaving the raid early without extracting counts as defeat.")
	var deck := navigation.grid()
	for index in ui.game.content.difficulties.size():
		var chosen: bool = index == ui.game.slot.difficulty
		var unlocked: bool = index <= ui.game.slot.unlocked
		navigation.tile(deck, ui.game.content.difficulties[index], ["sword", "shield", "fire", "rune", "crown"][index],
			"Selected" if chosen else ("Available" if unlocked else "Locked"), set_difficulty.bind(index),
			unlocked, UiSkin.GOLD if chosen else UiSkin.LINE, chosen)
	navigation.inspect_line(navigation.rows, "Return scrolls  %d     ·     Phoenix feathers  %d" % [
		ui.game.slot.items.get(Items.RETURN, 0), ui.game.slot.items.get(Items.FEATHER, 0)])
	var left: int = maxi(0, ui.game.slot.available_at - ui.game.time())
	navigation.option("Back", navigation.close_panel)
	navigation.button_on(navigation.footer, "Manage expedition", open_party.bind(dungeon_gate))
	navigation.button_on(navigation.footer, "Review departure" if left == 0 else "Resets in %ds" % left,
		confirm_expedition.bind(dungeon_gate), left == 0, true)

func review_descent() -> void:
	var raid: Dictionary = ui.game.slot.raid
	if raid.is_empty() or not raid.cleared:
		return
	var final_floor: bool = raid.floor == 4
	navigation.open_panel("Floor %d cleared" % (raid.floor + 1))
	var seconds := floori(raid.total + raid.elapsed)
	navigation.inspect_line(navigation.rows, "%02d:%02d elapsed · %d deployed parties" % [floori(seconds / 60.0), seconds % 60, raid.groups.size()])
	if not final_floor:
		navigation.inspect_line(navigation.rows, "Enemies grow stronger on the next floor.")
	navigation.inspect_line(navigation.rows, "Return scrolls  %d · Phoenix feathers  %d" % [ui.game.slot.items.get(Items.RETURN, 0), ui.game.slot.items.get(Items.FEATHER, 0)])
	navigation.rows.add_child(UiSkin.title("Floor loot", 19))
	var acquired := RaidLoot.current_floor(raid)
	if acquired.is_empty():
		navigation.info("No items or equipment acquired on this floor.")
	for source in RaidLoot.SOURCES:
		if acquired.has(source):
			show_loot(acquired[source], source)
	navigation.option("Back", navigation.close_panel)
	navigation.button_on(navigation.footer, "Review status", ui.character.open_profile.bind(review_descent))
	if final_floor:
		navigation.button_on(navigation.footer, "Exit dungeon", ui.game.finish_raid.bind("Clear"), true, true)
	else:
		navigation.button_on(navigation.footer, "Descend to Floor %d" % (raid.floor + 2), func():
			navigation.close_panel()
			ui.game.change_floor(), true, true)

func show_loot(loot: Dictionary, heading: String) -> void:
	var section := navigation.inset_column(navigation.rows)
	section.add_child(UiSkin.title(heading, 17))
	var items: Dictionary = loot.get("items", {})
	var names := items.keys()
	names.sort()
	for item in names:
		navigation.value_line(section, Art.item_icon(item), item, "x%d" % items[item], UiSkin.TEXT, 14)
	for gear in loot.get("gear", []):
		navigation.value_line(section, Art.gear_art(gear), ui.gear_display_name(gear),
			"%s · Lv %d" % [ui.rarity_name(gear), gear.required], UiSkin.TEXT, 14)

func confirm_expedition(origin: Callable) -> void:
	navigation.open_panel("Confirm expedition")
	var plan := Expeditions.plan(ui.game.slot)
	var size := 1 + Expeditions.deployed(plan).size()
	navigation.inspect_line(navigation.rows, "%s  ·  %d deployed" % [ui.game.content.difficulties[ui.game.slot.difficulty], size], UiSkin.GOLD)
	if size > 1:
		navigation.info("Larger expeditions face more enemies and stronger bosses. Your deployment size stays fixed for all five floors.")
	var cards := party_grid()
	for id in plan:
		var group: Dictionary = plan[id]
		party_card(cards, id, group.members, group.leader, true, false)
	navigation.option("Back", origin)
	navigation.button_on(navigation.footer, "Depart for dungeon", ui.game.raid_entry, ui.game.time() >= ui.game.slot.available_at, true)

func set_difficulty(index: int) -> void:
	var next: Dictionary = ui.game.slot.duplicate(true)
	next.difficulty = index
	if ui.game.commit(next):
		dungeon_gate()

func show_map(origin: Callable = Callable()) -> void:
	var raid: Dictionary = ui.game.slot.raid
	var discovery: String = ui.game.combat.pending_boss_alert
	navigation.open_panel("Boss chamber discovered" if not discovery.is_empty() else "Dungeon · Floor %d" % (raid.floor + 1))
	var top := navigation.top_row()
	var elapsed := int(raid.total + raid.elapsed)
	top.add_child(UiSkin.image(Art.icon("hourglass"), 24, 24))
	top.add_child(UiSkin.label("Elapsed %02d:%02d" % [floori(elapsed / 60.0), elapsed % 60], 16, UiSkin.GOLD))
	var floor_map := Control.new()
	floor_map.mouse_filter = Control.MOUSE_FILTER_PASS
	var waypoint := [Vector2i(-1, -1)]
	var press := [Vector2.INF]
	var projection := {"offset": Vector2.ZERO, "step": 1.0}
	floor_map.gui_input.connect(func(event: InputEvent):
		if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
			return
		if event.pressed:
			press[0] = event.position
			return
		if event.position.distance_squared_to(press[0]) > 10.0 * 10.0:
			return
		var tile := Vector2i(((event.position - Vector2(projection.offset)) / float(projection.step)).floor())
		if ui.game.revealed.has(tile) and ui.game.maze.open.has(tile):
			waypoint[0] = tile
			floor_map.queue_redraw()
			floor_map.accept_event())
	floor_map.custom_minimum_size = Vector2(330, 290)
	floor_map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	floor_map.draw.connect(func():
		var bounds := Rect2(Vector2(Maze.tile_at(ui.game.pos)), Vector2.ONE)
		for tile in ui.game.revealed:
			bounds = bounds.expand(Vector2(tile) + Vector2.ONE).expand(Vector2(tile))
		bounds = bounds.grow(3.0)
		var step := minf((floor_map.size.x - 8.0) / bounds.size.x, (floor_map.size.y - 8.0) / bounds.size.y)
		var offset := (floor_map.size - bounds.size * step) / 2 - bounds.position * step
		projection.offset = offset
		projection.step = step
		floor_map.draw_style_box(UiSkin.inset(UiSkin.RECESSED), Rect2(Vector2.ZERO, floor_map.size))
		for tile in ui.game.revealed:
			var shade: Color = UiSkin.HEALTH.darkened(0.36) if ui.game.maze.arena.has_point(tile) else Color("#776a54")
			floor_map.draw_rect(Rect2(offset + Vector2(tile) * step, Vector2.ONE * step), shade)
		if waypoint[0].x >= 0:
			map_marker(floor_map, offset + (Vector2(waypoint[0]) + Vector2.ONE / 2) * step, "+", UiSkin.GOLD)
		if ui.game.revealed.has(ui.game.maze.boss):
			map_marker(floor_map, offset + (Vector2(ui.game.maze.boss) + Vector2.ONE / 2) * step, "!", UiSkin.BAD)
		map_marker(floor_map, offset + (Vector2(Maze.tile_at(ui.game.pos)) + Vector2.ONE / 2) * step, "A", Expeditions.COLORS[0])
		var index := 1
		for group in ui.game.combat.groups.values():
			if ui.game.combat.party.has(group.leader):
				var point: Vector2 = ui.game.combat.party[group.leader].pos
				var at := (Vector2(Maze.tile_at(point)) + Vector2.ONE / 2) * step
				map_marker(floor_map, offset + at, String.chr(65 + index), Expeditions.COLORS[index])
			index += 1)
	navigation.rows.add_child(floor_map)
	var pane := navigation.inspector("Expedition parties", "guild_party", false, 0.44, 32)
	if not discovery.is_empty():
		navigation.inspect_line(pane, "%s found the boss chamber and is holding outside." % discovery, UiSkin.BAD)
	var main: Array = raid.groups[Expeditions.MAIN].members
	navigation.inspect_line(pane, "A  ·  %s  ·  %d/%d active" % [Expeditions.party_name(ui.game.slot, Expeditions.MAIN),
		1 + living_members(main), main.size() + 1], Expeditions.COLORS[0])
	var index := 1
	var party_names: Array = ["All parties"]
	var party_ids: Array = [""]
	for id in ui.game.combat.groups:
		var group: Dictionary = ui.game.combat.groups[id]
		var line := HBoxContainer.new()
		pane.add_child(line)
		var name_label := UiSkin.label("%s  ·  %s" % [String.chr(65 + index), group.name], 14, Expeditions.COLORS[index])
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(name_label)
		line.add_child(UiSkin.label("%s  ·  %d/%d" % [group.status, living_members(group.members), group.members.size()], 14))
		var total_hp := 0.0
		for member in group.members:
			total_hp += ui.game.combat.contract(ui.game.slot, member).get("hp", 0.0)
		pane.add_child(navigation.progress_meter(roundi(total_hp), int(Rules.max_hp(ui.game.slot) * group.members.size())))
		party_names.append("%s · %s" % [String.chr(65 + index), group.name])
		party_ids.append(id)
		index += 1
	if not ui.game.combat.groups.is_empty():
		var selected := [0]
		var orders := HBoxContainer.new()
		pane.add_child(orders)
		navigation.dropdown(orders, party_names, party_names.front(), func(value): selected[0] = party_names.find(value), 142)
		navigation.button_on(orders, "Orders", func():
			var destination := Maze.center_at(waypoint[0]) if waypoint[0].x >= 0 else Vector2.INF
			group_orders(party_ids[selected[0]], origin, destination))
		navigation.inspect_line(pane, "Tap an explored tile to set a waypoint for Rally or Engage.")
		navigation.button_on(navigation.footer, "Rally all parties", issue_group_order.bind("", "Rally"), true, true)
	if not discovery.is_empty():
		navigation.modal_back = continue_exploring
		navigation.button_on(navigation.footer, "Continue exploring", continue_exploring)
	else:
		navigation.option("Back", origin if origin.is_valid() else navigation.close_panel)

func map_marker(map: Control, at: Vector2, value: String, color: Color) -> void:
	map.draw_circle(at, 10.0, UiSkin.RECESSED)
	map.draw_circle(at, 8.5, color)
	map.draw_string(UiSkin.THEME.default_font, at + Vector2(-8, 3), value, HORIZONTAL_ALIGNMENT_CENTER, 16, 12, UiSkin.RECESSED)

func living_members(ids: Array) -> int:
	return ids.filter(func(id): return Expeditions.available(ui.game.slot, id)).size()

func group_orders(id: String, origin: Callable, waypoint: Vector2) -> void:
	navigation.open_panel("Independent party orders")
	var deck := navigation.grid()
	var icons := ["map", "banner", "shield", "boots", "door", "sword"]
	for index in Expeditions.COMMANDS.size():
		var order: String = Expeditions.COMMANDS[index]
		navigation.tile(deck, order, icons[index], "To waypoint" if waypoint.is_finite() and order in ["Rally", "Engage"] else "", issue_group_order.bind(id, order, waypoint))
	navigation.option("Back", show_map.bind(origin))

func issue_group_order(id: String, order: String, waypoint: Vector2 = Vector2.INF) -> void:
	ui.game.combat.command_groups(id, order, waypoint)
	continue_exploring()
	ui.game.notify_user("Party order issued: " + order)

func continue_exploring() -> void:
	ui.game.combat.pending_boss_alert = ""
	navigation.close_panel()

func open_party(origin: Callable = Callable()) -> void:
	if navigation.heading_text == "Adventurer Recruitment" and is_instance_valid(navigation.scroll):
		ui.village.contract_scroll = navigation.scroll.scroll_vertical
	expedition_return = origin if origin.is_valid() else ui.village.contracts
	party_management()

func party_management() -> void:
	if not expedition_return.is_valid():
		expedition_return = ui.village.contracts
	navigation.open_panel("Expedition Management")
	var plan := Expeditions.plan(ui.game.slot)
	var count := 1 + Expeditions.deployed(plan).size()
	var overview := navigation.top_row()
	overview.add_child(UiSkin.image(Art.icon("guild_party"), 28, 28))
	overview.add_child(UiSkin.label("Expedition party %d/%d · Expedition members %d/%d" % [
		plan.size(), Expeditions.MAX_PARTIES, count, Expeditions.MAX_PARTIES * Expeditions.PARTY_SIZE], 16, UiSkin.GOLD))
	var cards := party_grid()
	for id in [Expeditions.MAIN] + ui.game.slot.expedition_parties.keys():
		var members: Array = ui.game.slot.party_assignments[id]
		var leader: String = ui.game.slot.expedition_parties.get(id, {}).get("leader", "")
		party_card(cards, id, members, leader, plan.has(id), true)
	var side := navigation.inspector("Dungeon difficulty", "door", false, 0.34, 36)
	var modes: Array = ui.game.content.difficulties.slice(0, ui.game.slot.unlocked + 1)
	navigation.dropdown(side, modes, ui.game.content.difficulties[ui.game.slot.difficulty], set_difficulty_by_name, 150)
	navigation.inspect_line(side, "Expedition scaling · %d deployed" % count, UiSkin.GOLD)
	var factors := Expeditions.factors(count)
	for pair in [["Monster count", factors.x], ["Monster health", factors.y], ["Monster damage", factors.z], ["Boss health", factors.w]]:
		navigation.inspect_line(side, "%s   x%.2f" % pair)
	navigation.option("Back", expedition_return)
	navigation.button_on(navigation.footer, "New party", party_name_dialog.bind(""))
	navigation.button_on(navigation.footer, "Roster", expedition_roster)
	if ui.game.world == "Village" and ui.game.pos.distance_to(ui.game.GATE) < 56:
		var left: int = maxi(0, ui.game.slot.available_at - ui.game.time())
		navigation.button_on(navigation.footer, "Review departure" if left == 0 else "Resets in %ds" % left,
			confirm_expedition.bind(party_management), left == 0, true)

func party_grid() -> GridContainer:
	var cards := GridContainer.new()
	cards.columns = 2
	cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards.add_theme_constant_override("h_separation", 12)
	cards.add_theme_constant_override("v_separation", 12)
	navigation.rows.add_child(cards)
	return cards

func party_card(cards: GridContainer, id: String, members: Array, leader: String, ready: bool, editable: bool) -> void:
	var main := id == Expeditions.MAIN
	var sheet := navigation.inset_column(cards, UiSkin.RECESSED, 0.0, 8.0)
	var title_text := Expeditions.party_name(ui.game.slot, id)
	var icon := Art.icon("crown" if main else "banner")
	var title_row := HBoxContainer.new()
	title_row.mouse_filter = Control.MOUSE_FILTER_PASS
	sheet.add_child(title_row)
	if editable:
		var manage := navigation.button_on(title_row, title_text, edit_party.bind(id))
		manage.alignment = HORIZONTAL_ALIGNMENT_LEFT
		manage.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		manage.custom_minimum_size.x = 0
		manage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		manage.icon = icon
		manage.add_theme_constant_override("icon_max_width", 20)
	else:
		title_row.custom_minimum_size.y = UiSkin.TOUCH_HEIGHT
		var emblem := UiSkin.image(icon, 20, 20)
		emblem.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		title_row.add_child(emblem)
		var title := UiSkin.title(title_text, 17)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		title_row.add_child(title)
	if editable and can_rename_party():
		var pencil := navigation.button_on(title_row, "", party_name_dialog.bind(id))
		pencil.icon = EDIT_ICON
		pencil.add_theme_constant_override("icon_max_width", 21)
		pencil.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pencil.custom_minimum_size.x = UiSkin.TOUCH_HEIGHT
		pencil.tooltip_text = "Rename %s" % title_text
		pencil.accessibility_name = pencil.tooltip_text
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_PASS
	line.custom_minimum_size.y = 38
	sheet.add_child(line)
	if main:
		leader = ui.game.slot.get("name", "Adventurer")
		var portrait := UiSkin.image(Art.portrait(ui.game.slot["class"]), 38, 39)
		portrait.accessibility_name = "%s, %s" % [leader, ui.game.slot["class"]]
		line.add_child(portrait)
	for member in members:
		var entry: Dictionary = ui.game.combat.contract(ui.game.slot, member)
		var portrait := UiSkin.image(Art.portrait(ui.village.companion_portrait_key(entry.id, entry["class"])), 38, 39)
		portrait.accessibility_name = "%s, %s" % [entry.id, entry["class"]]
		line.add_child(portrait)
	var occupancy := members.size() + int(main)
	navigation.inspect_line(sheet, "%d / %d members  ·  %s" % [occupancy, Expeditions.PARTY_SIZE, "Ready" if ready else "Reserve"],
		UiSkin.GOOD if ready else UiSkin.MUTED)
	navigation.inspect_line(sheet, "Leader: " + leader if not leader.is_empty() else "No leader assigned")

func can_rename_party() -> bool:
	return ui.game.world == "Interior" and ui.game.building == 4 and ui.game.slot.raid.is_empty()

func set_difficulty_by_name(difficulty: String) -> void:
	var next: Dictionary = ui.game.slot.duplicate(true)
	var index: int = ui.game.content.difficulties.find(difficulty)
	if index >= 0 and index <= next.unlocked:
		next.difficulty = index
		if ui.game.commit(next):
			party_management()

func edit_party(id: String) -> void:
	var selected: Dictionary = ui.game.slot.expedition_parties.get(id, {})
	var main := id == Expeditions.MAIN
	if not main and selected.is_empty():
		return
	navigation.open_panel(Expeditions.party_name(ui.game.slot, id))
	var members: Array = ui.game.slot.party_assignments[id]
	for member in members:
		var entry: Dictionary = ui.game.combat.contract(ui.game.slot, member)
		var line := navigation.inset_column(navigation.rows)
		line.add_child(UiSkin.title(member + " · " + entry["class"], 17))
		var actions := HBoxContainer.new()
		line.add_child(actions)
		navigation.button_on(actions, "Details", ui.village.open_contract.bind(member, true))
		navigation.button_on(actions, "Move", assign_adventurer.bind(member))
		if not main:
			navigation.button_on(actions, "Set leader" if selected.leader != member else "Leader", select_party_leader.bind(id, member), selected.leader != member)
	if not main:
		navigation.button_on(navigation.footer, "Keep in reserve" if selected.deploy else "Deploy party", toggle_deployed.bind(id), not members.is_empty() or selected.deploy)
		navigation.button_on(navigation.footer, "Disband", confirm_disband.bind(id))
	navigation.option("Back", party_management)

func party_name_dialog(id: String) -> void:
	var creating := id.is_empty()
	if not creating and not can_rename_party():
		return
	var dialog := navigation.open_dialog("New expedition party" if creating else "Rename Party")
	if dialog == null:
		return
	var field := LineEdit.new()
	var original := Expeditions.party_name(ui.game.slot, id)
	field.placeholder_text = "Party name"
	field.accessibility_name = field.placeholder_text
	field.max_length = maxi(original.length(), Expeditions.MAX_NAME_LENGTH)
	field.text = original
	field.custom_minimum_size.y = UiSkin.TOUCH_HEIGHT
	dialog.add_child(field)
	var status_label := UiSkin.label("Up to %d characters" % Expeditions.MAX_NAME_LENGTH, 14, UiSkin.MUTED)
	dialog.add_child(status_label)
	var actions := navigation.dialog_actions(dialog)
	navigation.button_on(actions, "Cancel", navigation.dismiss_confirmation)
	var owner := navigation.confirmation
	var apply := func():
		if navigation.confirmation == owner:
			save_party_name(id, field.text, status_label)
	navigation.button_on(actions, "Create party" if creating else "Save", apply, true, true)
	field.text_submitted.connect(func(_value: String): apply.call())
	field.text_changed.connect(func(_value: String):
		status_label.text = "Up to %d characters" % Expeditions.MAX_NAME_LENGTH
		status_label.add_theme_color_override("font_color", UiSkin.MUTED))

func save_party_name(id: String, value: String, status_label: Label) -> void:
	if not id.is_empty() and not can_rename_party():
		return
	var problem := Expeditions.name_problem(ui.game.slot, id, value)
	if not problem.is_empty():
		status_label.text = problem
		status_label.add_theme_color_override("font_color", UiSkin.BAD)
		return
	var next: Dictionary = ui.game.slot.duplicate(true)
	var changed := Expeditions.create(next, value) if id.is_empty() else Expeditions.rename(next, id, value)
	if changed and ui.game.commit(next):
		party_management()
	else:
		status_label.text = ui.game.message if changed else "Could not save the party name."
		status_label.add_theme_color_override("font_color", UiSkin.BAD)

func select_party_leader(id: String, member: String) -> void:
	var next: Dictionary = ui.game.slot.duplicate(true)
	if member in next.party_assignments.get(id, []) and Expeditions.available(next, member):
		next.expedition_parties[id].leader = member
		if ui.game.commit(next):
			edit_party(id)

func toggle_deployed(id: String) -> void:
	var next: Dictionary = ui.game.slot.duplicate(true)
	if Expeditions.deploy(next, id):
		if ui.game.commit(next):
			edit_party(id)
	else:
		navigation.message_in_panel("Deploy up to three nonempty independent parties.")

func confirm_disband(id: String) -> void:
	navigation.show_confirmation("Disband this party?", "Its members will remain under contract as reserves.", "Disband", disband_party.bind(id), "", "guild_party")

func disband_party(id: String) -> void:
	var next: Dictionary = ui.game.slot.duplicate(true)
	next.expedition_parties.erase(id)
	next.party_assignments.erase(id)
	if ui.game.commit(next):
		party_management()

func expedition_roster() -> void:
	navigation.open_panel("Adventurer Roster")
	var deploy := Expeditions.plan(ui.game.slot)
	for id in [Expeditions.MAIN] + ui.game.slot.expedition_parties.keys():
		var main: bool = id == Expeditions.MAIN
		var members: Array = ui.game.slot.party_assignments[id]
		var leader: String = ui.game.slot.expedition_parties.get(id, {}).get("leader", "")
		var count := "%d / %d members" % [members.size() + int(main), Expeditions.PARTY_SIZE]
		var section := navigation.inset_column(navigation.rows)
		var state := "Ready" if deploy.has(id) else "Reserve"
		roster_header(section, Expeditions.party_name(ui.game.slot, id), "crown" if main else "banner",
			count, state, deploy.has(id))
		var deck := roster_grid(section)
		if main:
			roster_card(deck, "You", ui.game.slot["class"], ui.game.slot["class"], true, ui.character.open_profile.bind(expedition_roster))
		for member in members:
			var entry: Dictionary = ui.game.combat.contract(ui.game.slot, member)
			var job: String = entry["class"]
			roster_card(deck, member, job, ui.village.companion_portrait_key(member, job), member == leader, assign_adventurer.bind(member))
		if not main and members.is_empty():
			navigation.inspect_line(section, "No adventurers assigned.")
	var unassigned: Array = ui.game.slot.contracts.filter(func(entry): return Expeditions.group_for(ui.game.slot, entry.id).is_empty())
	if not unassigned.is_empty():
		var section := navigation.inset_column(navigation.rows)
		var count := "%d adventurer%s" % [unassigned.size(), "" if unassigned.size() == 1 else "s"]
		roster_header(section, "Unassigned Adventurers", "guild_party", count, "Reserve", false)
		var deck := roster_grid(section)
		for entry in unassigned:
			var job: String = entry["class"]
			roster_card(deck, entry.id, job, ui.village.companion_portrait_key(entry.id, job), false, assign_adventurer.bind(entry.id))
	if ui.game.slot.contracts.is_empty():
		navigation.info("Hire adventurers from the Guild to fill your roster.")
	if ui.game.world == "Interior" and ui.game.building == 4:
		navigation.button_on(navigation.footer, "Recruitment", ui.village.contracts)
	navigation.option("Back", party_management)

func roster_header(section: VBoxContainer, title_text: String, icon: String, count: String, state_text: String, ready: bool) -> void:
	var header := HBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_PASS
	header.add_theme_constant_override("separation", 10)
	section.add_child(header)
	header.add_child(UiSkin.image(Art.icon(icon), 24, 24))
	var title := UiSkin.title(title_text, 18)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	header.add_child(title)
	header.add_child(UiSkin.label(count, 14, UiSkin.TEXT))
	header.add_child(UiSkin.label(state_text, 14, UiSkin.GOOD if ready else UiSkin.MUTED))
	section.add_child(HSeparator.new())

func roster_grid(section: VBoxContainer) -> GridContainer:
	var deck := ChoiceGrid.new()
	deck.cell_size = ChoiceGrid.PORTRAIT_CELL
	deck.column_limit = Expeditions.PARTY_SIZE
	deck.stretch_cards = true
	section.add_child(deck)
	return deck

func roster_card(deck: GridContainer, name_text: String, job: String, portrait_key: String, leader: bool, action: Callable) -> void:
	deck.choice(name_text, Art.portrait(portrait_key), job, navigation.click_for.bind(navigation.panel, action), true,
		ui.CLASS_ACCENTS[job], false, true, ["Party leader"] if leader else [], Art.icon(ui.CLASS_ICONS[job]))

func assign_adventurer(id: String) -> void:
	var entry: Dictionary = ui.game.combat.contract(ui.game.slot, id)
	if entry.is_empty():
		return
	navigation.open_panel("Assign " + id)
	var deck := navigation.grid()
	var current := Expeditions.group_for(ui.game.slot, id)
	navigation.tile(deck, "Reserve", "bed", "", finish_assignment.bind(id, ""), not current.is_empty())
	for group in [Expeditions.MAIN] + ui.game.slot.expedition_parties.keys():
		var members: Array = ui.game.slot.party_assignments[group]
		var label := Expeditions.party_name(ui.game.slot, group)
		var count := members.size() + int(group == Expeditions.MAIN)
		navigation.tile(deck, label, "guild_party", "%d / %d" % [count, Expeditions.PARTY_SIZE], finish_assignment.bind(id, group),
			group != current and members.size() < Expeditions.capacity(group) and Expeditions.available(ui.game.slot, id), UiSkin.LINE, group == current)
	navigation.option("Back", expedition_roster)
	navigation.button_on(navigation.footer, "Details", ui.village.open_contract.bind(id, true))

func finish_assignment(id: String, group: String) -> void:
	var next: Dictionary = ui.game.slot.duplicate(true)
	if Expeditions.assign(next, id, group) and ui.game.commit(next):
		expedition_roster()

func present_boss_alert() -> void:
	if ui.game.world == "Dungeon" and not ui.game.blocked and not ui.game.save_blocked and not ui.game.combat.pending_boss_alert.is_empty():
		show_map()
