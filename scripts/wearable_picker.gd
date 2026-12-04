extends RefCounted

const Art = preload("res://scripts/rpg_art.gd")
const UiSkin = preload("res://scripts/ui_skin.gd")
const Market = preload("res://scripts/market.gd")
const Advancement = preload("res://scripts/advancement.gd")
const AchievementRules = preload("res://scripts/achievement_rules.gd")
const ChoiceGrid = preload("res://scripts/ui_choice_grid.gd")

var ui
var category := ""
var selected_id := ""
var smith := false
var tiles := {}
var cards: Array[PanelContainer] = []

func open(interface, slot: String, id: String, back: Callable, upgrade: bool = false) -> void:
	ui = interface
	category = slot
	smith = upgrade
	var gear: Array = ui.game.slot.gear.duplicate()
	if not smith:
		gear = (gear + ui.game.slot.overflow).filter(func(piece): return piece.slot == category)
	var equipped: Dictionary = ui.equipped_in(category)
	selected_id = ui.pick(gear, equipped.get("id", "") if id.is_empty() else id).id if not gear.is_empty() else ""
	ui.open_panel("Upgrade Equipment" if smith else category)
	ui.fullscreen_equipment = true
	ui.fit_panel()
	ui.stack.add_theme_constant_override("separation", 6)
	ui.body.add_theme_constant_override("separation", 10)
	ui.footer.hide()
	var header := HBoxContainer.new()
	ui.stack.add_child(header)
	ui.stack.move_child(header, 0)
	ui.shell_title.reparent(header)
	ui.shell_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui.shell_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if smith:
		ui.button_on(header, "Dismantle", ui.open_gear_browser.bind("Dismantle"))
	var close: Button = ui.button_on(header, "×", back)
	close.custom_minimum_size.x = 48
	close.accessibility_name = "Close equipment"
	ui.modal_back = back
	ui.scroll.size_flags_stretch_ratio = 2.0
	var grid := ChoiceGrid.new()
	grid.column_limit = 4
	grid.cell_size = Vector2(72, 72) if smith else Vector2(90, 90)
	ui.rows.add_child(grid)
	tiles.clear()
	cards.clear()
	for piece in gear:
		var tile := Button.new()
		tile.custom_minimum_size = grid.cell_size
		tile.mouse_filter = Control.MOUSE_FILTER_PASS
		tile.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
		var sprite := UiSkin.image(Art.icon(Art.gear_art(piece)), 0)
		tile.add_child(sprite)
		sprite.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		sprite.offset_left = 16
		sprite.offset_top = 16
		sprite.offset_right = -16
		sprite.offset_bottom = -16
		tile.accessibility_name = item_name(piece)
		tile.pressed.connect(ui.click_for.bind(ui.panel, select.bind(piece.id)))
		grid.add_child(tile)
		tiles[piece.id] = [tile, UiSkin.RARITY[piece.rarity]]
	if gear.is_empty():
		ui.info("No equipment available.")
	for index in (1 if smith else 2):
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_stretch_ratio = 3.0 if smith else 1.0
		ui.body.add_child(card)
		cards.append(card)
	refresh()

func item_name(piece: Dictionary) -> String:
	var saved_name: String = piece.get("name", "")
	var kind: String = Art.gear_icon(piece).capitalize() if piece.slot == "Weapon" else piece.slot
	return saved_name if not saved_name.is_empty() else piece["class"] + " " + kind

func select(id: String) -> void:
	selected_id = id
	refresh()

func find_piece(slot: Dictionary, id: String) -> Dictionary:
	for piece in slot.gear + slot.overflow:
		if piece.id == id:
			return piece
	return {}

func refresh() -> void:
	var equipped: Dictionary = ui.equipped_in(category)
	var selected := find_piece(ui.game.slot, selected_id)
	for id in tiles:
		var tile: Button = tiles[id][0]
		var tone: Color = tiles[id][1]
		var active: bool = id == selected_id
		UiSkin.button_styles(tile, tone, active)
		if active:
			tile.add_theme_stylebox_override("normal", UiSkin.box(tone.darkened(0.74), tone, 7, 4))
		tile.accessibility_name = tile.accessibility_name.trim_suffix(", Equipped")
		if id in ui.game.slot.equipped.values():
			tile.accessibility_name += ", Equipped"
	render_card(cards[0], selected, equipped, true)
	if not smith:
		render_card(cards[1], equipped, equipped, false)

func render_card(card: PanelContainer, piece: Dictionary, baseline: Dictionary, selected: bool) -> void:
	for child in card.get_children():
		card.remove_child(child)
		child.queue_free()
	var empty := piece.is_empty()
	var tone: Color = UiSkin.LINE if empty else UiSkin.RARITY[piece.rarity]
	card.add_theme_stylebox_override("panel", UiSkin.inset(UiSkin.RECESSED, tone, 9))
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 2)
	card.add_child(stack)
	if not smith:
		stack.add_child(UiSkin.title("Selected" if selected else "Currently equipped", 16))
	var head := HBoxContainer.new()
	stack.add_child(head)
	var sprite_size := 58.0 if smith else 34.0
	var art := UiSkin.image(null if empty else Art.icon(Art.gear_art(piece)), sprite_size, sprite_size)
	art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(art)
	var identity := VBoxContainer.new()
	identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(identity)
	var row := HBoxContainer.new()
	identity.add_child(row)
	var name := UiSkin.label("Empty slot" if empty else item_name(piece), 18 if smith else 15)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name.tooltip_text = name.text
	row.add_child(name)
	var lock := Button.new()
	lock.custom_minimum_size = Vector2(44, 44)
	lock.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	row.add_child(lock)
	lock.disabled = empty or piece.get("unsellable", false)
	if empty:
		lock.modulate.a = 0.0
	else:
		var locked := Market.sale_locked(piece)
		lock.accessibility_name = "Unlock item for sale" if locked else "Lock item against sale"
		lock.tooltip_text = lock.accessibility_name
		lock.draw.connect(draw_lock.bind(lock, locked, tone))
		lock.pressed.connect(ui.click_for.bind(ui.panel, change_lock.bind(piece.id)))
	identity.add_child(UiSkin.label("—" if empty else ui.rarity_name(piece), 15, tone))
	identity.add_child(UiSkin.title("—" if empty else "+%d" % piece.upgrade, 19))
	stack.add_child(HSeparator.new())
	for stat in Advancement.STATS:
		var line := HBoxContainer.new()
		line.custom_minimum_size.y = 25 if smith else 21
		stack.add_child(line)
		var caption: Label = UiSkin.label(ui.ATTRIBUTES[stat], 15, UiSkin.MUTED)
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(caption)
		var original := Market.original_stat(piece, stat)
		var bonus: int = piece.get("advance_bonus", {}).get(stat, 0)
		var color := UiSkin.TEXT
		if selected and not smith and not empty:
			var other := Market.effective_stat(baseline, stat)
			if original + bonus != other:
				color = UiSkin.GOOD if original + bonus > other else UiSkin.BAD
		line.add_child(UiSkin.label(str(original), 16, color))
		if bonus > 0:
			line.add_child(UiSkin.label("(+%d)" % bonus, 16, color if selected and not smith else UiSkin.GOOD))
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(spacer)
	if smith:
		build_smith_actions(stack, piece)
	else:
		build_equip_actions(stack, piece, baseline, selected)

func build_equip_actions(stack: VBoxContainer, piece: Dictionary, baseline: Dictionary, selected: bool) -> void:
	var problem := equip_problem(piece) if selected else ""
	var reason := UiSkin.label(problem, 14, UiSkin.MUTED)
	reason.custom_minimum_size.y = 20
	reason.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	reason.tooltip_text = problem
	stack.add_child(reason)
	var already: bool = not piece.is_empty() and piece.id == baseline.get("id")
	var buttons := HBoxContainer.new()
	stack.add_child(buttons)
	var action := "Equipped" if not selected or already else "Equip"
	var primary: Button = ui.button_on(buttons, action, equip.bind(false), selected and not already and problem.is_empty(), selected)
	primary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if selected and already and problem.is_empty():
		ui.button_on(buttons, "Unequip", equip.bind(true))

func equip_problem(piece: Dictionary) -> String:
	var slot: Dictionary = ui.game.slot
	if piece.is_empty():
		return "Select an item"
	if not slot.raid.is_empty() or ui.game.world == "Dungeon":
		return "Available in the village"
	if slot.overflow.has(piece):
		return "Collect from home storage"
	if Market.companion_equipped(slot, piece.id):
		return "Equipped by a companion"
	if piece["class"] != slot["class"]:
		return "Requires " + piece["class"]
	if piece.required > slot.level:
		return "Requires level %d" % piece.required
	return ""

func equip(unequip: bool) -> void:
	var candidate: Dictionary = ui.game.slot.duplicate(true)
	var piece := find_piece(candidate, selected_id)
	if not equip_problem(piece).is_empty():
		return
	if unequip:
		if candidate.equipped.get(category) != selected_id:
			return
		candidate.equipped.erase(category)
	elif not Market.equip(candidate, piece):
		return
	if ui.game.commit(candidate):
		refresh()

func build_smith_actions(stack: VBoxContainer, piece: Dictionary) -> void:
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 5)
	stack.add_child(actions)
	var current: int = piece.get("upgrade", 0)
	var targets := [mini(current + 1, 30), mini(current + 5, 30), 30, 0]
	var labels := ["Advance", "+5 Advance", "Max Advance", "Reset"]
	var slot: Dictionary = ui.game.slot
	for index in targets.size():
		var box := PanelContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_theme_stylebox_override("panel", UiSkin.inset(UiSkin.RAISED, UiSkin.LINE, 5))
		actions.add_child(box)
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 3)
		box.add_child(column)
		var target: int = targets[index]
		var cost := Advancement.quote(piece, target)
		var enabled := Advancement.affordable(slot, cost)
		if index == 3:
			enabled = current > 0
			column.add_child(UiSkin.label("Free", 15))
		elif cost.is_empty():
			column.add_child(UiSkin.label("—", 15))
		else:
			column.add_child(ui.currency_row(cost.bronze, 14, 15))
			for material in cost.materials:
				var line := requirement(column, Art.item_icon(material), int(slot.items.get(material, 0)), cost.materials[material])
				line.tooltip_text = material
			if not cost.trophies.is_empty():
				for trophy in cost.trophies:
					if cost.trophies.size() > 2:
						column.add_child(UiSkin.label("%d trophy types" % cost.trophies.size(), 13))
						break
					requirement(column, Art.item_icon(trophy), int(slot.items.get(trophy, 0)), cost.trophies[trophy])
			if slot.bronze < cost.bronze:
				column.add_child(UiSkin.label("Insufficient coins", 13, UiSkin.BAD))
		var spacer := Control.new()
		spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		column.add_child(spacer)
		ui.button_on(column, labels[index], confirm_advancement.bind(selected_id, target, current), enabled, index < 3)

func requirement(parent: VBoxContainer, icon: String, owned: int, needed: int) -> HBoxContainer:
	var line := HBoxContainer.new()
	parent.add_child(line)
	line.add_child(UiSkin.image(Art.icon(icon), 16, 16))
	line.add_child(UiSkin.label("%d/%d" % [owned, needed], 14, UiSkin.GOOD if owned >= needed else UiSkin.BAD))
	return line

func confirm_advancement(id: String, target: int, current: int) -> void:
	var slot: Dictionary = ui.game.slot
	var piece := find_piece(slot, id)
	if piece.is_empty() or piece.upgrade != current:
		return
	if target == 0:
		ui.show_confirmation("Reset equipment?", "Return to +0 and clear advancement bonuses. Materials and currency are not refunded.",
			"Reset", transact.bind(id, target, current, slot.revision), "", "hammer")
		return
	var cost := Advancement.quote(piece, target)
	if not Advancement.affordable(slot, cost):
		return
	var text := "+%d to +%d\n" % [current, target]
	for material in cost.materials:
		text += "%s: %d needed, %d owned\n" % [material, cost.materials[material], slot.items.get(material, 0)]
	for trophy in cost.trophies:
		text += "%s: %d needed, %d owned\n" % [trophy, cost.trophies[trophy], slot.items.get(trophy, 0)]
	ui.show_confirmation("Upgrade Equipment", text.strip_edges(), "Confirm",
		transact.bind(id, target, current, slot.revision), "", "hammer", cost.bronze)

func transact(id: String, target: int, current: int, revision: int) -> void:
	if ui.game.world != "Interior" or ui.game.building != 2 or ui.game.slot.revision != revision:
		return
	var candidate: Dictionary = ui.game.slot.duplicate(true)
	var piece := find_piece(candidate, id)
	if piece.is_empty() or piece.upgrade != current or not candidate.raid.is_empty() or not candidate.gear.has(piece):
		return
	if target == 0 and current > 0:
		Advancement.reset(piece)
	elif Advancement.advance(candidate, piece, target, ui.game.rng):
		for step in range(current + 1, target + 1):
			AchievementRules.record_upgrade(candidate, step)
	else:
		return
	if ui.game.commit(candidate):
		refresh()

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
