extends RefCounted

const Rules = preload("res://scripts/rules.gd")
const HomeStorage = preload("res://scripts/home_storage.gd")
const Equipment = preload("res://scripts/equipment.gd")
const Market = preload("res://scripts/market.gd")
const ChoiceGrid = preload("res://scripts/ui_choice_grid.gd")
const SUPPLIES := "Supplies and Materials"
const UiSkin = preload("res://scripts/ui_skin.gd")
const Art = preload("res://scripts/rpg_art.gd")

var ui
var storage_withdraw := false
var supply_sort := "Name"
var equipment_sort := "Rarity"
var category := SUPPLIES

func _init(interface) -> void:
	ui = interface

func rest() -> void:
	var next: Dictionary = ui.game.slot.duplicate(true)
	Rules.rest(next)
	if ui.game.commit(next):
		ui.message_in_panel("The party is fully rested.")
		ui.game.notify_user("The party is fully rested.")

func switch_storage(withdraw: bool) -> void:
	storage_withdraw = withdraw
	switch_category(SUPPLIES)

func switch_category(value: String) -> void:
	category = value
	storage()
	ui.scroll.set_deferred("scroll_vertical", 0)

func change_storage_sort(value: String) -> void:
	if category == SUPPLIES:
		supply_sort = value
	else:
		equipment_sort = value
	storage()

func storage() -> void:
	ui.navigation.open_page("Home Storage", ui.service)
	ui.navigation.sidebar([SUPPLIES] + Equipment.CATEGORIES, category, switch_category)
	var supplies := category == SUPPLIES
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui.body.add_child(column)
	var tools: HBoxContainer = ui.navigation.top_row(column)
	var title := UiSkin.title(Equipment.category_name(category), 20, UiSkin.TEXT)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tools.add_child(title)
	var count: Label
	if supplies:
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		count = UiSkin.label("", 15, UiSkin.MUTED)
		count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tools.add_child(count)
		var spacer := Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tools.add_child(spacer)
	ui.dropdown(tools, ["Name", "Quantity"] if supplies else Equipment.SORT_OPTIONS,
		supply_sort if supplies else equipment_sort, change_storage_sort, 120)
	if supplies:
		ui.button_on(tools, "Deposit", switch_storage.bind(false), true, not storage_withdraw)
		ui.button_on(tools, "Withdraw", switch_storage.bind(true), true, storage_withdraw)
		ui.button_on(tools, "Deposit All", confirm_deposit_all, can_deposit(), true)
	ui.scroll.reparent(column)
	if supplies:
		column.add_child(HSeparator.new())
		column.add_child(UiSkin.label("Only supplies and materials can be deposited.", 15, UiSkin.MUTED))
	var deck := ChoiceGrid.new()
	deck.column_limit = 7
	deck.cell_size = ChoiceGrid.STORAGE_CELL
	deck.gap = 9
	ui.rows.add_child(deck)
	var snapshot: Dictionary = ui.game.slot
	if supplies:
		var source: Dictionary = snapshot.storage if storage_withdraw else snapshot.items
		var items: Array = source.keys().filter(func(item):
			return source[item] > 0 and HomeStorage.stack_limit(snapshot, item, storage_withdraw) > 0)
		items.sort_custom(func(a, b):
			return source[a] > source[b] if supply_sort == "Quantity" and source[a] != source[b] else str(a) < str(b))
		for item in items:
			deck.item_tile(Art.icon(Art.item_icon(item)), item, "×%d" % source[item],
				ui.click_for.bind(ui.panel, storage_quantity.bind(item, storage_withdraw)), UiSkin.LINE)
		if items.is_empty():
			ui.info("Your storage is empty." if storage_withdraw else "No supplies or materials available to deposit.")
	else:
		var pieces := Equipment.owned(snapshot, category)
		count.text = "%d/%d" % [pieces.size(), Equipment.CAPACITY]
		Equipment.sort(pieces, equipment_sort)
		for piece in pieces:
			var badge := ""
			if Market.sale_locked(piece):
				badge = "Locked"
			if piece.id in snapshot.equipped.values() or Market.companion_equipped(snapshot, piece.id):
				badge = "Equipped" if badge.is_empty() else "Equipped · Locked"
			deck.item_tile(Art.icon(Art.gear_art(piece)), ui.gear_display_name(piece), badge,
				ui.click_for.bind(ui.panel, browse_equipment.bind(piece.id)), UiSkin.RARITY[piece.rarity])
		if pieces.is_empty():
			ui.info("No equipment in this category.")

func browse_equipment(id: String) -> void:
	var offset: int = ui.scroll.scroll_vertical
	ui.wearable_picker.open(ui, category, id, func(): storage(); ui.restore_scroll(ui.scroll, offset))

func can_deposit() -> bool:
	return not HomeStorage.full_stacks(ui.game.slot).is_empty()

func confirm_deposit_all() -> void:
	if can_deposit():
		ui.show_confirmation("Deposit all supplies and materials?", "Transfer eligible carried stacks to Home Storage.",
			"Deposit All", deposit_all, "", "chest")

func deposit_all() -> void:
	if ui.game.world != "Interior" or ui.game.building != 0:
		return
	var next: Dictionary = ui.game.slot.duplicate(true)
	var moved := HomeStorage.deposit_all(next)
	if moved > 0:
		save_storage(next, "Deposited %d stacks." % moved)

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

func save_storage(next: Dictionary, result: String) -> void:
	if ui.game.commit(next):
		storage()
		ui.game.notify_user(result)
		ui.message_in_panel(result)
	else:
		ui.message_in_panel(ui.game.message)
