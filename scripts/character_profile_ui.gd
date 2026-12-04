extends RefCounted

const Economy = preload("res://scripts/economy.gd")
const Rules = preload("res://scripts/rules.gd")
const UiSkin = preload("res://scripts/ui_skin.gd")
const ChoiceGrid = preload("res://scripts/ui_choice_grid.gd")
const Art = preload("res://scripts/rpg_art.gd")

const PanelNavigation = preload("res://scripts/panel_navigation.gd")

var ui
var navigation: PanelNavigation

var profile_back := Callable()
var profile_slot := ""
var pending := {}
var pending_labels := {}
var pending_add := {}
var pending_remove := {}
var pending_summary: Label
var pending_preview: Label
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
	navigation.open_panel("Character profile", 902, 510, true)
	navigation.header_exit(leave_profile.bind(true), "Close character profile")
	navigation.modal_back = leave_profile
	# Keep the existing content width on wider displays.
	navigation.scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	var centered := HBoxContainer.new()
	centered.alignment = BoxContainer.ALIGNMENT_CENTER
	centered.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	navigation.scroll.add_child(centered)
	navigation.rows.reparent(centered)
	navigation.rows.size_flags_horizontal = Control.SIZE_FILL
	var profile_rows := navigation.rows
	var profile_scroll := navigation.scroll
	var content_width := navigation.requested_panel.x - navigation.style.get_minimum_size().x
	var fit_profile := func():
		var bar := profile_scroll.get_v_scroll_bar()
		profile_rows.custom_minimum_size.x = minf(content_width, profile_scroll.size.x - (bar.size.x if bar.visible else 0.0))
	profile_scroll.resized.connect(fit_profile)
	profile_scroll.get_v_scroll_bar().visibility_changed.connect(fit_profile)
	var bar := navigation.top_row()
	for tab in ["Profile", "Attributes"]:
		navigation.button_on(bar, tab, switch_profile_tab.bind(tab), true, tab == profile_tab)
	pending_summary = UiSkin.title("", 16)
	pending_summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pending_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pending_summary.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(pending_summary)
	pending_summary.text = "%d points available" % remaining_points()
	if profile_tab == "Attributes":
		build_allocation()
	else:
		pending_labels.clear()
		pending_add.clear()
		pending_remove.clear()
		apply_points = null
		build_profile()

func build_profile() -> void:
	var snapshot: Dictionary = ui.game.slot
	var job: String = snapshot["class"]
	var overview := HBoxContainer.new()
	overview.mouse_filter = Control.MOUSE_FILTER_PASS
	overview.add_theme_constant_override("separation", 15)
	navigation.rows.add_child(overview)
	var identity := navigation.inset_column(overview, UiSkin.RECESSED, clampf(minf(navigation.panel.size.x, navigation.requested_panel.x) * 0.29, 212, 260))
	identity.get_parent().size_flags_horizontal = Control.SIZE_FILL
	identity.add_theme_constant_override("separation", 4)
	var preview := Control.new()
	preview.custom_minimum_size = Vector2(120, 78)
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	identity.add_child(preview)
	preview.draw.connect(func():
		var feet := Vector2(preview.size.x * 0.5, 66)
		ui.game.view.update_equipment_index(snapshot)
		ui.game.view.actor_sprite(feet, job, Vector2.DOWN, 0, 1.85, Color.WHITE, preview)
		ui.game.view.draw_wearables(feet, Vector2.DOWN, 0, snapshot.equipped, job, 1.85, preview))
	var name_label := UiSkin.title(snapshot.get("name", "Adventurer"), 21)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	identity.add_child(name_label)
	var level_label := UiSkin.label("Level %d · %s" % [snapshot.level, job], 14, UiSkin.MUTED)
	level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	identity.add_child(level_label)
	var stamina := Rules.max_stamina(snapshot)
	var current_stamina: float = ui.game.combat.stamina if ui.game.world == "Dungeon" else stamina
	character_meter(identity, "heart", "HP", snapshot.hp, Rules.max_hp(snapshot), UiSkin.HEALTH)
	character_meter(identity, "stamina", "Stamina", current_stamina, stamina, UiSkin.STAMINA)
	if ui.game.world == "Dungeon":
		var active: PackedStringArray = ui.game.combat.status_text(ui.game.combat.player)
		if not active.is_empty():
			navigation.inspect_line(identity, " · ".join(active), UiSkin.GOLD)
	identity.add_child(UiSkin.label("%d / %d EXP" % [snapshot.xp, Rules.xp_target(snapshot.level)], 14, UiSkin.GOLD))
	identity.add_child(navigation.progress_meter(snapshot.xp, Rules.xp_target(snapshot.level)))
	for categories in [["Helmet", "Armor", "Gloves", "Boots"], ["Weapon", "Shield", "Ring", "Necklace"]]:
		var deck := ChoiceGrid.new()
		deck.column_limit = 2
		deck.stretch_cards = true
		deck.cell_size = Vector2(90, 97)
		deck.icon_height = 35
		deck.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		overview.add_child(deck)
		if categories[0] == "Helmet":
			overview.move_child(deck, 0)
		for category in categories:
			var gear := equipped_in(category)
			var empty := gear.is_empty()
			var icon: String = Art.gear_art({"slot": category, "class": job} if empty else gear)
			var caption: String = "Empty" if empty else "%s · T%d" % [ui.bag.rarity_name(gear), gear.tier]
			if not empty and gear.upgrade:
				caption += " +%d" % gear.upgrade
			var card := navigation.tile(deck, category, icon, caption, browse_profile_slot.bind(category, ""), true,
				UiSkin.LINE if empty else UiSkin.RARITY[gear.rarity], not empty)
			if empty:
				card.modulate = Color("#b2b2b2")
	var combat_stats := navigation.top_row()
	navigation.value_line(combat_stats, "sword", "Attack", str(roundi(ui.game.combat.base_attack(snapshot, job, true))))
	navigation.value_line(combat_stats, "shield", "Defense", str(roundi(ui.game.combat.defense_rating(snapshot))))

func character_meter(parent: Container, icon: String, label: String, value: float, maximum: float, tone: Color) -> void:
	navigation.value_line(parent, icon, label, "%d / %d" % [ceili(value), ceili(maximum)], UiSkin.TEXT, 13)
	parent.add_child(navigation.progress_meter(ceili(value), ceili(maximum), tone))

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
	var columns := HBoxContainer.new()
	columns.mouse_filter = Control.MOUSE_FILTER_PASS
	navigation.rows.add_child(columns)
	var columns_content := [navigation.inset_column(columns), navigation.inset_column(columns)]
	var glyphs := ["sword", "shield", "boots", "heart", "book", "spark"]
	for index in Rules.ATTRIBUTES.size():
		var stat: String = Rules.ATTRIBUTES[index]
		var line := HBoxContainer.new()
		line.mouse_filter = Control.MOUSE_FILTER_PASS
		line.add_theme_constant_override("separation", 6)
		line.custom_minimum_size.y = 49
		columns_content[index % 2].add_child(line)
		line.add_child(UiSkin.image(Art.icon(glyphs[index]), 24, 25))
		var name_label := UiSkin.label(ui.ATTRIBUTES[stat], 15)
		name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(name_label)
		var value := UiSkin.label("", 16)
		value.custom_minimum_size.x = 65
		value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.add_child(value)
		pending_labels[stat] = value
		if editable:
			var minus := navigation.button_on(line, "−", change_pending.bind(stat, -1))
			var plus := navigation.button_on(line, "+", change_pending.bind(stat, 1))
			minus.accessibility_name = "Undo pending " + ui.ATTRIBUTES[stat]
			plus.accessibility_name = "Add " + ui.ATTRIBUTES[stat]
			minus.custom_minimum_size = Vector2(48, 48)
			plus.custom_minimum_size = Vector2(48, 48)
			pending_remove[stat] = minus
			pending_add[stat] = plus
	var preview := navigation.inset_column(navigation.rows)
	preview.add_child(UiSkin.title("Stat preview", 18))
	pending_preview = UiSkin.label("", 14)
	pending_preview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	preview.add_child(pending_preview)
	apply_points = null
	if editable:
		var reset_allowed: bool = ui.game.world == "Interior" and ui.game.building == 4
		var reset := navigation.button_on(navigation.footer, "Reset at Guild" if not reset_allowed else "Reset", reset_attributes.bind(true), reset_allowed)
		reset.tooltip_text = "Reset attributes at the Guild Hall"
		apply_points = navigation.button_on(navigation.footer, "Apply points", commit_allocation.bind(navigation.panel), false, true)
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
	pending_summary.text = "%d points available" % remaining
	for stat in Rules.ATTRIBUTES:
		var total: int = 10 + Rules.attribute(ui.game.slot, stat)
		var added: int = pending.get(stat, 0)
		pending_labels[stat].text = str(total) if added == 0 else "%d → %d (+%d)" % [total, total + added, added]
		if pending_add.has(stat):
			pending_add[stat].disabled = remaining <= 0
			pending_remove[stat].disabled = added <= 0
	pending_preview.text = "Max HP %d  ·  Max stamina %d  ·  Attack %d  ·  Defense %d" % [
		Rules.max_hp(ui.game.slot), Rules.max_stamina(ui.game.slot),
		ui.game.combat.base_attack(ui.game.slot, ui.game.slot["class"], true), ui.game.combat.defense_rating(ui.game.slot)]
	if not pending.is_empty():
		var preview: Dictionary = ui.game.slot.duplicate()
		preview.attributes = ui.game.slot.attributes.duplicate()
		for stat in pending:
			Rules.add(preview.attributes, stat, pending[stat])
		pending_preview.text += "\nAfter applying  ·  Max HP %d  ·  Max stamina %d  ·  Attack %d  ·  Defense %d" % [
			Rules.max_hp(preview), Rules.max_stamina(preview),
			ui.game.combat.base_attack(preview, preview["class"], true), ui.game.combat.defense_rating(preview)]
	if is_instance_valid(apply_points):
		apply_points.disabled = pending.is_empty() or remaining < 0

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
	navigation.open_panel("Change class", 768, 422)
	navigation.info("Changing class refunds allocated attribute points.")
	navigation.coin_line(navigation.rows, "Class change fee", Economy.CHANGE_CLASS)
	var deck := navigation.grid()
	for job in ui.game.content.classes:
		navigation.tile(deck, job, job, "Current class" if job == ui.game.slot["class"] else "", change_class.bind(job),
			job != ui.game.slot["class"], UiSkin.LINE, job == ui.game.slot["class"], true)
	navigation.option("Back", ui.village.service)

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
