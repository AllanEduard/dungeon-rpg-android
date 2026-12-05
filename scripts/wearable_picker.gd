extends RefCounted

const Art = preload("res://scripts/rpg_art.gd")
const UiSkin = preload("res://scripts/ui_skin.gd")
const Equipment = preload("res://scripts/equipment.gd")
const Market = preload("res://scripts/market.gd")
const Advancement = preload("res://scripts/advancement.gd")
const AchievementRules = preload("res://scripts/achievement_rules.gd")
const ChoiceGrid = preload("res://scripts/ui_choice_grid.gd")

var ui
var category := ""
var smith := false
var companion := ""
var back := Callable()
var order := "Rarity"
var selected: Array[String] = ["", ""]
var target_panel := 0
var grid: GridContainer
var tiles := {}
var cards: Array[PanelContainer] = []

func open(interface, slot: String, id: String, exit: Callable, upgrade: bool = false, member: String = "") -> void:
	ui = interface
	category = "Weapon" if slot.is_empty() else slot
	smith = upgrade
	companion = member
	back = exit
	order = "Rarity"
	target_panel = 0
	selected = [id, ""]
	if not smith and id.is_empty():
		selected[0] = equipped_id()
	render()

func equipped_id() -> String:
	var snapshot: Dictionary = ui.game.slot
	var equipped: Dictionary = snapshot.equipped if companion.is_empty() else ui.game.combat.contract(snapshot, companion).get("equipped", {})
	return equipped.get(category, "")

func switch_category(value: String) -> void:
	if category != value:
		category = value
		selected = ["", ""]
		target_panel = 0
		render()
		ui.scroll.set_deferred("scroll_vertical", 0)

func change_order(value: String) -> void:
	order = value
	build_tiles()
	update_tiles()

func render() -> void:
	var heading := "%s Advancement" % category if smith else Equipment.category_name(category)
	ui.navigation.open_page(heading, back)
	if smith:
		ui.navigation.add_wallet()
		ui.navigation.sidebar(Equipment.CATEGORIES, category, switch_category, 105)
	ui.scroll.size_flags_stretch_ratio = 1.30 if not smith else 1.05
	var toolbar: HBoxContainer = ui.navigation.top_row(ui.rows)
	var title := UiSkin.title(Equipment.category_name(category) if smith else "Equipment inventory", 17)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	toolbar.add_child(title)
	var count := UiSkin.label("%d/%d" % [Equipment.owned(ui.game.slot, category).size(), Equipment.CAPACITY], 15, UiSkin.MUTED)
	count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	toolbar.add_child(count)
	ui.dropdown(toolbar, Equipment.SORT_OPTIONS, order, change_order, 110)
	grid = ChoiceGrid.new()
	grid.column_limit = 4
	grid.gap = 6
	grid.cell_size = Vector2(60, 60) if smith else Vector2(76, 76)
	ui.rows.add_child(grid)
	cards.clear()
	for index in 2:
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size.x = 209
		ui.body.add_child(card)
		cards.append(card)
	build_tiles()
	refresh()

func choose(id: String) -> void:
	if smith and id == selected[1 - target_panel]:
		target_panel = 1 - target_panel
	else:
		selected[target_panel] = id
	refresh()

func find_piece(snapshot: Dictionary, id: String) -> Dictionary:
	for piece in snapshot.gear + snapshot.overflow:
		if piece.id == id and piece.slot == category:
			return piece
	return {}

func build_tiles() -> void:
	var pieces := Equipment.owned(ui.game.slot, category)
	Equipment.sort(pieces, order)
	tiles.clear()
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	for piece in pieces:
		var tile: Button = grid.item_tile(Art.icon(Art.gear_art(piece)), ui.gear_display_name(piece), "",
			ui.click_for.bind(ui.panel, choose.bind(piece.id)), UiSkin.RARITY[piece.rarity])
		tiles[piece.id] = tile
	if pieces.is_empty():
		grid.add_child(UiSkin.label("No equipment available.", 15, UiSkin.MUTED))

func update_tiles() -> void:
	var snapshot: Dictionary = ui.game.slot
	var equipped := equipped_id()
	for piece in Equipment.owned(snapshot, category):
		var tile: Button = tiles[piece.id]
		var badge := ""
		if smith and piece.id in selected:
			badge = "A" if piece.id == selected[0] else "B"
		if piece.id in snapshot.equipped.values() or Market.companion_equipped(snapshot, piece.id):
			badge += (" · " if not badge.is_empty() else "") + "E"
		if Market.sale_locked(piece):
			badge += (" · " if not badge.is_empty() else "") + "L"
		var tone: Color = UiSkin.RARITY[piece.rarity]
		UiSkin.button_styles(tile, tone, piece.id in selected)
		if piece.id in selected:
			tile.add_theme_stylebox_override("normal", UiSkin.box(tone.darkened(0.78), UiSkin.GOLD, 6, 3))
		tile.get_node("Status").text = badge
		tile.accessibility_name = ui.gear_display_name(piece)
		if piece.id == equipped:
			tile.accessibility_name += ", Equipped"
		if Market.sale_locked(piece):
			tile.accessibility_name += ", Locked"
		tile.tooltip_text = tile.accessibility_name

func refresh() -> void:
	var snapshot: Dictionary = ui.game.slot
	var equipped := equipped_id()
	update_tiles()
	render_card(0, find_piece(snapshot, selected[0]), equipped)
	render_card(1, find_piece(snapshot, selected[1] if smith else equipped), equipped)

func render_card(index: int, piece: Dictionary, equipped: String) -> void:
	var card := cards[index]
	for child in card.get_children():
		card.remove_child(child)
		child.queue_free()
	var active := index == target_panel
	var empty := piece.is_empty()
	var tone: Color = UiSkin.MUTED if empty else UiSkin.RARITY[piece.rarity]
	card.add_theme_stylebox_override("panel", UiSkin.inset(UiSkin.PANEL, UiSkin.GOLD if active else UiSkin.LINE, 8))
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 5)
	card.add_child(stack)
	if smith:
		var heading: Button = ui.button_on(stack, "Selected Equipment " + ["A", "B"][index], set_target.bind(index), true, active)
		heading.custom_minimum_size = Vector2(0, 38)
		heading.add_theme_font_size_override("font_size", 15)
	else:
		stack.add_child(UiSkin.label("Selected Equipment" if index == 0 else "Equipped Equipment", 17, UiSkin.MUTED))
	if empty:
		stack.add_child(UiSkin.label("Select an item" if smith or index == 0 else "Empty slot", 15, UiSkin.MUTED))
	else:
		var head := HBoxContainer.new()
		stack.add_child(head)
		head.add_child(UiSkin.image(Art.icon(Art.gear_art(piece)), 60, 51))
		var identity := VBoxContainer.new()
		identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(identity)
		var name := UiSkin.label(ui.gear_display_name(piece).trim_suffix(" +%d" % piece.upgrade) if piece.upgrade else ui.gear_display_name(piece), 17)
		name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name.tooltip_text = name.text
		identity.add_child(name)
		identity.add_child(UiSkin.label(ui.rarity_name(piece), 15, tone))
		identity.add_child(UiSkin.label("+%d Advancement" % piece.upgrade, 15, UiSkin.GOLD))
		var lock := Button.new()
		lock.custom_minimum_size = Vector2(38, 44)
		lock.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
		head.add_child(lock)
		lock.disabled = piece.get("unsellable", false)
		var locked := Market.sale_locked(piece)
		lock.accessibility_name = "Unlock item for sale" if locked else "Lock item against sale"
		lock.tooltip_text = lock.accessibility_name
		lock.draw.connect(draw_lock.bind(lock, locked, tone))
		lock.pressed.connect(ui.click_for.bind(ui.panel, change_lock.bind(piece.id)))
		UiSkin.equipment_stats(stack, piece, ui.ATTRIBUTES[Equipment.PRIMARY[piece.slot]])
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(spacer)
	if smith:
		build_smith_actions(stack, piece)
	else:
		var problem := equip_problem(ui.game.slot, piece)
		if index == 0 and not problem.is_empty() and not empty:
			var reason := UiSkin.label(problem, 14, UiSkin.MUTED)
			reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			stack.add_child(reason)
		var worn: bool = not empty and piece.id == equipped
		ui.button_on(stack, "Unequip" if index == 0 and worn else ("Equipped" if index == 1 else "Equip"),
			equip.bind(piece.get("id", ""), worn), index == 0 and problem.is_empty(), index == 0)

func set_target(index: int) -> void:
	target_panel = index
	refresh()

func equip_problem(snapshot: Dictionary, piece: Dictionary) -> String:
	if piece.is_empty() or not snapshot.gear.has(piece):
		return "Select an owned item"
	if not snapshot.raid.is_empty() or ui.game.world == "Dungeon":
		return "Available in the village"
	if piece.id == equipped_id():
		return ""
	var member: Dictionary = {} if companion.is_empty() else ui.game.combat.contract(snapshot, companion)
	if not companion.is_empty() and (member.is_empty() or piece.id in snapshot.equipped.values()):
		return "Unavailable to this companion"
	if Market.companion_equipped(snapshot, piece.id):
		return "Equipped by a companion"
	var job: String = snapshot["class"] if companion.is_empty() else member["class"]
	if piece["class"] != job:
		return "Requires " + piece["class"]
	if piece.required > snapshot.level:
		return "Requires level %d" % piece.required
	return ""

func equip(id: String, unequip: bool) -> void:
	var candidate: Dictionary = ui.game.slot.duplicate(true)
	var piece := find_piece(candidate, id)
	if not equip_problem(candidate, piece).is_empty():
		return
	var wearing: Dictionary = candidate.equipped
	if not companion.is_empty():
		var member: Dictionary = ui.game.combat.contract(candidate, companion)
		if not member.has("equipped"):
			member.equipped = {}
		wearing = member.equipped
	if unequip:
		if wearing.get(category) != id:
			return
		wearing.erase(category)
	elif companion.is_empty():
		if not Market.equip(candidate, piece):
			return
	else:
		if not Equipment.unique_id(candidate, id):
			return
		wearing[category] = id
	candidate.hp = minf(candidate.hp, GameRules.max_hp(candidate))
	if ui.game.commit(candidate):
		refresh()

func build_smith_actions(stack: VBoxContainer, piece: Dictionary) -> void:
	var actions := GridContainer.new()
	actions.columns = 2
	actions.add_theme_constant_override("h_separation", 5)
	actions.add_theme_constant_override("v_separation", 5)
	stack.add_child(actions)
	var current: int = piece.get("upgrade", 0)
	var targets := [mini(current + 1, Advancement.LIMIT), mini(current + 5, Advancement.LIMIT), Advancement.LIMIT, 0]
	var labels := ["Advance", "+5 Advance", "Maxed" if current == Advancement.LIMIT else "Max Advance", "Reset"]
	for index in targets.size():
		var enabled := not piece.is_empty() and (current > 0 if index == 3 else current < Advancement.LIMIT)
		var button: Button = ui.button_on(actions, labels[index], confirm_advancement.bind(piece.get("id", ""), targets[index], current), enabled, index < 3)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.x = 0
		button.add_theme_font_size_override("font_size", 14)
		if index == 3:
			UiSkin.button_styles(button, UiSkin.DANGER, false, true)

func confirm_advancement(id: String, requested: int, current: int) -> void:
	var snapshot: Dictionary = ui.game.slot
	var piece := find_piece(snapshot, id)
	if piece.is_empty() or piece.upgrade != current:
		return
	if requested == 0:
		ui.show_confirmation("Reset equipment?", "Return to +0 and clear advancement bonuses. Materials and currency are not refunded.",
			"Reset", transact.bind(id, requested, current, snapshot.revision), "", "hammer")
		return
	var target := Advancement.affordable_target(snapshot, piece, requested)
	var cost := Advancement.quote(piece, target if target > current else current + 1)
	var text := "+%d to +%d
" % [current, target if target > current else current + 1]
	for resource in cost.materials.merged(cost.trophies):
		var needed: int = cost.materials.get(resource, cost.trophies.get(resource, 0))
		text += "%s: %d needed, %d owned
" % [resource, needed, snapshot.items.get(resource, 0)]
	ui.show_confirmation("Advance equipment", text.strip_edges(), "Advance",
		transact.bind(id, target, current, snapshot.revision), "Insufficient resources" if target == current else "", "hammer", cost.bronze)

func transact(id: String, target: int, current: int, revision: int) -> void:
	if ui.game.world != "Interior" or ui.game.building != 2 or ui.game.slot.revision != revision:
		return
	var candidate: Dictionary = ui.game.slot.duplicate(true)
	var piece := find_piece(candidate, id)
	if piece.is_empty() or piece.upgrade != current or not candidate.raid.is_empty() or not candidate.gear.has(piece):
		return
	var report := ""
	if target == 0 and current > 0:
		Advancement.reset(piece)
		report = "Advancement reset to +0."
	elif target > current:
		var cost := Advancement.quote(piece, target)
		while piece.upgrade < target and Advancement.advance(candidate, piece, piece.upgrade + 1, ui.game.rng):
			AchievementRules.record_upgrade(candidate, piece.upgrade)
		if piece.upgrade != target:
			return
		var resources := PackedStringArray(["%d bronze" % cost.bronze])
		var materials: Dictionary = cost.materials.merged(cost.trophies)
		for material in materials:
			resources.append("%d %s" % [materials[material], material])
		report = "Advanced to +%d. Used %s." % [piece.upgrade, ", ".join(resources)]
	else:
		return
	candidate.hp = minf(candidate.hp, GameRules.max_hp(candidate))
	if ui.game.commit(candidate):
		refresh()
		ui.navigation.refresh_wallet()
		ui.message_in_panel(report)

func change_lock(id: String) -> void:
	var candidate: Dictionary = ui.game.slot.duplicate(true)
	var piece := find_piece(candidate, id)
	if piece.is_empty() or piece.get("unsellable", false):
		return
	Market.toggle_sale_lock(piece)
	if ui.game.commit(candidate):
		refresh()

func draw_lock(button: Button, locked: bool, tone: Color) -> void:
	var center := button.size * 0.5
	button.draw_rect(Rect2(center + Vector2(-8, -1), Vector2(16, 11)), tone, false, 2)
	button.draw_arc(center + Vector2(0 if locked else 3, -1), 5, PI, TAU, 12, tone, 2, true)
	if locked:
		button.draw_circle(center + Vector2(0, 4), 1.5, tone)
