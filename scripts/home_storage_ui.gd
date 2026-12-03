extends RefCounted

const Rules = preload("res://scripts/rules.gd")
const HomeStorage = preload("res://scripts/home_storage.gd")
const MarketRules = preload("res://scripts/market.gd")
const UiSkin = preload("res://scripts/ui_skin.gd")
const Art = preload("res://scripts/rpg_art.gd")

var ui
var storage_withdraw := false
var storage_sort := "Name"

func _init(interface) -> void:
	ui = interface

func rest() -> void:
	var next: Dictionary = ui.game.slot.duplicate(true)
	Rules.rest(next)
	if ui.game.commit(next):
		ui.message_in_panel("The party is fully rested.")
		ui.game.notify_user("The party is fully rested.")

func switch_storage(withdraw: bool) -> void:
	if ui.heading_text == "Home Storage" and is_instance_valid(ui.scroll):
		ui.scroll.scroll_vertical = 0
	storage_withdraw = withdraw
	storage()

func change_storage_sort(value: String) -> void:
	storage_sort = value
	storage()

func storage_value(piece: Dictionary) -> int:
	match storage_sort:
		"Rarity": return piece.rarity
		"Tier": return piece.tier
		"Upgrade": return piece.upgrade
		"Attack": return MarketRules.attack_bonus(piece)
		"Defense": return MarketRules.defense_bonus(piece)
	return piece.get("modifiers", {}).get(storage_sort, 0)

func inspect_storage_piece(piece: Dictionary, withdraw: bool) -> void:
	var previous_offset: int = ui.scroll.scroll_vertical
	ui.open_panel(ui.gear_display_name(piece), 620, 475)
	ui.gear_details(ui.rows, piece, "Storage")
	var full: bool = withdraw and ui.game.slot.gear.size() >= MarketRules.GEAR_CAPACITY
	if full:
		ui.info("Pack equipment is full.")
	var back_to_storage := func():
		storage()
		ui.restore_scroll(ui.scroll, previous_offset)
	ui.option("Back", back_to_storage)
	ui.button_on(ui.footer, "Withdraw" if withdraw else "Deposit", func():
		move_storage_gear(piece.id, withdraw)
		ui.restore_scroll(ui.scroll, previous_offset), not full, true)

func storage() -> void:
	ui.open_panel("Home Storage", 846, 506)
	var tabs: HBoxContainer = ui.top_row()
	ui.button_on(tabs, "Deposit", switch_storage.bind(false), true, not storage_withdraw)
	ui.button_on(tabs, "Withdraw", switch_storage.bind(true), true, storage_withdraw)
	var capacity_label := UiSkin.label("Pack equipment  %d / %d" % [ui.game.slot.gear.size(), MarketRules.GEAR_CAPACITY], 15, UiSkin.GOLD)
	capacity_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	capacity_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	capacity_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tabs.add_child(capacity_label)
	var source: Dictionary = ui.game.slot.storage if storage_withdraw else ui.game.slot.items
	var items: Array = source.keys().filter(func(item):
		return source[item] > 0 and (storage_withdraw or HomeStorage.stack_limit(ui.game.slot, item, false) > 0))
	items.sort()
	var equipment: Array = ui.game.slot.get("stored_gear", []) if storage_withdraw else HomeStorage.movable_gear(ui.game.slot)
	if items.is_empty() and equipment.is_empty():
		ui.info("Your storage is empty." if storage_withdraw else "Your pack has no items available to deposit.")
	if not items.is_empty():
		ui.rows.add_child(UiSkin.title("Supplies & materials", 17))
		var deck := storage_grid()
		for item in items:
			var available := HomeStorage.stack_limit(ui.game.slot, item, storage_withdraw) > 0
			ui.tile(deck, item, Art.item_icon(item), "×%d" % source[item], storage_quantity.bind(item, storage_withdraw), available)
	if not equipment.is_empty():
		ui.dropdown(tabs, ["Name", "Rarity", "Tier", "Upgrade", "Attack", "Defense"] + Rules.ATTRIBUTES, storage_sort, change_storage_sort, 134)
		for category in MarketRules.GEAR_SLOTS:
			var pieces := equipment.filter(func(piece): return piece.slot == category)
			if pieces.is_empty():
				continue
			ui.rows.add_child(UiSkin.title(category, 17))
			pieces.sort_custom(func(a, b):
				if a.get("favorite", false) != b.get("favorite", false):
					return a.get("favorite", false)
				if storage_sort == "Name" and ui.gear_display_name(a) != ui.gear_display_name(b):
					return ui.gear_display_name(a) < ui.gear_display_name(b)
				if storage_value(a) != storage_value(b):
					return storage_value(a) > storage_value(b)
				return str(a.id) < str(b.id))
			var deck := storage_grid()
			for piece in pieces:
				var stats := "ATK %d · DEF %d" % [MarketRules.attack_bonus(piece), MarketRules.defense_bonus(piece)]
				deck.choice(ui.gear_display_name(piece), Art.icon(Art.gear_art(piece)), "%s T%d" % [ui.rarity_name(piece), piece.tier],
					ui.click_for.bind(ui.panel, inspect_storage_piece.bind(piece, storage_withdraw)), true, UiSkin.RARITY[piece.rarity], false, false, [stats])
	if storage_withdraw and not ui.game.slot.overflow.is_empty():
		ui.rows.add_child(UiSkin.title("Protected rewards", 17))
		var deck := storage_grid()
		for piece in ui.game.slot.overflow:
			ui.tile(deck, ui.gear_short_name(piece), Art.gear_art(piece), "Collect",
				ui.gear_operation.bind(piece.id, "Collect"), true, UiSkin.RARITY[piece.rarity])
	ui.option("Back", ui.service)
	if not storage_withdraw:
		var can_deposit := not HomeStorage.full_stacks(ui.game.slot).is_empty() or not equipment.is_empty()
		ui.button_on(ui.footer, "Deposit All", confirm_deposit_all, can_deposit, true)

func storage_grid() -> GridContainer:
	var deck: GridContainer = ui.grid()
	deck.cell_size = Vector2(139, 130)
	deck.stretch_cards = true
	return deck

func confirm_deposit_all() -> void:
	var stacks := HomeStorage.full_stacks(ui.game.slot).size()
	var pieces := HomeStorage.movable_gear(ui.game.slot).size()
	if stacks + pieces > 0:
		ui.show_confirmation("Deposit all items?", "Move %d item stacks and %d equipment pieces to home storage. Equipped and protected items stay in your pack." %
			[stacks, pieces], "Deposit All", deposit_all, "", "chest")

func deposit_all() -> void:
	if ui.game.world != "Interior" or ui.game.building != 0:
		return
	var next: Dictionary = ui.game.slot.duplicate(true)
	var moved := HomeStorage.deposit_all(next)
	if moved != Vector2i.ZERO:
		save_storage(next, "Deposited %d stacks and %d equipment pieces." % [moved.x, moved.y])

func storage_quantity(item: String, withdraw: bool) -> void:
	var maximum := HomeStorage.stack_limit(ui.game.slot, item, withdraw)
	if maximum <= 0:
		return
	var display := "Withdraw" if withdraw else "Deposit"
	var dialog: VBoxContainer = ui.open_dialog(display + " items")
	if dialog == null:
		return
	ui.dialog_copy(dialog, Art.item_icon(item), "%s\nMaximum available  ×%d" % [item, maximum], "")
	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 8)
	dialog.add_child(controls)
	var field := LineEdit.new()
	field.text = "1"
	field.max_length = 19
	field.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.accessibility_name = "Quantity"
	field.custom_minimum_size.y = UiSkin.TOUCH_HEIGHT
	var minus: Button = ui.button_on(controls, "−", func():
		set_storage_quantity(field, maxi(1, storage_amount(field) - 1)))
	minus.accessibility_name = "Decrease quantity"
	controls.add_child(field)
	var plus: Button = ui.button_on(controls, "+", func():
		var quantity := clampi(storage_amount(field), 0, maximum - 1)
		set_storage_quantity(field, quantity + 1))
	plus.accessibility_name = "Increase quantity"
	ui.button_on(controls, "Max", set_storage_quantity.bind(field, maximum))
	var actions: HBoxContainer = ui.dialog_actions(dialog)
	ui.button_on(actions, "Cancel", ui.dismiss_confirmation)
	var owner: ColorRect = ui.confirmation
	var apply := func():
		var quantity := storage_amount(field)
		if ui.confirmation == owner and quantity > 0 and quantity <= maximum and ui.dismiss_confirmation():
			move_storage_stack(item, quantity, withdraw)
	var submit: Button = ui.button_on(actions, display, apply, true, true)
	var update := func(_value: String):
		var quantity := storage_amount(field)
		minus.disabled = quantity <= 1
		plus.disabled = quantity >= maximum
		submit.disabled = quantity <= 0 or quantity > maximum
	update.call(field.text)
	field.text_changed.connect(update)
	field.text_submitted.connect(func(_value: String): apply.call())

func storage_amount(field: LineEdit) -> int:
	var value := field.text
	if not value.is_valid_int() or value.begins_with("-") or (value.length() == 19 and value > str(HomeStorage.MAX_STACK)):
		return 0
	return value.to_int()

func set_storage_quantity(field: LineEdit, amount: int) -> void:
	field.text = str(amount)
	field.text_changed.emit(field.text)

func move_storage_stack(item: String, count: int, withdraw: bool) -> void:
	if ui.game.world != "Interior" or ui.game.building != 0:
		return
	var next: Dictionary = ui.game.slot.duplicate(true)
	if HomeStorage.move_stack(next, item, count, withdraw):
		save_storage(next, "%s ×%d %s." % ["Withdrew" if withdraw else "Deposited", count, item])

func move_storage_gear(id: String, withdraw: bool) -> void:
	if ui.game.world != "Interior" or ui.game.building != 0:
		return
	var next: Dictionary = ui.game.slot.duplicate(true)
	if HomeStorage.move_gear(next, id, withdraw):
		save_storage(next, "Equipment withdrawn." if withdraw else "Equipment deposited.")
	elif withdraw and next.gear.size() >= MarketRules.GEAR_CAPACITY:
		ui.message_in_panel("Pack equipment is full.")

func save_storage(next: Dictionary, result: String) -> void:
	if ui.game.commit(next):
		storage()
		ui.message_in_panel(result)
	else:
		ui.message_in_panel(ui.game.message)
