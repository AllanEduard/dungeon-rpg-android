extends RefCounted

const Items = preload("res://scripts/consumables.gd")
const Economy = preload("res://scripts/economy.gd")
const Rules = preload("res://scripts/rules.gd")
const MarketRules = preload("res://scripts/market.gd")
const UiSkin = preload("res://scripts/ui_skin.gd")
const Art = preload("res://scripts/rpg_art.gd")

const PanelNavigation = preload("res://scripts/panel_navigation.gd")

var ui
var navigation: PanelNavigation

var bag_tab := "Equipment"
var bag_filter := ""
var bag_order := "Name"
var selection := ""

func _init(interface) -> void:
	ui = interface
	navigation = interface.navigation

func inventory() -> void:
	navigation.open_panel("Adventurer’s pack", 930, 500)
	var headers := navigation.top_row()
	for tab in ["Equipment", "Inventory"]:
		navigation.button_on(headers, tab, choose_bag_tab.bind(tab), true, bag_tab == tab)
	var filters := navigation.top_row()
	var categories: Array = ["All slots"] + MarketRules.GEAR_SLOTS if bag_tab == "Equipment" else ["All items", "Consumables", "Materials"]
	var orders: Array = ["Name", "Rarity", "Tier"] if bag_tab == "Equipment" else ["Name", "Quantity"]
	filters.add_child(UiSkin.label("Filter", 13, UiSkin.MUTED))
	navigation.dropdown(filters, categories, bag_filter, change_bag_filter, 146)
	filters.add_child(UiSkin.label("Sort", 13, UiSkin.MUTED))
	navigation.dropdown(filters, orders, bag_order, change_bag_order, 112)
	if bag_tab == "Equipment":
		equipment_grid()
	else:
		navigation.button_on(filters, "Manage hotbar", choose_hotbar_slot.bind(""))
		items_grid()
	navigation.option("Back", ui.menus.pause_menu)

func choose_bag_tab(tab: String) -> void:
	if tab == "Attributes":
		ui.character.open_profile(inventory, "Attributes")
		return
	if tab == bag_tab:
		return
	bag_tab = tab
	bag_filter = ""
	bag_order = "Name"
	selection = ""
	inventory()
	navigation.scroll.set_deferred("scroll_vertical", 0)

func change_bag_filter(filter: String) -> void:
	bag_filter = filter
	selection = ""
	inventory()
	navigation.scroll.set_deferred("scroll_vertical", 0)

func change_bag_order(order: String) -> void:
	bag_order = order
	inventory()
	navigation.scroll.set_deferred("scroll_vertical", 0)

func select_bag_item(id: String) -> void:
	selection = id
	if bag_tab == "Equipment":
		for gear in ui.game.slot.gear:
			if gear.id == id:
				ui.wearable_picker.open(ui, gear.slot, id, inventory)
				return
	inventory()

func equipment_grid() -> void:
	var gear_list := owned_gear()
	gear_list = gear_list.filter(func(piece): return bag_filter in ["", "All slots"] or bag_filter == piece.slot)
	gear_list.sort_custom(func(a, b):
		if bag_order == "Rarity" and a.rarity != b.rarity:
			return a.rarity > b.rarity
		if bag_order == "Tier" and a.tier != b.tier:
			return a.tier > b.tier
		if a.slot != b.slot:
			return String(a.slot).naturalnocasecmp_to(b.slot) < 0
		if a.upgrade != b.upgrade:
			return a.upgrade > b.upgrade
		return String(a.id).naturalnocasecmp_to(b.id) < 0)
	var equipped_total: int = ui.game.slot.equipped.size()
	navigation.info("%d / 8 equipped  ·  %d gear in pack" % [equipped_total, ui.game.slot.gear.size()])
	if gear_list.is_empty():
		navigation.info("No gear matches this slot.")
		navigation.inspect_line(navigation.inspector("Equipment", "armor"), "Select a gear slot to view your pieces.")
		return
	var selected := pick(gear_list, selection)
	var deck := navigation.grid()
	for piece in gear_list:
		var equipped := equipped_item(piece)
		var caption := "Equipped · T%d" % piece.tier if equipped else rarity_name(piece) + " · T%d" % piece.tier
		navigation.tile(deck, gear_display_name(piece), Art.gear_art(piece), caption, select_bag_item.bind(piece.id),
			true, UiSkin.RARITY[piece.rarity], piece.id == selected.id)

func items_grid() -> void:
	var ids: Array = ui.game.slot.items.keys()
	ids = ids.filter(func(id):
		return ui.game.slot.items[id] > 0 and (bag_filter in ["", "All items"] or (ui.game.content.items.has(id) == (bag_filter == "Consumables"))))
	ids.sort_custom(func(a, b):
		if bag_order == "Quantity" and ui.game.slot.items[a] != ui.game.slot.items[b]:
			return ui.game.slot.items[a] > ui.game.slot.items[b]
		return String(a).naturalnocasecmp_to(b) < 0)
	if ids.is_empty():
		navigation.option("Back", ui.guild_journal.leave_quests)
		navigation.info("This category is empty.")
		navigation.inspect_line(navigation.inspector("Inventory", "pack"), "Select a category to view your items.")
		return
	var selected: String = selection if ids.has(selection) else ids[0]
	var deck := navigation.grid()
	for id in ids:
		var tone: Color = UiSkin.RARITY[Items.DEFINITIONS[id].rarity] if Items.DEFINITIONS.has(id) else UiSkin.LINE
		navigation.tile(deck, id, Art.item_icon(id), "×%d" % ui.game.slot.items[id], select_bag_item.bind(id), true, tone, selected == id)
	var accent: Color = UiSkin.RARITY[Items.DEFINITIONS[selected].rarity] if Items.DEFINITIONS.has(selected) else UiSkin.GOLD
	var side := navigation.inspector(selected, Art.item_icon(selected), false, 0.40, 58, true, accent)
	if Items.DEFINITIONS.has(selected):
		navigation.inspect_line(side, ui.game.content.rarities[Items.DEFINITIONS[selected].rarity], accent)
	navigation.value_line(side, "pack", "Carried", "×%d" % ui.game.slot.items[selected])
	var assigned := Rules.hotbar(ui.game.slot).find(selected)
	if assigned >= 0:
		navigation.value_line(side, "sliders", "Hotbar", "Slot %d" % (assigned + 1), UiSkin.GOOD)
	navigation.inspect_line(side, item_description(selected))
	if Rules.QUICK_ITEMS.has(selected):
		if ui.game.world == "Dungeon":
			var problem: String = ui.game.combat.quick_item_problem(selected)
			navigation.button_on(navigation.detail_action_row, "Use", ui.hud.use_raid_item.bind(selected, true), problem.is_empty(), true)
			if not problem.is_empty():
				navigation.inspect_line(side, problem)
		navigation.button_on(navigation.detail_action_row, "Assign to hotbar", choose_hotbar_slot.bind(selected))
	if ui.game.world == "Interior" and ui.game.building == MarketRules.item_merchant(selected) and ui.game.pos.distance_to(ui.game.NPC) < 65:
		navigation.button_on(navigation.detail_action_row, "Sell loot", ui.merchant_screen.begin_sell.bind(inventory))

func choose_hotbar_slot(item: String) -> void:
	navigation.open_panel("Assign " + item if not item.is_empty() else "Clear a hotbar slot", 640, 410)
	if item.is_empty():
		navigation.info("Tap an occupied slot to clear it.")
	else:
		navigation.info("Tap a slot to place this item. An already assigned item swaps slots.")
	var deck := navigation.grid()
	for index in Rules.HOTBAR_SIZE:
		var assigned: String = Rules.hotbar(ui.game.slot)[index]
		navigation.tile(deck, "Slot %d" % (index + 1), "pack" if assigned.is_empty() else Art.item_icon(assigned),
			"Empty" if assigned.is_empty() else assigned, assign_quick_slot.bind(index, item), not item.is_empty() or not assigned.is_empty())
	navigation.option("Back", inventory)

func assign_quick_slot(index: int, item: String) -> void:
	var next: Dictionary = ui.game.slot.duplicate(true)
	if Rules.assign_hotbar(next, index, item) and ui.game.commit(next):
		inventory()

func item_description(id: String) -> String:
	return Items.description(id)

func owned_gear() -> Array:
	return ui.game.slot.gear.duplicate()

func equipped_item(gear: Dictionary) -> bool:
	return ui.game.slot.equipped.get(gear.slot) == gear.id

func gear_short_name(gear: Dictionary) -> String:
	return gear.slot + (" +%d" % gear.upgrade if gear.upgrade > 0 else "")

func rarity_name(gear: Dictionary) -> String:
	return ui.game.content.rarities[gear.rarity]

func pick(gear_list: Array, id: String) -> Dictionary:
	for gear in gear_list:
		if gear.id == id:
			return gear
	return gear_list[0]

func gear_display_name(gear: Dictionary) -> String:
	var saved: String = gear.get("name", "")
	var display: String = gear.slot
	if display == "Weapon":
		display = String({"sword":"Sword", "bow":"Bow", "dagger":"Dagger", "staff":"Staff"}.get(Art.gear_icon(gear), "Weapon"))
	if saved.is_empty():
		saved = gear["class"] + " " + display
	return saved + (" +%d" % gear.upgrade if gear.upgrade > 0 else "")

func describe_gear(gear: Dictionary, context: String) -> VBoxContainer:
	var side := navigation.inspector(gear_display_name(gear), Art.gear_art(gear), false,
		0.44 if context == "Upgrade" else 0.40, 60, true, UiSkin.RARITY[gear.rarity])
	gear_details(side, gear, context, navigation.detail_action_row)
	return side

func gear_details(side: VBoxContainer, gear: Dictionary, context: String, actions: VBoxContainer = null) -> void:
	var shade: Color = UiSkin.RARITY[gear.rarity]
	navigation.inspect_line(side, "%s  ·  Tier %d  ·  +%d upgrade" % [rarity_name(gear), gear.tier, gear.upgrade], shade)
	var compatible: bool = gear["class"] == ui.game.slot["class"] and gear.required <= ui.game.slot.level
	navigation.inspect_line(side, "%s required  ·  Level %d" % [gear["class"], gear.required], UiSkin.MUTED if compatible else UiSkin.BAD)
	var attack := MarketRules.attack_bonus(gear)
	var defense := MarketRules.defense_bonus(gear)
	navigation.value_line(side, "sword", "Attack bonus", "+%d" % attack)
	navigation.value_line(side, "shield", "Defense bonus", "+%d" % defense)
	navigation.inspect_line(side, "Raw attack %d  ·  Raw defense %d" % [MarketRules.raw_stat(gear, true), MarketRules.raw_stat(gear, false)])
	if gear.bonus > 0:
		navigation.inspect_line(side, "Legacy bonus  +%d" % gear.bonus)
	for stat in gear.get("modifiers", {}):
		navigation.inspect_line(side, "%s  +%d" % [ui.ATTRIBUTES[stat], gear.modifiers[stat]])
	if gear.enchant > 0:
		navigation.inspect_line(side, "Enchantment  +%d" % gear.enchant, UiSkin.GOLD)
	var previous: Dictionary = ui.character.equipped_in(gear.slot)
	if equipped_item(gear):
		navigation.value_line(side, "spark", "Status", "Equipped", UiSkin.GOOD)
	elif not previous.is_empty():
		side.add_child(HSeparator.new())
		navigation.inspect_line(side, "Compared with equipped gear", UiSkin.TEXT)
		comparison_line(side, "sword", "Attack", attack - MarketRules.attack_bonus(previous))
		comparison_line(side, "shield", "Defense", defense - MarketRules.defense_bonus(previous))
		for attribute in Rules.ATTRIBUTES:
			var current: int = previous.get("modifiers", {}).get(attribute, 0)
			var selected: int = gear.get("modifiers", {}).get(attribute, 0)
			if current or selected:
				navigation.inspect_line(side, "%s  %d → %d (%+d)" % [ui.ATTRIBUTES[attribute], current, selected, selected - current])
	else:
		navigation.inspect_line(side, "Equipment slot empty")
	match context:
		"inventory", "profile":
			if ui.game.slot.overflow.has(gear):
				navigation.inspect_line(actions, "Collect this gear from the Home reward chest.")
			elif ui.game.world == "Dungeon":
				navigation.inspect_line(actions, "Change equipment in the village.")
			else:
				navigation.button_on(actions, "Unequip" if equipped_item(gear) else "Equip",
					ui.village.gear_operation.bind(gear.id, "Unequip" if equipped_item(gear) else "Equip", context == "profile"),
					(compatible and not MarketRules.companion_equipped(ui.game.slot, gear.id)) or equipped_item(gear), not equipped_item(gear))
				navigation.button_on(side, "Unprotect from sale" if MarketRules.sale_locked(gear) else "Protect from sale",
					ui.village.gear_operation.bind(gear.id, "Protect", context == "profile"))
				if not compatible and not equipped_item(gear):
					navigation.inspect_line(actions, "Meet the class and level requirements to equip.", UiSkin.BAD)
		"Dismantle":
			navigation.button_on(actions, "Dismantle", ui.village.confirm_dismantle.bind(gear.id), not equipped_item(gear))
			if equipped_item(gear):
				navigation.inspect_line(actions, "Unequip this item before dismantling.")
		"Enchant":
			var bones := MarketRules.enchant_bones(gear)
			navigation.inspect_line(actions, "Ancient Bone  %d / %d" % [ui.game.slot.items.get("Ancient Bone", 0), bones])
			navigation.coin_line(actions, "Fee", Economy.ENCHANT)
			var problem := ""
			if gear.enchant > 0:
				problem = "Already enchanted"
			elif gear["class"] != ui.game.slot["class"]:
				problem = "Requires " + gear["class"]
			elif ui.game.slot.bronze < Economy.ENCHANT or ui.game.slot.items.get("Ancient Bone", 0) < bones:
				problem = "Needs bronze and an Ancient Bone"
			navigation.button_on(actions, "Enchant" if problem.is_empty() else problem, ui.village.gear_operation.bind(gear.id, "Enchant"), problem.is_empty())

func comparison_line(parent: Container, icon: String, label: String, delta: int) -> void:
	var tone := UiSkin.GOOD if delta > 0 else (UiSkin.BAD if delta < 0 else UiSkin.MUTED)
	navigation.value_line(parent, icon, label, "%+d" % delta, tone)
