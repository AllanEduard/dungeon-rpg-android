extends RefCounted

const Equipment = preload("res://scripts/equipment.gd")
const Economy = preload("res://scripts/economy.gd")
const Rules = preload("res://scripts/rules.gd")
const UiSkin = preload("res://scripts/ui_skin.gd")
const ChoiceGrid = preload("res://scripts/ui_choice_grid.gd")
const Art = preload("res://scripts/rpg_art.gd")

const PanelNavigation = preload("res://scripts/panel_navigation.gd")

const PROFILE_COLUMN_GAP := 12
const PROFILE_VERTICAL_MARGIN := 16

var ui
var navigation: PanelNavigation

var profile_back := Callable()
var profile_slot := ""
var pending := {}
var pending_labels := {}
var pending_add := {}
var pending_remove := {}
var pending_summary: Label
var reset_points: Button
var apply_points: Button
var profile_tab := "Profile"

func _init(interface) -> void:
	ui = interface
	navigation = interface.navigation

func open_profile(origin: Callable, tab: String = "Profile") -> void:
	profile_back = origin
	pending.clear()
	profile_tab = tab
	character_profile()

func switch_profile_tab(tab: String) -> void:
	if tab != profile_tab:
		profile_tab = tab
		character_profile()

func character_profile() -> void:
	var header := navigation.open_page(profile_tab, leave_profile.bind(true))
	navigation.modal_back = leave_profile
	navigation.sidebar(["Profile", "Attributes"], profile_tab, switch_profile_tab, 144)
	if profile_tab == "Attributes":
		pending_summary = UiSkin.title("", 17)
		pending_summary.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		header.add_child(pending_summary)
		header.move_child(pending_summary, 1)
		build_allocation()
	else:
		build_profile()

func build_profile() -> void:
	var snapshot: Dictionary = ui.game.slot
	var job: String = snapshot["class"]
	var scroll := navigation.scroll
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	var layout := MarginContainer.new()
	layout.add_theme_constant_override("margin_top", PROFILE_VERTICAL_MARGIN)
	layout.add_theme_constant_override("margin_bottom", PROFILE_VERTICAL_MARGIN)
	layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	navigation.rows.add_child(layout)
	navigation.rows.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var overview := HBoxContainer.new()
	overview.mouse_filter = Control.MOUSE_FILTER_PASS
	overview.add_theme_constant_override("separation", PROFILE_COLUMN_GAP)
	layout.add_child(overview)
	var gear_grid := build_gear_grid(overview, job)
	var identity := navigation.inset_column(overview, Color("#1f2028"), 250, 13)
	var card := identity.get_parent() as PanelContainer
	card.name = "CharacterCard"
	card.size_flags_horizontal = Control.SIZE_FILL
	card.add_theme_stylebox_override("panel", UiSkin.inset(Color("#1f2028"), UiSkin.GOLD, 13))
	identity.add_theme_constant_override("separation", 7)
	var frame := PanelContainer.new()
	frame.name = "PortraitFrame"
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_theme_stylebox_override("panel", UiSkin.inset(Color("#17181f"), UiSkin.LINE, 10))
	identity.add_child(frame)
	frame.add_child(UiSkin.image(Art.portrait(job), 82))
	var name_label := UiSkin.title(snapshot.get("name", "Adventurer"), 23, UiSkin.TEXT)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.tooltip_text = name_label.text
	identity.add_child(name_label)
	var level_label := UiSkin.label("Level %d · %s" % [snapshot.level, job], 16, UiSkin.MUTED)
	level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	identity.add_child(level_label)
	var health := VBoxContainer.new()
	health.add_theme_constant_override("separation", 5)
	identity.add_child(health)
	var hp := UiSkin.stat_line(health, "HP")
	hp[0].text = "%d / %d" % [ceili(snapshot.hp), ceili(Rules.max_hp(snapshot))]
	var hp_bar := navigation.progress_meter(ceili(snapshot.hp), ceili(Rules.max_hp(snapshot)), UiSkin.HEALTH)
	hp_bar.custom_minimum_size.y = 11
	health.add_child(hp_bar)
	var attack := UiSkin.stat_line(identity, "Attack")
	attack[0].text = str(Rules.attribute(snapshot, "ATK"))
	attack[1].hide()
	var experience := VBoxContainer.new()
	experience.add_theme_constant_override("separation", 7)
	identity.add_child(experience)
	var xp_target := Rules.xp_target(snapshot.level)
	var exp := UiSkin.stat_line(experience, "EXP")
	exp[0].text = "%d / %d" % [snapshot.xp, xp_target]
	exp[1].hide()
	var exp_bar := navigation.progress_meter(snapshot.xp, xp_target, UiSkin.GOLD)
	exp_bar.custom_minimum_size.y = 11
	experience.add_child(exp_bar)
	var bottom := Control.new()
	bottom.custom_minimum_size.y = 8
	identity.add_child(bottom)
	build_combat_stats(overview, snapshot)
	var fit := fit_profile.bind(scroll, card, gear_grid)
	scroll.resized.connect(fit)
	fit.call()

func build_gear_grid(parent: HBoxContainer, job: String) -> ChoiceGrid:
	var mount := MarginContainer.new()
	mount.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(mount)
	var deck := ChoiceGrid.new()
	deck.column_limit = 2
	deck.columns = 2
	deck.icon_height = 30
	deck.compact_tile_text = true
	deck.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	deck.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mount.add_child(deck)
	for category in Equipment.CATEGORIES:
		var gear := equipped_in(category)
		var empty := gear.is_empty()
		var icon := Art.gear_icon({"slot": category, "class": job}) if empty else Art.gear_art(gear)
		var label := Equipment.category_name(category)
		var item_name: String = label if empty else ui.gear_display_name(gear)
		if not empty and gear.upgrade > 0:
			item_name = item_name.trim_suffix(" +%d" % gear.upgrade)
		var status := "Empty" if empty else "%s · +%d" % [ui.rarity_name(gear), gear.upgrade]
		var tile := navigation.tile(deck, item_name, icon, status,
			browse_profile_slot.bind(category, ""), true, UiSkin.LINE if empty else UiSkin.RARITY[gear.rarity])
		if not empty:
			tile.accessibility_name = "%s, %s" % [label, tile.accessibility_name]
		tile.tooltip_text = tile.accessibility_name
	return deck

func build_combat_stats(parent: HBoxContainer, snapshot: Dictionary) -> void:
	var column := navigation.inset_column(parent, Color("#1f2028"), 150, 13)
	column.get_parent().name = "CombatStats"
	column.add_theme_constant_override("separation", 7)
	column.add_child(UiSkin.title("Combat Stats", 19))
	var icons := {"DEF": "shield", "INT": "book", "AGI": "boots", "LUK": "ring"}
	for stat in icons:
		column.add_child(HSeparator.new())
		var row := VBoxContainer.new()
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		column.add_child(row)
		navigation.value_line(row, icons[stat], ui.ATTRIBUTES[stat], str(Rules.attribute(snapshot, stat)), UiSkin.TEXT, 16)

func fit_profile(scroll: ScrollContainer, card: PanelContainer, deck: ChoiceGrid) -> void:
	var card_width := clampf(roundf(scroll.size.x * 0.28), 190.0, 254.0)
	card.custom_minimum_size.x = card_width
	var wing_width := (scroll.size.x - card_width - 2 * PROFILE_COLUMN_GAP) / 2.0
	var tile_width := clampf(floorf((wing_width - deck.gap) / 2.0), 74.0, 144.0)
	var row_gap := 8
	var grid_height := scroll.size.y - 2 * PROFILE_VERTICAL_MARGIN - 3 * row_gap
	deck.cell_size = Vector2(tile_width, maxf(81.0, floorf(grid_height / 4.0)))
	deck.custom_minimum_size.x = 2 * tile_width + deck.gap
	deck.add_theme_constant_override("v_separation", row_gap)
	for tile in deck.get_children():
		tile.custom_minimum_size = deck.cell_size

func leave_profile(to_gameplay: bool = false) -> void:
	if not pending.is_empty():
		navigation.show_confirmation("Discard pending points?", "Your saved attributes stay as they are.",
			"Discard points", discard_profile.bind(to_gameplay), "", "sliders")
	else:
		discard_profile(to_gameplay)

func discard_profile(to_gameplay: bool) -> void:
	pending.clear()
	if not to_gameplay and profile_back.is_valid():
		profile_back.call()
	else:
		navigation.close_panel()

func equipped_in(category: String) -> Dictionary:
	for gear in ui.game.slot.gear:
		if gear.slot == category and ui.bag.equipped_item(gear):
			return gear
	return {}

func browse_profile_slot(category: String, id: String) -> void:
	ui.wearable_picker.open(ui, category, id, character_profile)

func build_allocation() -> void:
	var editable: bool = ui.game.slot.raid.is_empty()
	pending_labels.clear()
	pending_add.clear()
	pending_remove.clear()
	if not editable:
		navigation.info("Attribute changes are available in the village.")
	var allocation := HBoxContainer.new()
	allocation.add_theme_constant_override("separation", 10)
	navigation.rows.add_child(allocation)
	var glyphs := {"ATK": "sword", "DEF": "shield", "AGI": "boots", "VIT": "helmet", "INT": "book", "LUK": "ring"}
	for column in Equipment.STAT_COLUMNS:
		var panel := navigation.inset_column(allocation, UiSkin.PANEL, 0, 9)
		for stat in column:
			var line := HBoxContainer.new()
			line.custom_minimum_size.y = 52
			panel.add_child(line)
			line.add_child(UiSkin.image(Art.icon(glyphs[stat]), 32, 37))
			var title := UiSkin.label(ui.ATTRIBUTES[stat], 17)
			title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			line.add_child(title)
			var minus := navigation.button_on(line, "−", change_pending.bind(stat, -1), editable)
			var plus := navigation.button_on(line, "+", change_pending.bind(stat, 1), editable, true)
			minus.custom_minimum_size.x = 48
			plus.custom_minimum_size.x = 48
			minus.accessibility_name = "Undo pending " + ui.ATTRIBUTES[stat]
			plus.accessibility_name = "Add " + ui.ATTRIBUTES[stat]
			pending_remove[stat] = minus
			pending_add[stat] = plus
	navigation.rows.add_child(UiSkin.title("Stats", 19))
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 10)
	navigation.rows.add_child(stats)
	for column in Equipment.STAT_COLUMNS:
		var panel := navigation.inset_column(stats, UiSkin.PANEL, 0, 9)
		for stat in column:
			pending_labels[stat] = UiSkin.stat_line(panel, "LUCK" if stat == "LUK" else stat)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	navigation.rows.add_child(actions)
	reset_points = navigation.button_on(actions, "Reset Points", func(): pending.clear(); refresh_allocation(), false)
	UiSkin.button_styles(reset_points, UiSkin.DANGER, false, true)
	apply_points = navigation.button_on(actions, "Apply Points", commit_allocation.bind(navigation.panel), false, true)
	reset_points.custom_minimum_size.x = 136
	apply_points.custom_minimum_size.x = 136
	refresh_allocation()

func remaining_points() -> int:
	var remaining: int = ui.game.slot.points
	for amount in pending.values():
		remaining -= amount
	return remaining

func change_pending(stat: String, amount: int) -> void:
	if not ui.game.slot.raid.is_empty() or not Rules.ATTRIBUTES.has(stat):
		return
	if amount == 1 and remaining_points() > 0:
		Rules.add(pending, stat, 1)
	elif amount == -1 and pending.get(stat, 0) > 0:
		Rules.add(pending, stat, -1)
	refresh_allocation()

func refresh_allocation() -> void:
	var remaining := remaining_points()
	var snapshot: Dictionary = ui.game.slot
	var editable: bool = snapshot.raid.is_empty()
	pending_summary.text = "Available points: %d" % remaining
	for stat in Rules.ATTRIBUTES:
		var added: int = pending.get(stat, 0)
		var labels: Array[Label] = pending_labels[stat]
		labels[0].text = str(int(snapshot.attributes.get(stat, 0)) + added)
		labels[1].text = UiSkin.bonus_text(Equipment.equipped_bonus(snapshot, snapshot.equipped, stat))
		pending_add[stat].disabled = not editable or remaining <= 0
		pending_remove[stat].disabled = not editable or added <= 0
	reset_points.disabled = pending.is_empty()
	apply_points.disabled = not editable or pending.is_empty() or remaining < 0

func commit_allocation(origin: PanelContainer) -> void:
	if navigation.panel != origin or not ui.game.slot.raid.is_empty() or pending.is_empty() or remaining_points() < 0:
		return
	var next: Dictionary = ui.game.slot.duplicate(true)
	for stat in pending:
		for _point in pending[stat]:
			if not Rules.allocate(next, stat):
				return
	if ui.game.commit(next):
		pending.clear()
		character_profile()
		navigation.message_in_panel("Attribute points applied.")

func guild_classes() -> void:
	navigation.open_panel("Change class")
	navigation.info("Changing class refunds allocated attribute points.")
	navigation.coin_line(navigation.rows, "Class change fee", Economy.CHANGE_CLASS)
	var deck := navigation.grid()
	for job in ui.game.content.classes:
		navigation.tile(deck, job, job, "Current class" if job == ui.game.slot["class"] else "", change_class.bind(job),
			job != ui.game.slot["class"], UiSkin.LINE, job == ui.game.slot["class"], true)
	navigation.option("Back", ui.village.service)
	navigation.add_wallet()

func change_class(job: String) -> void:
	var next: Dictionary = ui.game.slot.duplicate(true)
	if not Rules.spend(next, Economy.CHANGE_CLASS):
		navigation.message_in_panel("Insufficient funds.")
		return
	next["class"] = job
	next.equipped.clear()
	refund(next)
	if ui.game.commit(next):
		ui.village.service()

func reset_attributes(in_profile: bool = false) -> void:
	var allocated := 0
	for points in ui.game.slot.attributes.values():
		allocated += int(points)
	var description := "Return %d allocated points for redistribution." % allocated
	navigation.show_confirmation("Reset attributes", description, "Confirm reset", finish_attribute_reset.bind(in_profile),
		"" if ui.game.slot.bronze >= Economy.RESET_ATTRIBUTES else "Your wallet does not cover the reset.", "sliders", Economy.RESET_ATTRIBUTES)

func finish_attribute_reset(in_profile: bool = false) -> void:
	if ui.game.world != "Interior" or ui.game.building != 4 or not ui.game.slot.raid.is_empty():
		return
	var next: Dictionary = ui.game.slot.duplicate(true)
	if not Rules.spend(next, Economy.RESET_ATTRIBUTES):
		navigation.message_in_panel("Your wallet does not cover the reset.")
		return
	refund(next)
	if ui.game.commit(next):
		if in_profile:
			pending.clear()
			character_profile()
		else:
			ui.village.service()
		navigation.message_in_panel("Attributes reset. %d points available." % ui.game.slot.points)
	else:
		navigation.message_in_panel(ui.game.message)

func refund(next: Dictionary) -> void:
	var maximum := Rules.max_hp(next)
	for key in next.attributes:
		next.points += next.attributes[key]
	next.attributes.clear()
	var ratio := Rules.max_hp(next) / maximum
	next.hp *= ratio
	for entry in next.contracts:
		entry.hp *= ratio
