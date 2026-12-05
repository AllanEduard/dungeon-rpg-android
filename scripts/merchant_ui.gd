extends RefCounted

const ChoiceGrid = preload("res://scripts/ui_choice_grid.gd")
const Equipment = preload("res://scripts/equipment.gd")
const Items = preload("res://scripts/consumables.gd")
const Economy = preload("res://scripts/economy.gd")
const Rules = preload("res://scripts/rules.gd")
const MarketRules = preload("res://scripts/market.gd")
const UiSkin = preload("res://scripts/ui_skin.gd")
const Art = preload("res://scripts/rpg_art.gd")

var ui
var sale_selection := {}
var sale_item := ""
var sale_quantity := 1
var sale_bulk := false
var sell_return: Callable
var general_selling := false
var merchant_selected := ""
var merchant_amount := 1
var merchant_timer: Label
var merchant_epoch := -1
var merchant_revision := -1
var merchant_refresh := Callable()
var quantity_label: Label
var purchase_button: Button
var merchant_controls: VBoxContainer
var total_currency: HBoxContainer
var quantity_minus: Button
var quantity_plus: Button
var quantity_max: Button

func _init(interface) -> void:
	ui = interface

func supplies() -> void:
	if ui.game.building == 1:
		open_general()
	else:
		if merchant_refresh != render_merchant or not is_instance_valid(merchant_timer):
			merchant_selected = ""
			merchant_amount = 1
		render_merchant()

func gear_offers() -> void:
	merchant_selected = ""
	render_equipment_buy()

func open_general(selling: bool = false) -> void:
	general_selling = selling
	merchant_selected = ""
	merchant_amount = 1
	render_general()

func general_catalog(snapshot: Dictionary, stock: Dictionary) -> Dictionary:
	if general_selling:
		return MarketRules.sellable(snapshot, 1)
	var catalog := {}
	for id in ["Small Healing Potion", "Medium Healing Potion", Items.STAMINA, Items.ANTIDOTE, Items.RETURN]:
		catalog[id] = {"item": id, "quantity": MarketRules.supply_stock(stock, id),
			"unit": int(ui.game.content.items[id]), "rarity": Items.DEFINITIONS[id].rarity}
	return catalog

func shop_header(heading: String, exit: Callable, mode_switch: Callable = Callable(), next_mode: String = "") -> void:
	var header: HBoxContainer = ui.navigation.open_page(heading, exit)
	if not mode_switch.is_valid():
		ui.navigation.add_wallet()
		return
	var balance: HBoxContainer = ui.navigation.wallet_balance()
	var wallet: Button = ui.button_on(header, "", mode_switch)
	balance.add_child(UiSkin.label(next_mode, 16, UiSkin.GOLD))
	wallet.add_child(balance)
	wallet.custom_minimum_size.x = balance.get_combined_minimum_size().x + 26
	balance.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	balance.alignment = BoxContainer.ALIGNMENT_CENTER
	wallet.accessibility_name = balance.accessibility_name + ". Switch to " + next_mode
	wallet.tooltip_text = "Switch to " + next_mode
	header.move_child(wallet, 1)

func shop_mode(mode: String, epoch: int, refresh: Callable) -> void:
	var bar: HBoxContainer = ui.top_row()
	if mode.is_empty():
		bar.alignment = BoxContainer.ALIGNMENT_END
	else:
		var title := UiSkin.title(mode, 21)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.add_child(title)
	track_shop(bar, epoch, refresh)

func track_shop(bar: HBoxContainer, epoch: int, refresh: Callable) -> void:
	merchant_timer = UiSkin.label("", 14, UiSkin.MUTED)
	merchant_timer.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(merchant_timer)
	merchant_epoch = epoch
	merchant_revision = ui.game.slot.revision
	merchant_refresh = refresh
	merchant_countdown()

func shop_grid(cell_size: Vector2) -> ChoiceGrid:
	var deck := ChoiceGrid.new()
	ui.scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	deck.column_viewport = ui.scroll
	deck.column_limit = 6
	deck.cell_size = cell_size
	deck.gap = 7
	deck.icon_height = 40
	ui.rows.add_child(deck)
	return deck

func shop_inspector() -> VBoxContainer:
	var pane: VBoxContainer = ui.inset_column(ui.body, UiSkin.PANEL, 275, 11)
	ui.scroll.size_flags_stretch_ratio = 2.1
	pane.get_parent().size_flags_stretch_ratio = 1.0
	return pane

func shop_details(pane: VBoxContainer) -> VBoxContainer:
	pane.add_child(HSeparator.new())
	var details: ScrollContainer = ui.navigation.scroll_list(pane)
	details.custom_minimum_size.y = 48
	var copy := VBoxContainer.new()
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_child(copy)
	return copy

func render_general() -> void:
	var snapshot: Dictionary = ui.game.slot
	var stock := MarketRules.stock(snapshot.duplicate(), ui.game.content, ui.game.time())
	var mode := "Sell" if general_selling else "Buy"
	var next_mode := "Buy" if general_selling else "Sell"
	shop_header("General Shop", ui.close_panel, open_general.bind(not general_selling), next_mode)
	shop_mode(mode, stock.window, render_general)
	var catalog := general_catalog(snapshot, stock)
	var deck := shop_grid(Vector2(95, 118))
	if merchant_selected not in catalog:
		merchant_selected = "" if catalog.is_empty() else catalog.keys().front()
		merchant_amount = 1
	for key in catalog:
		var entry: Dictionary = catalog[key]
		var unavailable: bool = entry.quantity <= 0
		deck.choice(entry.item, Art.icon(Art.item_icon(entry.item)), "Sold out" if unavailable else "",
			ui.click_for.bind(ui.panel, select_offer.bind(key)), true,
			UiSkin.RARITY[entry.rarity], key == merchant_selected, false, [int(entry.unit)])
	var pane := shop_inspector()
	if catalog.is_empty():
		pane.add_child(UiSkin.label("No items available to sell.", 17, UiSkin.MUTED))
		return
	var entry: Dictionary = catalog[merchant_selected]
	var id: String = entry.item
	var item: Dictionary = Items.DEFINITIONS.get(id, {})
	ui.illustrated_line(pane, Art.item_icon(id), id, "" if item.is_empty() else ui.game.content.rarities[entry.rarity], 52)
	var copy := shop_details(pane)
	var description: String = ui.item_description(id)
	ui.inspect_line(copy, description, UiSkin.TEXT)
	ui.coin_line(copy, "Sell price" if general_selling else "Unit price", entry.unit)
	if not general_selling:
		ui.inspect_line(copy, "Stock: %d" % entry.quantity, UiSkin.TEXT)
	ui.inspect_line(copy, "Owned: %d" % snapshot.items.get(id, 0), UiSkin.TEXT)
	@warning_ignore("integer_division")
	var maximum: int = (mini(entry.quantity, (MarketRules.MAX_MONEY - snapshot.bronze) / entry.unit)
		if general_selling else MarketRules.max_supply(snapshot, stock, ui.game.content, id))
	merchant_controls = VBoxContainer.new()
	pane.add_child(merchant_controls)
	merchant_controls.add_child(UiSkin.label("Quantity", 15, UiSkin.MUTED))
	var action := "Sell" if general_selling else "Purchase"
	build_quantity(maximum, entry.unit, action, submit_general.bind(merchant_selected, int(entry.unit), stock.window, ui.panel))

func submit_general(key: String, quoted_unit: int, epoch: int, origin: PanelContainer, approved_rare: bool = false) -> void:
	if ui.panel != origin or ui.game.world != "Interior" or ui.game.building != 1 or not ui.game.slot.raid.is_empty():
		return
	var next: Dictionary = ui.game.slot.duplicate(true)
	var stock := MarketRules.stock(next, ui.game.content, ui.game.time())
	var entry: Dictionary = general_catalog(next, stock).get(key, {})
	var quantity := merchant_amount
	if stock.window != epoch or entry.get("unit", -1) != quoted_unit:
		render_general()
		ui.message_in_panel("The shop changed. Review the current price and quantity.")
		return
	var valid := false
	if general_selling:
		var selection := {key: quantity}
		var quote := MarketRules.sale_quote(next, 1, selection)
		if quote.get("rare", false) and not approved_rare:
			ui.show_confirmation("Sell high-rarity loot?", "%s ×%d" % [entry.item, quantity], "Confirm sale",
				submit_general.bind(key, quoted_unit, epoch, origin, true), "", "crown", quote.total)
			return
		valid = MarketRules.sell(next, 1, selection, epoch, approved_rare)
	else:
		valid = MarketRules.buy_supply(next, ui.game.content, entry.item, quantity)
	if valid and ui.game.commit(next):
		merchant_amount = 1
		render_general()
		ui.message_in_panel("%s ×%d %s" % ["Sold" if general_selling else "Purchased", quantity, entry.item])
	else:
		ui.message_in_panel("Check the current price, available items, and wallet." if not valid else ui.game.message)

func render_merchant() -> void:
	ui.open_panel("Buy Potions")
	ui.navigation.header_exit(ui.service, "Close Buy Potions")
	ui.navigation.add_wallet()
	ui.modal_back = ui.service
	var header: HBoxContainer = ui.top_row()
	header.add_theme_constant_override("separation", 12)
	ui.feedback.reparent(header)
	ui.feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.feedback.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ui.footer.hide()
	var snapshot: Dictionary = ui.game.slot.duplicate(true)
	var stock := MarketRules.stock(snapshot, ui.game.content, ui.game.time())
	track_shop(header, stock.window, render_merchant)
	var deck: GridContainer = ui.navigation.grid(true)
	deck.cell_size = Vector2(142, 158)
	deck.stretch_cards = true
	supply_cards(deck, stock)

func merchant_countdown() -> void:
	if not is_instance_valid(merchant_timer) or not merchant_timer.is_visible_in_tree():
		return
	var now := Rules.now(ui.game.slot, ui.game.time())
	var remaining := Rules.WINDOW - now % Rules.WINDOW
	@warning_ignore("integer_division")
	merchant_timer.text = "Restock in %02d:%02d" % [remaining / 60, remaining % 60]
	var epoch := MarketRules.window(now)
	var live_change: bool = merchant_revision != ui.game.slot.revision
	var rotated := merchant_epoch != epoch
	if merchant_epoch != -1 and (rotated or live_change):
		merchant_epoch = epoch
		merchant_revision = ui.game.slot.revision
		refresh_merchant_window.call_deferred(ui.panel, rotated)

func refresh_merchant_window(origin: PanelContainer, rotated: bool) -> void:
	if ui.panel == origin and is_instance_valid(merchant_timer) and merchant_timer.is_visible_in_tree():
		merchant_refresh.call()
		if rotated:
			ui.message_in_panel("Stock refreshed.")

func select_offer(id: String) -> void:
	merchant_selected = id
	merchant_amount = 1
	merchant_refresh.call()

func merchant_card(deck: GridContainer, title_value: String, key: String, icon: String, rarity: int, lines: Array) -> void:
	deck.choice(title_value, Art.icon(icon), "", ui.click_for.bind(ui.panel, select_offer.bind(key)), true,
		UiSkin.RARITY[rarity], key == merchant_selected, false, lines)

func supply_cards(deck: GridContainer, stock: Dictionary) -> void:
	var allowed: Array = ui.game.content.items.keys() if ui.game.building == 3 else [
		"Small Healing Potion", "Medium Healing Potion", Items.STAMINA, Items.ANTIDOTE, Items.RETURN]
	var items := allowed
	if items.is_empty():
		ui.info("This merchant has no items in stock.")
		return
	if merchant_selected not in items:
		merchant_selected = items.front()
	for id in items:
		var item: Dictionary = Items.DEFINITIONS[id]
		merchant_card(deck, id, id, item.icon, item.rarity, [
			ui.game.content.rarities[item.rarity], int(item.price), "%d in stock" % MarketRules.supply_stock(stock, id)])
	var id := merchant_selected
	var item: Dictionary = Items.DEFINITIONS[id]
	var pane: VBoxContainer = ui.inspector(id, item.icon, false, 0.40, 58, true, UiSkin.RARITY[item.rarity])
	merchant_controls = ui.detail_action_row
	ui.inspect_line(pane, ui.game.content.rarities[item.rarity], UiSkin.RARITY[item.rarity])
	ui.inspect_line(pane, ui.item_description(id), UiSkin.TEXT)
	ui.inspect_line(pane, "Owned %d  ·  Stock %d" % [ui.game.slot.items.get(id, 0), MarketRules.supply_stock(stock, id)])
	ui.coin_line(pane, "Each", item.price)
	var maximum := MarketRules.max_supply(ui.game.slot, stock, ui.game.content, id)
	build_quantity(maximum, item.price, "Buy", confirm_supply_purchase.bind(id, stock.window, ui.panel))

func build_quantity(maximum: int, unit: int, action: String, complete: Callable, inline_action: bool = false) -> void:
	if inline_action:
		shop_total(0)
	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 4 if inline_action else 7)
	merchant_controls.add_child(controls)
	quantity_minus = ui.button_on(controls, "-", func(): set_quantity(merchant_amount - 1, maximum, unit))
	quantity_minus.custom_minimum_size = Vector2(45, 46)
	quantity_label = UiSkin.label("", 18)
	quantity_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quantity_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	quantity_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	controls.add_child(quantity_label)
	quantity_plus = ui.button_on(controls, "+", func(): set_quantity(merchant_amount + 1 if merchant_amount < maximum else maximum, maximum, unit))
	quantity_plus.custom_minimum_size = Vector2(45, 46)
	quantity_max = ui.button_on(controls, "Max", set_quantity.bind(maximum, maximum, unit))
	quantity_max.custom_minimum_size = Vector2(50 if inline_action else 55, 46)
	if inline_action:
		for step in [quantity_minus, quantity_plus]:
			step.add_theme_font_override("font", ThemeDB.fallback_font)
			step.add_theme_font_size_override("font_size", 20)
		purchase_button = ui.button_on(controls, action, complete, true, true)
		purchase_button.custom_minimum_size = Vector2(60, 46)
	else:
		build_shop_total(0, action if maximum > 0 else "Unavailable", complete)
	set_quantity(merchant_amount, maximum, unit)

func build_shop_total(total: int, action: String, complete: Callable, enabled: bool = true) -> void:
	shop_total(total)
	purchase_button = ui.button_on(merchant_controls, action, complete, enabled, true)

func shop_total(total: int) -> void:
	merchant_controls.add_child(HSeparator.new())
	var totals := HBoxContainer.new()
	merchant_controls.add_child(totals)
	var title := UiSkin.label("Total", 16, UiSkin.GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	totals.add_child(title)
	total_currency = ui.currency_row(total)
	totals.add_child(total_currency)

func set_quantity(amount: int, maximum: int, unit: int) -> void:
	merchant_amount = clampi(amount, mini(1, maximum), maximum)
	quantity_label.text = str(merchant_amount)
	ui.fill_currency(total_currency, unit * merchant_amount, 15, 19)
	quantity_minus.disabled = merchant_amount <= 1
	quantity_plus.disabled = merchant_amount >= maximum
	quantity_max.disabled = merchant_amount >= maximum
	purchase_button.disabled = maximum <= 0

func confirm_supply_purchase(id: String, epoch: int, origin: PanelContainer) -> void:
	if ui.panel != origin or ui.game.world != "Interior" or ui.game.building not in [1, 3]:
		return
	var next: Dictionary = ui.game.slot.duplicate(true)
	var stock := MarketRules.stock(next, ui.game.content, ui.game.time())
	var quantity := merchant_amount
	if stock.window != epoch:
		render_merchant()
		ui.message_in_panel("Stock refreshed. Check the new quantities.")
	elif not MarketRules.buy_supply(next, ui.game.content, id, quantity):
		ui.message_in_panel("Check funds and remaining stock.")
	elif ui.game.commit(next):
		merchant_amount = 1
		render_merchant()
		ui.message_in_panel("Purchased %d × %s" % [quantity, id])
	else:
		ui.message_in_panel(ui.game.message)

func purchase_catalog(stock: Dictionary) -> Dictionary:
	var catalog := {}
	for index in stock.offers.size():
		var offer: Dictionary = stock.offers[index]
		var gear: Dictionary = offer.gear
		catalog[gear.id] = {"gear": gear, "quantity": 0 if offer.bought else 1,
			"unit": MarketRules.gear_price(gear), "index": index}
	return catalog

func equipment_sale_catalog(snapshot: Dictionary) -> Dictionary:
	var groups := {}
	var catalog := MarketRules.sellable(snapshot, 4)
	for key in catalog:
		var entry: Dictionary = catalog[key]
		var gear: Dictionary = entry.gear
		var signature := JSON.stringify([ui.gear_display_name(gear), gear["class"], gear.slot, gear.rarity,
			gear.required, gear.upgrade, Equipment.primary_value(gear), gear.get("modifiers", {}),
			gear.get("advance_bonus", {}), gear.get("enchant", 0), entry.unit])
		if not groups.has(signature):
			groups[signature] = {"gear": gear, "quantity": 0, "unit": entry.unit, "sale_ids": []}
		var group: Dictionary = groups[signature]
		group.sale_ids.append(key)
		group.quantity += 1
	return groups

func render_equipment_buy() -> void:
	render_equipment_shop(false)

func render_equipment_sell() -> void:
	render_equipment_shop(true)

func render_equipment_shop(selling: bool) -> void:
	var snapshot: Dictionary = ui.game.slot
	var epoch := MarketRules.window(Rules.now(snapshot, ui.game.time()))
	var catalog: Dictionary
	if selling:
		catalog = equipment_sale_catalog(snapshot)
		shop_header("Adventurers' Guild", sell_return)
	else:
		catalog = purchase_catalog(MarketRules.stock(snapshot.duplicate(), ui.game.content, ui.game.time()))
		shop_header("Buy Equipments", ui.service)
	var refresh := render_equipment_sell if selling else render_equipment_buy
	shop_mode("Sell Equipment" if selling else "", epoch, refresh)
	var deck := shop_grid(Vector2(108, 128))
	var pane := shop_inspector()
	if catalog.is_empty():
		ui.inspect_line(pane, "No eligible equipment to sell." if selling else "No equipment in stock.", UiSkin.TEXT)
		return
	if merchant_selected not in catalog:
		merchant_selected = catalog.keys().front()
		merchant_amount = 1
	var selected := merchant_selected
	for key in catalog:
		var entry: Dictionary = catalog[key]
		var gear: Dictionary = entry.gear
		var lines := [int(entry.unit)]
		if entry.quantity == 0:
			lines.append("Sold out")
		elif selling and entry.quantity > 1:
			lines.append("x%d available" % entry.quantity)
		deck.choice(ui.gear_display_name(gear), Art.icon(Art.gear_art(gear)), ui.rarity_name(gear),
			ui.click_for.bind(ui.panel, select_offer.bind(key)), true, UiSkin.RARITY[gear.rarity], key == selected, false, lines)
	var entry: Dictionary = catalog[selected]
	var gear: Dictionary = entry.gear
	ui.illustrated_line(pane, Art.gear_art(gear), ui.gear_display_name(gear), "", 46)
	var details := shop_details(pane)
	ui.coin_line(details, "Sell price" if selling else "Unit price", entry.unit)
	ui.inspect_line(details, ("%d available" if selling else "Stock: %d") % entry.quantity, UiSkin.TEXT)
	ui.gear_details(details, gear, "Merchant")
	merchant_controls = VBoxContainer.new()
	pane.add_child(merchant_controls)
	if selling:
		@warning_ignore("integer_division")
		var maximum := mini(entry.quantity, (MarketRules.MAX_MONEY - snapshot.bronze) / int(entry.unit))
		build_quantity(maximum, entry.unit, "Sell",
			request_equipment_sale.bind(entry.sale_ids, entry.unit, epoch, ui.panel), true)
	else:
		var problem := ""
		if entry.quantity <= 0:
			problem = "Sold out"
		elif snapshot.bronze < entry.unit:
			problem = "Insufficient funds"
		elif not Equipment.can_acquire(snapshot, gear):
			problem = "Gear pack is full"
		build_shop_total(entry.unit, "Purchase" if problem.is_empty() else problem,
			buy_gear.bind(entry.index, selected, entry.unit, epoch, ui.panel), problem.is_empty())

func buy_gear(index: int, expected: String, quoted_unit: int, epoch: int, origin: PanelContainer) -> void:
	if ui.panel != origin or ui.game.world != "Interior" or ui.game.building != 2:
		return
	var next: Dictionary = ui.game.slot.duplicate(true)
	var stock := MarketRules.stock(next, ui.game.content, ui.game.time())
	if stock.window != epoch or index < 0 or index >= stock.offers.size() or stock.offers[index].gear.id != expected \
			or MarketRules.gear_price(stock.offers[index].gear) != quoted_unit:
		render_equipment_buy()
		ui.message_in_panel("Stock changed. Check the current offer.")
	elif not MarketRules.buy_gear(next, index):
		ui.message_in_panel("Check funds, room in your pack, and remaining stock.")
	elif ui.game.commit(next):
		render_equipment_buy()
		ui.message_in_panel("Gear purchased.")
	else:
		ui.message_in_panel(ui.game.message)

func request_equipment_sale(ids: Array, unit: int, epoch: int, origin: PanelContainer) -> void:
	var selection := {}
	for key in ids.slice(0, merchant_amount):
		selection[key] = 1
	submit_equipment_sale(selection, unit, epoch, origin)

func submit_equipment_sale(selection: Dictionary, quoted_unit: int, epoch: int, origin: PanelContainer,
		approved: bool = false) -> void:
	if ui.panel != origin or ui.game.world != "Interior" or ui.game.building != 4 or not ui.game.slot.raid.is_empty():
		return
	var snapshot: Dictionary = ui.game.slot
	var quote := MarketRules.sale_quote(snapshot, 4, selection)
	if MarketRules.window(Rules.now(snapshot, ui.game.time())) != epoch or quote.is_empty() \
			or selection.keys().any(func(key): return quote.catalog[key].unit != quoted_unit):
		render_equipment_sell()
		ui.message_in_panel("The sale changed. Check the current equipment and price.")
		return
	if quote.rare and not approved:
		var entry: Dictionary = quote.catalog[selection.keys().front()]
		ui.show_confirmation("Sell high-rarity loot?", "%s x%d" % [sale_name(entry), quote.count], "Confirm sale",
			submit_equipment_sale.bind(selection, quoted_unit, epoch, origin, true), "", sale_icon(entry), quote.total)
		return
	execute_sale(4, selection, quote.total, snapshot.revision, approved)

func sell() -> void:
	if ui.game.building == 1:
		open_general(true)
	else:
		begin_sell(ui.service)

func begin_sell(origin: Callable) -> void:
	if ui.game.world != "Interior" or ui.game.building not in MarketRules.SELL_MERCHANTS:
		return
	sell_return = origin
	if ui.game.building == 4:
		merchant_selected = ""
		merchant_amount = 1
		render_equipment_sell()
		return
	sale_selection.clear()
	sale_item = ""
	sale_bulk = false
	sale_quantity = 1
	sell_panel()

func sale_name(line: Dictionary) -> String:
	return ui.gear_display_name(line.gear) if line.has("gear") else line.item

func sale_icon(line: Dictionary) -> String:
	return Art.gear_art(line.gear) if line.has("gear") else Art.item_icon(line.item)

func sell_panel() -> void:
	var merchant: int = ui.game.building
	if merchant == 4:
		render_equipment_sell()
		return
	var catalog := MarketRules.sellable(ui.game.slot, merchant)
	ui.open_panel("Sell Items" if merchant == 2 else Art.NPC[merchant][0] + " · Sell Loot")
	ui.option("Back", sell_return)
	ui.navigation.add_wallet()
	var header: HBoxContainer = ui.top_row()
	header.add_child(UiSkin.title("Sellable items", 17))
	if merchant != 2:
		ui.button_on(ui.footer, "Buyback", buyback_panel)
	if catalog.is_empty():
		ui.info("No eligible materials. This merchant buys upgrade materials." if merchant == 2 else
			"No eligible loot. This merchant buys trophies and unused supplies.")
		return
	if sale_item not in catalog:
		sale_item = catalog.keys().front()
		sale_quantity = 1
	ui.button_on(ui.footer, "Bulk select", bulk_choices, true, sale_bulk)
	if sale_bulk:
		var tools: HBoxContainer = ui.top_row()
		ui.button_on(tools, "Quick selection", bulk_choices)
		ui.button_on(tools, "Clear selection", clear_sale_selection, not sale_selection.is_empty())
		var quote := MarketRules.sale_quote(ui.game.slot, merchant, sale_selection)
		if not quote.is_empty():
			ui.coin_line(tools, "%d selected · Total" % quote.count, quote.total)
	var deck: GridContainer = ui.grid()
	deck.cell_size = Vector2(143, 151)
	deck.stretch_cards = true
	deck.column_limit = 4
	for key in catalog:
		var line: Dictionary = catalog[key]
		var chosen: bool = key == sale_item
		var summary := "×%d available" % line.quantity
		if sale_bulk and sale_selection.has(key):
			summary = "×%d selected" % sale_selection[key]
		deck.choice(sale_name(line), Art.icon(sale_icon(line)), "", ui.click_for.bind(ui.panel, pick_sale.bind(key)),
			true, UiSkin.RARITY[line.rarity], chosen, false, [ui.game.content.rarities[line.rarity], summary, int(line.unit)])
	var line: Dictionary = catalog[sale_item]
	var sheet: VBoxContainer = ui.inspector(sale_name(line), sale_icon(line), false, 0.39, 55, true, UiSkin.RARITY[line.rarity])
	var description: String = ui.item_description(line.item)
	if line.item == MarketRules.UPGRADE_MATERIAL:
		description = "Recovered in the dungeon. Used for weapon crafting and equipment advancement."
	ui.inspect_line(sheet, description)
	ui.coin_line(sheet, "Sell value each", line.unit)
	var controls: VBoxContainer = ui.detail_action_row
	var quantity := HBoxContainer.new()
	controls.add_child(quantity)
	ui.button_on(quantity, "−", adjust_sale.bind(-1), sale_quantity > 1)
	quantity.add_child(UiSkin.title("×%d" % sale_quantity, 17))
	ui.button_on(quantity, "+", adjust_sale.bind(1), sale_quantity < line.quantity)
	ui.button_on(quantity, "Max", adjust_sale.bind(line.quantity - sale_quantity), sale_quantity < line.quantity)
	if sale_bulk:
		ui.button_on(controls, "Set selected quantity", set_sale_quantity)
		ui.button_on(ui.footer, "Review sale", review_sale.bind(sale_selection.duplicate()), not sale_selection.is_empty(), true)
	else:
		ui.coin_line(controls, "Total", line.unit * sale_quantity)
		ui.button_on(ui.footer, "Review sale", review_sale.bind({sale_item: sale_quantity}), true, true)

func bulk_choices() -> void:
	var dialog: VBoxContainer = ui.open_dialog("Bulk select")
	if dialog == null:
		return
	ui.button_on(dialog, "Monster drops", func():
		ui.dismiss_confirmation()
		select_monster_drops())
	ui.button_on(dialog, "Clear selection", func():
		ui.dismiss_confirmation()
		clear_sale_selection())
	ui.button_on(ui.dialog_actions(dialog), "Cancel", ui.dismiss_confirmation)

func select_monster_drops() -> void:
	sale_bulk = true
	sale_selection.clear()
	var catalog := MarketRules.sellable(ui.game.slot, ui.game.building)
	for key in catalog:
		var row: Dictionary = catalog[key]
		if Economy.MATERIAL_RESALE.has(row.item):
			sale_selection[key] = row.quantity
	sale_quantity = sale_selection.get(sale_item, 1)
	sell_panel()

func set_sale_bulk(enabled: bool) -> void:
	sale_bulk = enabled
	sale_selection.clear()
	sell_panel()

func pick_sale(id: String) -> void:
	var catalog := MarketRules.sellable(ui.game.slot, ui.game.building)
	if not catalog.has(id):
		return
	sale_item = id
	if sale_bulk:
		if sale_selection.has(id):
			sale_selection.erase(id)
		else:
			sale_selection[id] = catalog[id].quantity
	sale_quantity = sale_selection.get(id, 1)
	sell_panel()

func adjust_sale(delta: int) -> void:
	var catalog := MarketRules.sellable(ui.game.slot, ui.game.building)
	if not catalog.has(sale_item):
		return
	sale_quantity = clampi(sale_quantity + delta, 1, catalog[sale_item].quantity)
	sell_panel()

func set_sale_quantity() -> void:
	sale_selection[sale_item] = sale_quantity
	sell_panel()

func select_all_sale() -> void:
	sale_selection.clear()
	var catalog := MarketRules.sellable(ui.game.slot, ui.game.building)
	for key in catalog:
		sale_selection[key] = catalog[key].quantity
	sale_quantity = sale_selection.get(sale_item, 1)
	sell_panel()

func clear_sale_selection() -> void:
	sale_selection.clear()
	sale_quantity = 1
	sell_panel()

func review_sale(selection: Dictionary) -> void:
	var merchant: int = ui.game.building
	var quote := MarketRules.sale_quote(ui.game.slot, merchant, selection)
	if quote.is_empty():
		ui.message_in_panel("Check the selected items and quantities.")
		return
	ui.open_panel("Confirm loot sale")
	ui.coin_line(ui.top_row(), "%d items · Total proceeds" % quote.count, quote.total)
	for key in selection:
		var line: Dictionary = quote.catalog[key]
		var row: VBoxContainer = ui.inset_column(ui.rows)
		ui.illustrated_line(row, sale_icon(line), sale_name(line), "Quantity %d · %s" % [
			selection[key], ui.game.content.rarities[line.rarity]], 30)
		ui.coin_line(row, "Proceeds", line.unit * selection[key])
	ui.option("Back", sell_panel)
	ui.navigation.add_wallet()
	var revision: int = ui.game.slot.revision
	var action := execute_sale.bind(merchant, selection, quote.total, revision, quote.rare)
	if quote.rare:
		ui.button_on(ui.footer, "Review rare items", func():
			ui.show_confirmation("Sell high-rarity loot?", "This sale includes Epic, Legendary or Mythic items.",
				"Confirm sale", action, "", "crown", quote.total), true, true)
	else:
		ui.button_on(ui.footer, "Confirm sale", action, true, true)

func execute_sale(merchant: int, selection: Dictionary, amount: int, revision: int, approve_rare: bool) -> void:
	if ui.game.world != "Interior" or ui.game.building != merchant or ui.game.slot.revision != revision:
		return
	var next: Dictionary = ui.game.slot.duplicate(true)
	var quote := MarketRules.sale_quote(next, merchant, selection)
	if quote.get("total", -1) != amount or not MarketRules.sell(next, merchant, selection, MarketRules.window(ui.game.time()), approve_rare):
		ui.message_in_panel("Sale could not be completed.")
		return
	if ui.game.commit(next):
		sale_selection.clear()
		sale_quantity = 1
		if merchant == 4:
			merchant_amount = 1
		sell_panel()
		if merchant == 4:
			ui.message_in_panel("Equipment sold.")
		else:
			ui.panel_money("Sold for", amount)
	else:
		ui.message_in_panel(ui.game.message)

func buyback_panel() -> void:
	var merchant: int = ui.game.building
	var epoch := MarketRules.window(ui.game.time())
	ui.open_panel("Buyback")
	ui.option("Back", render_general if merchant == 1 else sell_panel)
	ui.navigation.add_wallet()
	var left: int = Rules.WINDOW - ui.game.time() % Rules.WINDOW
	ui.info("Buy back at the original sale value. Restock in %02d:%02d." % [floori(left / 60.0), left % 60])
	var found := false
	var saved: Dictionary = ui.game.slot.get("buyback", {})
	if saved.get("epoch", -1) == epoch:
		var newest: Array = saved.entries.keys()
		newest.reverse()
		for id in newest:
			var entry: Dictionary = saved.entries[id]
			if entry.merchant != merchant:
				continue
			found = true
			var sheet: VBoxContainer = ui.inset_column(ui.rows)
			ui.illustrated_line(sheet, sale_icon(entry), sale_name(entry), "Quantity %d" % entry.quantity, 28)
			if entry.has("gear"):
				ui.gear_details(sheet, entry.gear, "Buyback")
			ui.coin_line(sheet, "Original sale price", entry.price)
			ui.button_on(sheet, "Buy back", confirm_buyback.bind(merchant, id, entry, epoch), ui.game.slot.bronze >= entry.price)
	if not found:
		ui.info("No items available to buy back.")

func confirm_buyback(merchant: int, id: String, entry: Dictionary, epoch: int) -> void:
	ui.show_confirmation("Buy this item back?", "%s ×%d" % [sale_name(entry), entry.quantity], "Buy back", func():
		var next: Dictionary = ui.game.slot.duplicate(true)
		if ui.game.world == "Interior" and ui.game.building == merchant and epoch == MarketRules.window(ui.game.time()) and MarketRules.buyback(next, merchant, id, epoch) and ui.game.commit(next):
			buyback_panel()
			ui.message_in_panel("Item restored.")
		else:
			ui.message_in_panel("Check available funds, inventory space, and restock time."),
		"", sale_icon(entry), entry.price)
