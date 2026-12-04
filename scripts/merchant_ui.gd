extends RefCounted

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
var merchant_mode := ""
var merchant_selected := ""
var merchant_amount := 1
var merchant_timer: Label
var merchant_epoch := -1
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
	open_merchant("Supplies")

func gear_offers() -> void:
	open_merchant("Equipment")

func open_merchant(mode: String) -> void:
	if merchant_mode != mode or not is_instance_valid(merchant_timer):
		merchant_selected = ""
		merchant_amount = 1
	merchant_mode = mode
	render_merchant()

func render_merchant() -> void:
	var merchant_name: String = Art.NPC[ui.game.building][0]
	ui.open_panel(merchant_name + "  ·  " + merchant_mode, roundi(ui.view_safe.size.x) - 44, 502)
	var heading := HBoxContainer.new()
	var title_node := ui.stack.get_child(0) as Label
	ui.stack.add_child(heading)
	title_node.reparent(heading)
	title_node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui.stack.move_child(heading, 0)
	var close: Button = ui.button_on(heading, "Close", ui.service)
	close.custom_minimum_size = Vector2(76, 48)
	ui.modal_back = ui.service
	var header: HBoxContainer = ui.top_row()
	header.add_theme_constant_override("separation", 12)
	if ui.game.building in MarketRules.SELL_MERCHANTS:
		ui.button_on(header, "Buy", render_merchant, true, true)
		ui.button_on(header, "Sell", begin_sell.bind(render_merchant))
	ui.feedback.reparent(header)
	ui.feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.feedback.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(ui.currency_row(ui.game.slot.bronze, 16, 22))
	ui.footer.hide()
	merchant_timer = UiSkin.label("", 14, UiSkin.MUTED)
	merchant_timer.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(merchant_timer)
	var snapshot: Dictionary = ui.game.slot.duplicate(true)
	var stock := MarketRules.stock(snapshot, ui.game.content, ui.game.time())
	merchant_epoch = stock.window
	merchant_countdown()
	var deck: GridContainer = ui.grid()
	deck.cell_size = Vector2(142, 158)
	deck.stretch_cards = true
	if merchant_mode == "Supplies":
		supply_cards(deck, stock)
	else:
		gear_cards(deck, stock)

func merchant_countdown() -> void:
	if not is_instance_valid(merchant_timer) or not merchant_timer.is_visible_in_tree():
		return
	var remaining: int = Rules.WINDOW - ui.game.time() % Rules.WINDOW
	@warning_ignore("integer_division")
	merchant_timer.text = "Restock in %02d:%02d" % [remaining / 60, remaining % 60]
	var epoch := MarketRules.window(ui.game.time())
	if merchant_epoch != -1 and merchant_epoch != epoch:
		merchant_epoch = epoch
		refresh_merchant_window.call_deferred(ui.panel)

func refresh_merchant_window(origin: PanelContainer) -> void:
	if ui.panel == origin and is_instance_valid(merchant_timer) and merchant_timer.is_visible_in_tree():
		render_merchant()
		ui.message_in_panel("Stock refreshed.")

func select_offer(id: String) -> void:
	merchant_selected = id
	merchant_amount = 1
	render_merchant()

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
	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 7)
	merchant_controls.add_child(controls)
	quantity_minus = ui.button_on(controls, "−", adjust_quantity.bind(-1, maximum, int(item.price)))
	quantity_minus.custom_minimum_size = Vector2(48, 48)
	quantity_label = UiSkin.label("", 18)
	quantity_label.custom_minimum_size.x = 34
	quantity_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	quantity_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	controls.add_child(quantity_label)
	quantity_plus = ui.button_on(controls, "+", adjust_quantity.bind(1, maximum, int(item.price)))
	quantity_plus.custom_minimum_size = Vector2(48, 48)
	quantity_max = ui.button_on(controls, "Max", adjust_quantity.bind(maximum, maximum, int(item.price)))
	quantity_max.custom_minimum_size = Vector2(58, 48)
	var totals := HBoxContainer.new()
	merchant_controls.add_child(totals)
	totals.add_child(UiSkin.label("Total", 16, UiSkin.GOLD))
	total_currency = ui.currency_row(0)
	totals.add_child(total_currency)
	purchase_button = ui.button_on(merchant_controls, "Buy", confirm_supply_purchase.bind(id, stock.window, ui.panel), true, true)
	sync_purchase(maximum, item.price)
	if maximum == 0:
		purchase_button.text = "Sold out" if MarketRules.supply_stock(stock, id) == 0 else "Insufficient funds"

func adjust_quantity(delta: int, maximum: int, unit: int) -> void:
	merchant_amount = clampi(merchant_amount + delta, mini(1, maximum), maximum)
	sync_purchase(maximum, unit)

func sync_purchase(maximum: int, unit: int) -> void:
	merchant_amount = clampi(merchant_amount, mini(1, maximum), maximum)
	quantity_label.text = str(merchant_amount)
	ui.fill_currency(total_currency, unit * merchant_amount, 15, 19)
	quantity_minus.disabled = merchant_amount <= 1
	quantity_plus.disabled = merchant_amount >= maximum
	quantity_max.disabled = merchant_amount >= maximum
	purchase_button.disabled = maximum <= 0
	purchase_button.text = "Buy ×%d" % merchant_amount if maximum > 0 else "Unavailable"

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

func gear_cards(deck: GridContainer, stock: Dictionary) -> void:
	var offers: Array = stock.offers
	if offers.is_empty():
		ui.info("This merchant has no items in stock.")
		return
	if not offers.any(func(offer): return offer.gear.id == merchant_selected):
		merchant_selected = offers.front().gear.id
	for offer in offers:
		var gear: Dictionary = offer.gear
		merchant_card(deck, ui.gear_display_name(gear), gear.id, Art.gear_art(gear), gear.rarity, [
			"%s · T%d" % [ui.rarity_name(gear), gear.tier],
			MarketRules.gear_price(gear), "0 in stock" if offer.bought else "1 in stock"])
		if gear.id == merchant_selected:
			var pane: VBoxContainer = ui.inspector(ui.gear_display_name(gear), Art.gear_art(gear), false, 0.40, 58, true, UiSkin.RARITY[gear.rarity])
			merchant_controls = ui.detail_action_row
			ui.gear_details(pane, gear, "Offer")
			var price := MarketRules.gear_price(gear)
			ui.coin_line(merchant_controls, "Price", price)
			var problem := ""
			if offer.bought:
				problem = "Sold out"
			elif ui.game.slot.bronze < price:
				problem = "Insufficient funds"
			elif ui.game.slot.gear.size() >= MarketRules.GEAR_CAPACITY:
				problem = "Gear pack is full"
			ui.button_on(merchant_controls, "Buy gear" if problem.is_empty() else problem,
				buy_gear.bind(stock.offers.find(offer), gear.id, ui.panel), problem.is_empty(), true)

func buy_gear(index: int, expected: String, origin: PanelContainer) -> void:
	if ui.panel != origin or ui.game.world != "Interior" or ui.game.building != 2:
		return
	var next: Dictionary = ui.game.slot.duplicate(true)
	var stock := MarketRules.stock(next, ui.game.content, ui.game.time())
	if index < 0 or index >= stock.offers.size() or stock.offers[index].gear.id != expected:
		render_merchant()
		ui.message_in_panel("Stock refreshed. Select an offer from the new list.")
	elif not MarketRules.buy_gear(next, index):
		ui.message_in_panel("Check funds, room in your pack, and remaining stock.")
	elif ui.game.commit(next):
		render_merchant()
		ui.message_in_panel("Gear purchased.")
	else:
		ui.message_in_panel(ui.game.message)

func sell() -> void:
	begin_sell(ui.service)

func begin_sell(origin: Callable) -> void:
	if ui.game.world != "Interior" or ui.game.building not in MarketRules.SELL_MERCHANTS:
		return
	sell_return = origin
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
	var catalog := MarketRules.sellable(ui.game.slot, merchant)
	ui.open_panel("Adventurers’ Guild" if merchant == 4 else Art.NPC[merchant][0] + " · Sell Loot", 920, 506)
	if merchant == 4:
		ui.guild_journal.guild_tabs()
	if merchant != 4:
		var header: HBoxContainer = ui.top_row()
		header.add_child(UiSkin.title("Sellable items", 17))
		var spacer := Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		header.add_child(spacer)
		header.add_child(ui.currency_row(ui.game.slot.bronze, 15, 19))
	ui.option("Back", sell_return)
	ui.button_on(ui.footer, "Buyback", buyback_panel)
	if catalog.is_empty():
		ui.info("No eligible loot. Bring unused equipment here after an expedition." if merchant == 4 else
			("No eligible materials. This merchant buys upgrade materials." if merchant == 2 else "No eligible loot. This merchant buys trophies and unused supplies."))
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
	if line.has("gear"):
		ui.gear_details(sheet, line.gear, "Merchant")
	else:
		ui.inspect_line(sheet, ui.item_description(line.item))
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
	var choices := ["Lower-tier common gear", "Duplicate equipment"] if ui.game.building == 4 else ["Monster drops"]
	for choice in choices:
		ui.button_on(dialog, choice, func():
			ui.dismiss_confirmation()
			select_sale_group(choice))
	ui.button_on(dialog, "Clear selection", func():
		ui.dismiss_confirmation()
		clear_sale_selection())
	ui.button_on(ui.dialog_actions(dialog), "Cancel", ui.dismiss_confirmation)

func select_sale_group(choice: String) -> void:
	sale_bulk = true
	sale_selection.clear()
	var catalog := MarketRules.sellable(ui.game.slot, ui.game.building)
	var seen := {}
	for key in catalog:
		var row: Dictionary = catalog[key]
		if row.has("item"):
			if choice == "Monster drops" and Economy.MATERIAL_RESALE.has(row.item):
				sale_selection[key] = row.quantity
			continue
		var gear: Dictionary = row.gear
		if choice == "Duplicate equipment":
			var signature := JSON.stringify([gear["class"], gear.slot, gear.tier, gear.rarity, gear.upgrade, gear.enchant, gear.bonus, gear.get("modifiers", {})])
			if seen.has(signature):
				sale_selection[key] = 1
			seen[signature] = true
		elif gear.rarity == 0 and ui.game.slot.gear.any(func(other):
				return other["class"] == gear["class"] and other.slot == gear.slot and other.tier > gear.tier):
			sale_selection[key] = 1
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
	ui.open_panel("Confirm loot sale", 710, 466)
	ui.coin_line(ui.top_row(), "%d items · Total proceeds" % quote.count, quote.total)
	for key in selection:
		var line: Dictionary = quote.catalog[key]
		var row: VBoxContainer = ui.inset_column(ui.rows)
		ui.illustrated_line(row, sale_icon(line), sale_name(line), "Quantity %d · %s" % [
			selection[key], ui.game.content.rarities[line.rarity]], 30)
		ui.coin_line(row, "Proceeds", line.unit * selection[key])
	ui.option("Back", sell_panel)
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
		sell_panel()
		ui.panel_money("Sold for", amount)
	else:
		ui.message_in_panel(ui.game.message)

func buyback_panel() -> void:
	var merchant: int = ui.game.building
	var epoch := MarketRules.window(ui.game.time())
	ui.open_panel("Buyback", 760, 470)
	ui.coin_line(ui.top_row(), "Wallet", ui.game.slot.bronze)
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
	ui.option("Back", sell_panel)

func confirm_buyback(merchant: int, id: String, entry: Dictionary, epoch: int) -> void:
	ui.show_confirmation("Buy this item back?", "%s ×%d" % [sale_name(entry), entry.quantity], "Buy back", func():
		var next: Dictionary = ui.game.slot.duplicate(true)
		if ui.game.world == "Interior" and ui.game.building == merchant and epoch == MarketRules.window(ui.game.time()) and MarketRules.buyback(next, merchant, id, epoch) and ui.game.commit(next):
			buyback_panel()
			ui.message_in_panel("Item restored.")
		else:
			ui.message_in_panel("Check available funds, inventory space, and restock time."),
		"", sale_icon(entry), entry.price)
