extends RefCounted

const Expeditions = preload("res://scripts/expeditions.gd")
const Items = preload("res://scripts/consumables.gd")
const Economy = preload("res://scripts/economy.gd")
const Rules = preload("res://scripts/rules.gd")
const Equipment = preload("res://scripts/equipment.gd")
const MarketRules = preload("res://scripts/market.gd")
const Achievements = preload("res://scripts/achievements.gd")
const AchievementRules = preload("res://scripts/achievement_rules.gd")
const UiSkin = preload("res://scripts/ui_skin.gd")
const ChoiceGrid = preload("res://scripts/ui_choice_grid.gd")
const Art = preload("res://scripts/rpg_art.gd")

const PanelNavigation = preload("res://scripts/panel_navigation.gd")

const RECIPE_TILE_SIZE := Vector2(142, 158)
const WEAPON_MATERIAL := "Slime Gel"
const WEAPON_MATERIAL_COUNT := 4

var ui
var navigation: PanelNavigation

var recruit_catalog := Art.COMPANIONS.merged(Expeditions.REINFORCEMENTS)
var gear_context := ""
var gear_selection := ""
var recipe_selected := ""
var contract_filter := "All"
var contract_scroll := 0

func _init(interface) -> void:
	ui = interface
	navigation = interface.navigation

func confirm_altar() -> void:
	navigation.standalone_confirmation("Cursed Altar", "Guardians will appear, including an empowered foe. Defeat them to claim the altar’s boon.",
		"Activate altar", func(): navigation.close_panel(); ui.game.encounter.activate_altar(), "rune")

func guild_landing() -> void:
	open_service_panel("Adventurers’ Guild", "Close guild")
	navigation.scroll.hide()
	navigation.body.add_theme_constant_override("separation", 8)
	var npc := service_npc(navigation.body, 4)
	npc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	npc.size_flags_stretch_ratio = 0.27

	var deck := GridContainer.new()
	deck.columns = 5
	deck.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deck.size_flags_stretch_ratio = 0.73
	deck.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	deck.add_theme_constant_override("h_separation", 6)
	deck.add_theme_constant_override("v_separation", 6)
	navigation.body.add_child(deck)
	guild_tile(deck, "Adventurers", "banner", contracts)
	guild_tile(deck, "Quests", "book", ui.guild_journal.enter_tab.bind("Available"))
	guild_tile(deck, "Manage Expedition", "guild_party", ui.expedition.open_party.bind(service))
	guild_tile(deck, "Achievements", "crown", ui.guild_journal.enter_tab.bind("Achievements"))
	guild_tile(deck, "Sell Loot", "coin", ui.guild_journal.enter_tab.bind("Sell Loot"))
	guild_tile(deck, "Change Class", "sword", ui.character.guild_classes)
	guild_tile(deck, "Reset Attributes", "sliders", ui.character.reset_attributes)
	var region := navigation.body
	var resize_tiles := func():
		var side := clampf(floorf((deck.size.x - 24.0) / 5.0), 60.0, maxf(60.0, (region.size.y - 6.0) / 2.0))
		for entry in deck.get_children():
			entry.custom_minimum_size.y = side
	deck.resized.connect(resize_tiles)
	region.resized.connect(resize_tiles)

func guild_tile(deck: GridContainer, caption: String, icon_id: String, action: Callable) -> void:
	var entry := navigation.button_on(deck, caption, action)
	entry.custom_minimum_size = Vector2(0, 64)
	entry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	entry.accessibility_name = caption
	entry.autowrap_mode = TextServer.AUTOWRAP_WORD
	entry.icon = Art.icon(icon_id)
	entry.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	entry.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	entry.add_theme_constant_override("icon_max_width", 36)
	entry.add_theme_font_size_override("font_size", 16)

func open_service_panel(title_text: String, close_label: String) -> void:
	navigation.open_panel(title_text)
	navigation.header_exit(navigation.close_panel, close_label)
	navigation.modal_back = navigation.close_panel
	navigation.footer.hide()

func service_npc(region: HBoxContainer, index: int) -> VBoxContainer:
	var details: Array = Art.NPC[index]
	var npc := VBoxContainer.new()
	region.add_child(npc)
	npc.add_child(UiSkin.label(details[0], 23, UiSkin.GOLD))
	npc.add_child(UiSkin.label("Guild Master" if index == 4 else details[1], 16, UiSkin.MUTED))
	var intro := HBoxContainer.new()
	intro.add_theme_constant_override("separation", 8)
	if index == 4:
		intro.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		navigation.scroll_list(npc).add_child(intro)
	else:
		npc.add_child(intro)
	var portrait_texture := Art.portrait(Art.NPC_KEYS[index])
	if index != 4:
		# Trim the transparent padding shared by the village NPC atlas frames.
		portrait_texture.region = portrait_texture.region.grow_individual(-10, -6, -10, -4)
	var sprite := UiSkin.image(portrait_texture, 156 if index == 4 else 132)
	sprite.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sprite.size_flags_stretch_ratio = 0.48
	intro.add_child(sprite)
	var dialogue := UiSkin.label("“" + details[2] + "”", 16)
	dialogue.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialogue.vertical_alignment = VERTICAL_ALIGNMENT_CENTER if index == 4 else VERTICAL_ALIGNMENT_TOP
	dialogue.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dialogue.size_flags_stretch_ratio = 0.52
	intro.add_child(dialogue)
	if index == 4:
		region.add_child(VSeparator.new())
	else:
		npc.add_theme_constant_override("separation", 0)
		sprite.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		dialogue.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		dialogue.add_theme_constant_override("line_spacing", -8)
		var divider := ColorRect.new()
		divider.color = UiSkin.LINE
		divider.custom_minimum_size.x = 1
		divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
		region.add_child(divider)
	return npc

func service() -> void:
	var job: int = ui.game.building
	if job == 1:
		ui.merchant_screen.open_general()
		return
	if job == 4:
		guild_landing()
		return
	var name_text: String = ui.game.content.buildings[job]
	open_service_panel(name_text, "Close " + name_text)
	# Scroll both columns together while keeping the header accessible.
	navigation.rows.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var region := HBoxContainer.new()
	region.size_flags_vertical = Control.SIZE_EXPAND_FILL
	region.add_theme_constant_override("separation", 12)
	navigation.rows.add_child(region)
	var npc := service_npc(region, job)
	npc.custom_minimum_size.x = 204
	var padding := MarginContainer.new()
	padding.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	padding.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	padding.add_theme_constant_override("margin_top", 10)
	region.add_child(padding)
	var deck := ChoiceGrid.new()
	deck.cell_size = Vector2(124, 124)
	deck.gap = 8
	deck.column_limit = 5
	deck.icon_height = 38
	deck.content_alignment = BoxContainer.ALIGNMENT_BEGIN
	padding.add_child(deck)
	match job:
		0:
			navigation.tile(deck, "Rest", "bed", "", ui.storage_screen.rest)
			navigation.tile(deck, "Storage", "chest", "", ui.storage_screen.switch_storage.bind(false))
		2:
			navigation.tile(deck, "Buy Equipment", "sword", "", ui.merchant_screen.gear_offers)
			navigation.tile(deck, "Sell Items", "coin", "", ui.merchant_screen.sell)
			navigation.tile(deck, "Craft Weapon", "hammer", "", craft_weapon_quote)
			navigation.tile(deck, "Upgrade", "fire", "", open_gear_browser.bind("Upgrade"))
		3:
			navigation.tile(deck, "Buy Potions", "elixir", "", ui.merchant_screen.supplies)
			navigation.tile(deck, "Brew Potions", "flask", "", recipes)
		5:
			navigation.tile(deck, "Enchant Gear", "rune", "", open_gear_browser.bind("Enchant"))

func recipes() -> void:
	navigation.open_panel("Brew Potions")
	navigation.option("Back", service)
	navigation.add_wallet()
	if recipe_selected.is_empty():
		recipe_selected = Items.RECIPES.keys().front()
	var deck := navigation.grid(true)
	deck.cell_size = RECIPE_TILE_SIZE
	deck.stretch_cards = true
	for item in Items.RECIPES:
		var recipe: Array = Items.RECIPES[item]
		var rarity: int = Items.DEFINITIONS[item].rarity
		navigation.tile(deck, item, Art.item_icon(item), ui.game.content.rarities[rarity], select_recipe.bind(item),
			true, UiSkin.RARITY[rarity], item == recipe_selected, false, recipe[2] if recipe[2] else -1)
	show_recipe(recipe_selected)

func select_recipe(item: String) -> void:
	recipe_selected = item
	recipes()

func show_recipe(item: String) -> void:
	var recipe: Array = Items.RECIPES[item]
	var held: int = ui.game.slot.items.get(recipe[0], 0)
	var rarity: int = Items.DEFINITIONS[item].rarity
	var tone: Color = UiSkin.RARITY[rarity]
	var detail := navigation.inspector(item, Art.item_icon(item), false, 0.40, 58, true, tone)
	navigation.inspect_line(detail, ui.game.content.rarities[rarity], tone)
	navigation.inspect_line(detail, ui.bag.item_description(item), UiSkin.TEXT)
	var actions := navigation.detail_action_row
	navigation.value_line(actions, Art.item_icon(recipe[0]), recipe[0], "%d / %d" % [held, recipe[1]])
	navigation.coin_line(actions, "Brewing fee", recipe[2])
	var problem := brewing_problem(ui.game.slot, item, recipe)
	if not problem.is_empty():
		navigation.inspect_line(detail, problem, UiSkin.BAD)
	navigation.button_on(actions, "Brew ×1", brew.bind(item), problem.is_empty(), true)

func brewing_problem(snapshot: Dictionary, item: String, recipe: Array) -> String:
	var held: int = snapshot.items.get(recipe[0], 0)
	if held < recipe[1]:
		return "Missing %d %s." % [recipe[1] - held, recipe[0]]
	if snapshot.bronze < recipe[2]:
		return "Insufficient funds."
	if snapshot.items.get(item, 0) >= MarketRules.MAX_MONEY:
		return "No room for more of this item."
	return ""

func open_gear_browser(context: String) -> void:
	gear_context = context
	gear_selection = ""
	gear_browser()

func select_gear_piece(id: String) -> void:
	gear_selection = id
	gear_browser()

func gear_browser() -> void:
	if gear_context == "Upgrade":
		ui.wearable_picker.open(ui, "", gear_selection, service, true)
		return
	var equipment: Array = ui.bag.owned_gear()
	navigation.open_panel(gear_context + " equipment")
	if equipment.is_empty():
		navigation.info("You have no equipment in your pack.")
	else:
		var chosen: Dictionary = ui.bag.pick(equipment, gear_selection)
		var deck := navigation.grid()
		for piece in equipment:
			navigation.tile(deck, ui.bag.gear_short_name(piece), Art.gear_art(piece), ui.bag.rarity_name(piece), select_gear_piece.bind(piece.id),
				true, UiSkin.RARITY[piece.rarity], piece.id == chosen.id)
		ui.bag.describe_gear(chosen, gear_context)
	var origin := service
	if gear_context == "Sell":
		origin = ui.merchant_screen.sell
	elif gear_context == "Dismantle":
		origin = open_gear_browser.bind("Upgrade")
	navigation.option("Back", origin)
	if gear_context == "Enchant":
		navigation.add_wallet()

func panel_money(caption: String, amount: int) -> void:
	navigation.coin_line(navigation.top_row(), caption, amount)

func confirm_dismantle(id: String) -> void:
	navigation.show_confirmation("Dismantle equipment?", "Remove this item and recover one Slime Gel.",
		"Dismantle", gear_operation.bind(id, "Dismantle"), "", "ore")

func gear_operation(id: String, operation: String, in_profile: bool = false) -> void:
	if operation == "Sell":
		return
	if ui.game.world == "Dungeon" or not ui.game.slot.raid.is_empty():
		return
	var next: Dictionary = ui.game.slot.duplicate(true)
	var list: Array = next.overflow if operation == "Collect" else next.gear
	for gear in list:
		if gear.id != id:
			continue
		match operation:
			"Collect":
				list.erase(gear)
				next.gear.append(gear)
			"Equip":
				if not MarketRules.equip(next, gear):
					navigation.message_in_panel("This item requires the listed class and level.")
					return
			"Unequip":
				if next.equipped.get(gear.slot) != gear.id:
					return
				next.equipped.erase(gear.slot)
			"Dismantle":
				if MarketRules.protected_gear(next, gear):
					navigation.message_in_panel("This equipment is protected.")
					return
				list.erase(gear)
				Rules.add(next.items, "Slime Gel", 1)
			"Protect":
				MarketRules.toggle_sale_lock(gear)
			"Enchant":
				if gear.enchant >= 1 or gear["class"] != next["class"] or next.items.get("Ancient Bone", 0) < MarketRules.enchant_bones(gear) or not Rules.spend(next, Economy.ENCHANT):
					navigation.message_in_panel("Need compatible gear, bronze and an Ancient Bone.")
					return
				Rules.add(next.items, "Ancient Bone", -MarketRules.enchant_bones(gear))
				gear.enchant = 4
		if not ui.game.commit(next):
			return
		match operation:
			"Equip", "Unequip", "Protect":
				if in_profile:
					ui.character.browse_profile_slot(ui.character.profile_slot, id)
				else:
					ui.bag.inventory()
			"Collect":
				ui.storage_screen.storage()
			_:
				gear_browser()
		return

func craft_weapon_quote() -> void:
	navigation.open_panel("Craft Weapon")
	navigation.option("Back", service)
	navigation.add_wallet()
	var snapshot: Dictionary = ui.game.slot
	var weapon := {"slot": "Weapon", "class": snapshot["class"], "rarity": 0, "upgrade": 0}
	var title: String = ui.gear_display_name(weapon)
	var icon := Art.gear_art(weapon)
	var rarity: String = ui.rarity_name(weapon)
	var tone: Color = UiSkin.RARITY[weapon.rarity]
	var deck := navigation.grid(true)
	deck.cell_size = RECIPE_TILE_SIZE
	navigation.tile(deck, title, icon, rarity, craft_weapon_quote, true, tone, true, false, Economy.CRAFT_WEAPON)
	var detail := navigation.inspector(title, icon, false, 0.40, 58, true, tone)
	navigation.inspect_line(detail, rarity, tone)
	navigation.inspect_line(detail, "%s required · Level 1" % weapon["class"])
	var held: int = snapshot.items.get(WEAPON_MATERIAL, 0)
	var actions := navigation.detail_action_row
	navigation.value_line(actions, Art.item_icon(WEAPON_MATERIAL), WEAPON_MATERIAL, "%d / %d" % [held, WEAPON_MATERIAL_COUNT])
	navigation.coin_line(actions, "Crafting fee", Economy.CRAFT_WEAPON)
	var problem := craft_weapon_problem(snapshot)
	if not problem.is_empty():
		navigation.inspect_line(detail, problem, UiSkin.BAD)
	navigation.button_on(actions, "Craft weapon", craft, problem.is_empty(), true)

func craft_weapon_problem(snapshot: Dictionary) -> String:
	if Equipment.owned(snapshot, "Weapon").size() >= Equipment.CAPACITY:
		return "Weapon inventory is full."
	var held: int = snapshot.items.get(WEAPON_MATERIAL, 0)
	if held < WEAPON_MATERIAL_COUNT:
		return "Missing %d %s." % [WEAPON_MATERIAL_COUNT - held, WEAPON_MATERIAL]
	if snapshot.bronze < Economy.CRAFT_WEAPON:
		return "Insufficient funds."
	return ""

func craft() -> void:
	if ui.game.world != "Interior" or ui.game.building != 2 or not ui.game.slot.raid.is_empty():
		return
	var next: Dictionary = ui.game.slot.duplicate(true)
	var problem := craft_weapon_problem(next)
	if not problem.is_empty():
		navigation.message_in_panel(problem)
		return
	Rules.spend(next, Economy.CRAFT_WEAPON)
	Rules.add(next.items, WEAPON_MATERIAL, -WEAPON_MATERIAL_COUNT)
	var gear := MarketRules.roll_gear(ui.game.rng, 1, 0, next["class"], "crafted-%d" % next.revision)
	gear.slot = "Weapon"
	if not MarketRules.award_gear(next, gear):
		navigation.message_in_panel("The weapon could not be added to your pack.")
		return
	if ui.game.commit(next):
		craft_weapon_quote()
		navigation.message_in_panel("Weapon crafted.")
	else:
		navigation.message_in_panel(ui.game.message)

func brew(item: String) -> void:
	if ui.game.world != "Interior" or ui.game.building != 3 or not ui.game.slot.raid.is_empty():
		return
	var next: Dictionary = ui.game.slot.duplicate(true)
	var recipe: Array = Items.RECIPES[item]
	var problem := brewing_problem(next, item, recipe)
	if not problem.is_empty():
		navigation.message_in_panel(problem)
		return
	Rules.spend(next, recipe[2])
	Rules.add(next.items, recipe[0], -recipe[1])
	Rules.add(next.items, item, 1)
	if ui.game.commit(next):
		recipes()
		navigation.message_in_panel(item + " crafted.")
	else:
		navigation.message_in_panel(ui.game.message)

func contracts() -> void:
	navigation.open_panel("Adventurer Recruitment")
	navigation.option("Back", leave_contracts)
	navigation.add_wallet()
	var filters := ["All"] + Art.CLASSES
	navigation.guild_filters(filters, contract_filter, switch_contract_filter, ui.CLASS_ICONS)
	var deck := navigation.grid()
	deck.cell_size = Vector2(122, 110)
	deck.column_limit = 6
	deck.icon_height = 57
	deck.stretch_cards = true
	for id in recruit_catalog:
		var job: String = recruit_catalog[id]
		if contract_filter != "All" and contract_filter != job:
			continue
		var hired: bool = not ui.game.combat.contract(ui.game.slot, id).is_empty()
		var state := "Hired" if hired else "Available"
		navigation.tile(deck, id, companion_portrait_key(id, job), job + " · " + state, open_contract.bind(id, false),
			true, UiSkin.GOOD if hired else UiSkin.LINE, hired, true)
	panel_money("Contract cost", Economy.RECRUIT)
	navigation.restore_scroll(navigation.scroll, contract_scroll)

func switch_contract_filter(filter: String) -> void:
	if filter == contract_filter:
		return
	contract_filter = filter
	contract_scroll = 0
	navigation.scroll.scroll_vertical = 0
	contracts()

func leave_contracts() -> void:
	contract_filter = "All"
	contract_scroll = 0
	ui.expedition.party_selected = ""
	service()

func companion_portrait_key(id: String, job: String) -> String:
	return id if Art.COMPANION_ROWS.has(id) else "ally_" + job

func open_contract(id: String, from_party: bool) -> void:
	if not from_party:
		contract_scroll = navigation.scroll.scroll_vertical
	contract_details(id, from_party)

func contract_details(id: String, from_party: bool) -> void:
	var entry: Dictionary = ui.game.combat.contract(ui.game.slot, id)
	var hired := not entry.is_empty()
	var job: String = entry["class"] if hired else recruit_catalog[id]
	navigation.open_panel(id)
	var return_to: Callable = ui.expedition.party_management if from_party else contracts
	var layout: Container = HBoxContainer.new() if navigation.panel.size.x >= 590.0 else VBoxContainer.new()
	layout.mouse_filter = Control.MOUSE_FILTER_PASS
	layout.add_theme_constant_override("separation", 12)
	navigation.rows.add_child(layout)
	var portrait_panel := navigation.inset_column(layout, UiSkin.RECESSED)
	portrait_panel.add_child(UiSkin.image(Art.portrait(companion_portrait_key(id, job)), 144, 180))
	var max_hp := int(Rules.max_hp(ui.game.slot))
	navigation.value_line(portrait_panel, "heart", "HP", "%d / %d" % [int(entry.get("hp", max_hp)), max_hp])
	navigation.value_line(portrait_panel, "sword", "Base attack", str(roundi(ui.game.combat.base_attack(ui.game.slot, job, false) + ui.game.combat.gear_contribution(ui.game.slot, id, true))))
	navigation.value_line(portrait_panel, "shield", "Defense", str(roundi(ui.game.combat.defense_rating(ui.game.slot) + ui.game.combat.gear_contribution(ui.game.slot, id, false))))
	var copy := navigation.inset_column(layout)
	copy.size_flags_stretch_ratio = 2.0
	navigation.illustrated_line(copy, ui.CLASS_ICONS[job], job, ui.CLASS_ROLES[job], 27)
	var status_text := "Under contract" if hired else "Available for hire"
	if hired:
		var party_id := Expeditions.group_for(ui.game.slot, id)
		status_text += " · " + (Expeditions.party_name(ui.game.slot, party_id) if not party_id.is_empty() else "Reserve")
	if hired and entry.down > 0.0:
		status_text += " · Downed"
	navigation.inspect_line(copy, status_text + "  •  Scales with your Lv. %d" % ui.game.slot.level, UiSkin.GOLD)
	copy.add_child(HSeparator.new())
	copy.add_child(UiSkin.title("Skills", 17))
	for skill in ui.game.content.classes[job]:
		var ability: Array = ui.SKILL_INFO[skill]
		navigation.illustrated_line(copy, ability[0], skill, ability[1], 27)
	if hired:
		copy.add_child(HSeparator.new())
		copy.add_child(UiSkin.title("Equipment", 17))
		navigation.inspect_line(copy, "Combat XP  %d" % entry.get("xp", 0))
		for gear in ui.game.slot.gear:
			if gear.id in entry.get("equipped", {}).values():
				navigation.inspect_line(copy, ui.bag.gear_display_name(gear))
		navigation.button_on(copy, "Manage equipment", companion_equipment.bind(id))
	if not hired:
		var hire_cost := VBoxContainer.new()
		hire_cost.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		navigation.footer.add_child(hire_cost)
		navigation.footer.move_child(hire_cost, 0)
		navigation.coin_line(hire_cost, "Hire cost", Economy.RECRUIT)
	var problem := "" if hired else contract_problem(id)
	if not problem.is_empty():
		navigation.inspect_line(copy, problem, UiSkin.BAD)
		navigation.message_in_panel(problem)
	navigation.button_on(navigation.footer, "End contract" if hired else "Hire",
		confirm_contract.bind(id, job, hired, from_party), problem.is_empty(), not hired)
	navigation.option("Back", return_to)
	navigation.add_wallet()

func contract_problem(id: String) -> String:
	if not ui.game.combat.contract(ui.game.slot, id).is_empty():
		return "Already under contract."
	if ui.game.slot.bronze < Economy.RECRUIT:
		return "Insufficient funds for this contract."
	return ""

func companion_equipment(id: String) -> void:
	var entry: Dictionary = ui.game.combat.contract(ui.game.slot, id)
	if entry.is_empty():
		return
	navigation.open_page(id + " · Equipment", contract_details.bind(id, true))
	var deck := navigation.grid()
	for category in Equipment.CATEGORIES:
		var gear := {}
		for piece in ui.game.slot.gear:
			if piece.id == entry.get("equipped", {}).get(category) and piece.slot == category:
				gear = piece
				break
		var empty := gear.is_empty()
		var art := Art.gear_art({"slot": category, "class": entry["class"]} if empty else gear)
		navigation.tile(deck, Equipment.category_name(category), art, "" if empty else ui.gear_display_name(gear),
			browse_companion_gear.bind(id, category), true, UiSkin.LINE if empty else UiSkin.RARITY[gear.rarity])

func browse_companion_gear(id: String, category: String) -> void:
	ui.wearable_picker.open(ui, category, "", companion_equipment.bind(id), false, id)

func confirm_contract(id: String, job: String, dismiss: bool, from_party: bool) -> void:
	var copy := "%s will leave the roster and can be hired again." % id if dismiss else "Hire %s for the expedition roster?" % id
	navigation.show_confirmation("End contract?" if dismiss else "Hire adventurer?", copy,
		"End contract" if dismiss else "Confirm hire", change_contract.bind(id, job, dismiss, from_party),
		"" if dismiss else contract_problem(id), ui.CLASS_ICONS[job], -1 if dismiss else Economy.RECRUIT)

func change_contract(id: String, job: String, dismiss: bool, from_party: bool = false) -> void:
	if not ui.game.slot.raid.is_empty() or not recruit_catalog.has(id) or recruit_catalog[id] != job:
		return
	var next: Dictionary = ui.game.slot.duplicate(true)
	var found: Dictionary = ui.game.combat.contract(next, id)
	if dismiss:
		if found.is_empty():
			return
		next.contracts.erase(found)
	else:
		var problem := contract_problem(id)
		if not problem.is_empty() or not Rules.spend(next, Economy.RECRUIT):
			navigation.message_in_panel(problem)
			return
		AchievementRules.add(next, "hires")
		next.contracts.append({"id": id, "class": job, "hp": Rules.max_hp(next), "down": 0.0})
		if next.party_assignments[Expeditions.MAIN].size() < Expeditions.PARTY_SIZE - 1:
			Expeditions.assign(next, id, Expeditions.MAIN)
	if ui.game.commit(next):
		if from_party:
			ui.expedition.party_management()
		else:
			contracts()
		navigation.message_in_panel("%s’s contract ended." % id if dismiss else "%s joined your roster." % id)
	else:
		navigation.message_in_panel(ui.game.message)
