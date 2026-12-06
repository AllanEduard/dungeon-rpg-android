extends RefCounted

const UiSkin = preload("res://scripts/ui_skin.gd")
const ChoiceGrid = preload("res://scripts/ui_choice_grid.gd")
const Art = preload("res://scripts/rpg_art.gd")
const MOSS := UiSkin.STAMINA

var ui

var confirmation: ColorRect
var panel: PanelContainer
var backdrop: ColorRect
var scroll: ScrollContainer
var stack: VBoxContainer
var body: HBoxContainer
var footer: HBoxContainer
var feedback: Label
var heading_text := ""
var rows: VBoxContainer
var modal_back := Callable()
var compact_size := Vector2.ZERO
var style := UiSkin.THEME.get_stylebox("panel", "PanelContainer")
var shell_title: Label
var detail_pane: PanelContainer
var detail_action_row: VBoxContainer
var detail_fraction := 0.40

func _init(interface) -> void:
	ui = interface

func close_panel() -> void:
	detail_pane = null
	detail_action_row = null
	modal_back = Callable()
	dismiss_confirmation()
	if is_instance_valid(backdrop):
		backdrop.hide()
		backdrop.queue_free()
		backdrop = null
	if is_instance_valid(panel):
		panel.queue_free()
		panel.hide()
		panel = null
	ui.game.blocked = false
	if is_instance_valid(ui.start_screen):
		ui.start_screen.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
		ui.start_screen.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	ui.hud.release_touch()

func open_panel(heading: String, compact_extent: Vector2 = Vector2.ZERO) -> void:
	var updating := is_instance_valid(panel) and heading == heading_text
	var old_offset := scroll.scroll_vertical if is_instance_valid(scroll) and updating else 0
	close_panel()
	heading_text = heading
	ui.game.blocked = true
	ui.start_screen.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	ui.start_screen.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	backdrop = ColorRect.new()
	backdrop.color = Color(0.035, 0.035, 0.055, 0.70)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	backdrop.mouse_force_pass_scroll_events = false
	ui.root.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", style)
	ui.root.add_child(panel)
	var frame := panel
	frame.draw.connect(func(): UiSkin.corners(frame, UiSkin.GOLD.darkened(0.17)))
	compact_size = compact_extent
	fit_panel()
	panel.minimum_size_changed.connect(fit_panel, CONNECT_DEFERRED)

	stack = VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_PASS
	stack.add_theme_constant_override("separation", 7)
	panel.add_child(stack)
	shell_title = UiSkin.title(heading)
	shell_title.add_theme_font_size_override("font_size", 27)
	stack.add_child(shell_title)
	stack.add_child(HSeparator.new())
	body = HBoxContainer.new()
	body.mouse_filter = Control.MOUSE_FILTER_PASS
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 9)
	stack.add_child(body)
	scroll = scroll_list(body)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows = VBoxContainer.new()
	rows.mouse_filter = Control.MOUSE_FILTER_PASS
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 8)
	scroll.add_child(rows)
	footer = HBoxContainer.new()
	footer.mouse_filter = Control.MOUSE_FILTER_PASS
	footer.add_theme_constant_override("separation", 6)
	stack.add_child(footer)
	feedback = UiSkin.label("", 14, UiSkin.GOLD)
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(feedback)
	if not updating:
		panel.modulate.a = 0.84
		panel.create_tween().tween_property(panel, "modulate:a", 1.0, 0.14)
	if old_offset > 0:
		restore_scroll(scroll, old_offset)

func fit_panel() -> void:
	if not is_instance_valid(panel):
		return
	var safe: Rect2 = ui.hud.view_safe
	var extent := safe.size if compact_size == Vector2.ZERO else compact_size.min(safe.size - Vector2(28, 28))
	if is_instance_valid(detail_pane):
		detail_pane.custom_minimum_size.x = clampf((extent.x - 54) * detail_fraction, 232, 445)
	panel.size = extent
	panel.position = safe.position if compact_size == Vector2.ZERO else (safe.get_center() - panel.size * 0.5).round()

func header_exit(action: Callable, label: String, enabled: bool = true) -> void:
	var header := shell_title.get_parent() as HBoxContainer
	if header == null:
		header = HBoxContainer.new()
		stack.add_child(header)
		stack.move_child(header, 0)
		shell_title.reparent(header)
		shell_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var previous := header.get_node_or_null("HeaderClose")
	if previous != null:
		header.remove_child(previous)
		previous.queue_free()
	close_button(header, action, label, enabled)

func close_button(header: HBoxContainer, action: Callable, label: String, enabled: bool = true) -> void:
	var close := button_on(header, "×", action, enabled)
	close.name = "HeaderClose"
	close.custom_minimum_size.x = UiSkin.TOUCH_HEIGHT
	close.add_theme_font_size_override("font_size", 27)
	close.accessibility_name = label
	close.tooltip_text = label

func wallet_balance() -> HBoxContainer:
	var balance := UiSkin.currency(ui.game.slot.bronze, 16, 20, true)
	balance.name = "WalletBalance"
	return balance

func add_wallet() -> void:
	var header := shell_title.get_parent() as HBoxContainer
	var balance := wallet_balance()
	header.add_child(balance)
	header.move_child(balance, header.get_child_count() - 2)

func refresh_wallet() -> void:
	var balance := shell_title.get_parent().get_node_or_null("WalletBalance") as HBoxContainer
	if balance != null:
		UiSkin.update_currency(balance, ui.game.slot.bronze, 16, 20, true)

func open_page(heading: String, exit: Callable) -> HBoxContainer:
	open_panel(heading)
	panel.add_theme_stylebox_override("panel", UiSkin.inset(Color("#141419"), UiSkin.LINE, 8))
	fit_panel()
	stack.add_theme_constant_override("separation", 7)
	body.add_theme_constant_override("separation", 7)
	rows.add_theme_constant_override("separation", 6)
	header_exit(exit, "Close " + heading)
	modal_back = exit
	footer.hide()
	return shell_title.get_parent() as HBoxContainer

func sidebar(options: Array, active: String, choose: Callable, width: float = 118) -> void:
	var surface := PanelContainer.new()
	surface.custom_minimum_size.x = width
	surface.add_theme_stylebox_override("panel", UiSkin.inset(Color("#1f2028"), Color.TRANSPARENT, 5))
	body.add_child(surface)
	body.move_child(surface, 0)
	var list := scroll_list(surface)
	var links := VBoxContainer.new()
	links.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	links.add_theme_constant_override("separation", 3)
	list.add_child(links)
	for key in options:
		var label: String = "Supplies and\nMaterials" if key == "Supplies and Materials" else ("Weapons" if key == "Weapon" else key)
		var button := button_on(links, label, choose.bind(key), true, key == active)
		button.custom_minimum_size = Vector2(0, 42)
		button.add_theme_font_size_override("font_size", 16)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if key != active:
			button.add_theme_stylebox_override("normal", UiSkin.inset(Color.TRANSPARENT, Color.TRANSPARENT, 8))

func scroll_list(parent: Container) -> ScrollContainer:
	var result := ScrollContainer.new()
	result.scroll_deadzone = 12
	result.follow_focus = true
	result.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	result.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(result)
	return result

func restore_scroll(target: ScrollContainer, value: int) -> void:
	await ui.get_tree().process_frame
	if is_instance_valid(target) and target == scroll:
		target.scroll_vertical = value

func info(line: String) -> void:
	var label := UiSkin.label(line, 15, UiSkin.MUTED)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(label)

func message_in_panel(line: String) -> void:
	if is_instance_valid(feedback):
		feedback.text = line
		feedback.tooltip_text = line
		if feedback.get_parent() == footer:
			footer.show()

func click(action: Callable) -> void:
	ui.game.audio.play_sound("select")
	action.call()

func click_for(owner: PanelContainer, action: Callable) -> void:
	if is_instance_valid(owner) and owner == panel and owner.is_visible_in_tree():
		click(action)

func button_on(parent: Container, label: String, action: Callable, enabled: bool = true, active: bool = false) -> Button:
	var button := Button.new()
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	button.text = label
	var label_width: float = UiSkin.THEME.default_font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1,
		UiSkin.THEME.default_font_size).x
	button.custom_minimum_size = Vector2(maxf(label_width + 24.0, 70.0), UiSkin.TOUCH_HEIGHT)
	button.tooltip_text = label
	button.disabled = not enabled
	button.pressed.connect(click_for.bind(panel, action))
	UiSkin.button_styles(button, UiSkin.GOLD if active else UiSkin.LINE, active, active)
	parent.add_child(button)
	return button

func back() -> bool:
	if dismiss_confirmation():
		return true
	if modal_back.is_valid():
		modal_back.call()
		return true
	return ui.start_screen.visible and ui.start_screen.back()

func option(label: String, action: Callable, enabled: bool = true) -> void:
	if label == "Back":
		modal_back = action
		header_exit(action, "Back", enabled)
		return
	var fixed := label in ["Leave service", "Back to village", "Resume", "Cancel"]
	if fixed:
		modal_back = action
	button_on(footer if fixed else rows, label, action, enabled)

func grid(fit_viewport: bool = false) -> GridContainer:
	var result := ChoiceGrid.new()
	result.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if fit_viewport:
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
		result.column_viewport = scroll
	rows.add_child(result)
	return result

func tile(deck: GridContainer, label: String, icon_id: String, caption: String, action: Callable,
		enabled: bool = true, accent: Color = UiSkin.LINE, selected: bool = false, portrait: bool = false, cost: int = -1) -> Button:
	var icon := Art.portrait(icon_id) if portrait else Art.icon(icon_id)
	return deck.choice(label, icon, caption, click_for.bind(panel, action), enabled, accent, selected, portrait, [cost] if cost >= 0 else [])

func top_row(parent: VBoxContainer = null) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_theme_constant_override("separation", 5)
	if parent == null:
		stack.add_child(row)
		stack.move_child(row, body.get_index())
	else:
		parent.add_child(row)
	return row

func stat_card(parent: Container, icon: String, caption: String, value: String, tone: Color) -> void:
	var column := inset_column(parent)
	var meter := UiSkin.image(Art.icon(icon), 26)
	column.add_child(meter)
	var label := UiSkin.title(value, 23, tone)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(label)
	var meta := UiSkin.label(caption, 13, UiSkin.MUTED)
	meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(meta)

func inset_column(parent: Container, fill: Color = UiSkin.RECESSED, width: float = 0.0, margin: float = 12.0) -> VBoxContainer:
	var surface := PanelContainer.new()
	surface.custom_minimum_size.x = width
	surface.mouse_filter = Control.MOUSE_FILTER_PASS
	surface.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	surface.add_theme_stylebox_override("panel", UiSkin.inset(fill, UiSkin.LINE, margin))
	parent.add_child(surface)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_PASS
	surface.add_child(column)
	return column

func illustrated_line(parent: Container, icon: String, heading: String, description: String, extent: float = 40.0) -> void:
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_PASS
	line.add_theme_constant_override("separation", 12)
	parent.add_child(line)
	line.add_child(UiSkin.image(Art.icon(icon), extent, extent))
	var copy := VBoxContainer.new()
	copy.mouse_filter = Control.MOUSE_FILTER_PASS
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.add_theme_constant_override("separation", 3)
	line.add_child(copy)
	if not heading.is_empty():
		var title_label := UiSkin.title(heading, 17)
		title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		copy.add_child(title_label)
	if not description.is_empty():
		inspect_line(copy, description, UiSkin.TEXT)

func value_line(parent: Container, icon: String, label: String, value: String, tone: Color = UiSkin.TEXT, font_size: int = 15) -> void:
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_PASS
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_theme_constant_override("separation", 5)
	parent.add_child(line)
	line.add_child(UiSkin.image(Art.icon(icon), 18, 18))
	line.add_child(UiSkin.label(label, font_size, UiSkin.MUTED))
	var amount := UiSkin.label(value, font_size, tone)
	amount.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.add_child(amount)

func currency_row(bronze: int, point_size: int = 15, extent: float = 19.0) -> HBoxContainer:
	return UiSkin.currency(bronze, point_size, extent)

func fill_currency(row: HBoxContainer, bronze: int, point_size: int, extent: float) -> void:
	UiSkin.update_currency(row, bronze, point_size, extent)

func dropdown(parent: Container, labels: Array, selected: String, on_change: Callable, width: int) -> void:
	var control := OptionButton.new()
	control.custom_minimum_size = Vector2(width, UiSkin.TOUCH_HEIGHT)
	control.fit_to_longest_item = false
	control.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	UiSkin.button_styles(control)
	for value in labels:
		control.add_item(value)
	var index := labels.find(selected)
	control.select(maxi(0, index))
	control.item_selected.connect(func(picked: int): on_change.call(labels[picked]))
	parent.add_child(control)

func inspector(title_value: String, icon_id: String = "", portrait: bool = false, width_fraction: float = 0.40,
		art_size: int = 58, fixed_actions: bool = false, accent: Color = UiSkin.GOLD, header_status: Label = null) -> VBoxContainer:
	detail_pane = PanelContainer.new()
	detail_pane.mouse_filter = Control.MOUSE_FILTER_STOP
	detail_fraction = width_fraction
	detail_pane.custom_minimum_size.x = clampf((panel.size.x - 54) * width_fraction, 232, 445)
	detail_pane.add_theme_stylebox_override("panel", UiSkin.inset(UiSkin.RECESSED, accent.darkened(0.47), 8 if fixed_actions else 12))
	body.add_child(detail_pane)
	var interior := VBoxContainer.new()
	interior.mouse_filter = Control.MOUSE_FILTER_PASS
	detail_pane.add_child(interior)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_PASS
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if fixed_actions:
		interior.add_theme_constant_override("separation", 4)
		column.add_theme_constant_override("separation", 3)
		column.size_flags_vertical = Control.SIZE_EXPAND_FILL
		interior.add_child(column)
		art_size = mini(art_size, 38)
	else:
		scroll_list(interior).add_child(column)
	var heading := HBoxContainer.new()
	heading.mouse_filter = Control.MOUSE_FILTER_PASS
	column.add_child(heading)
	if not icon_id.is_empty():
		var emblem := PanelContainer.new()
		emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
		emblem.add_theme_stylebox_override("panel", UiSkin.inset(UiSkin.RAISED, accent.darkened(0.22), 3))
		emblem.add_child(UiSkin.image(Art.portrait(icon_id) if portrait else Art.icon(icon_id), art_size, art_size))
		heading.add_child(emblem)
	var title_label := UiSkin.title(title_value, 19, accent)
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(title_label)
	if header_status != null:
		header_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		heading.add_child(header_status)
	if not fixed_actions:
		column.add_child(HSeparator.new())
	if fixed_actions:
		detail_action_row = VBoxContainer.new()
		detail_action_row.mouse_filter = Control.MOUSE_FILTER_PASS
		detail_action_row.add_theme_constant_override("separation", 3)
		interior.add_child(detail_action_row)
	return column

func inspect_line(column: Container, value: String, tone: Color = UiSkin.MUTED) -> void:
	var label := UiSkin.label(value, 14, tone)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(label)

func standalone_confirmation(title_text: String, description: String, action_text: String,
		action: Callable, icon: String, problem: String = "") -> void:
	open_panel(title_text, Vector2(570, 260))
	dialog_copy(rows, icon, description, problem)
	option("Cancel", close_panel)
	button_on(footer, action_text, action, problem.is_empty(), true)

func dialog_copy(parent: Container, icon: String, description: String, problem: String) -> void:
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_PASS
	line.add_theme_constant_override("separation", 16)
	parent.add_child(line)
	var face := PanelContainer.new()
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.add_theme_stylebox_override("panel", UiSkin.inset(UiSkin.RECESSED, UiSkin.LINE, 7))
	face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	face.add_child(UiSkin.image(Art.icon(icon), 64, 68))
	line.add_child(face)
	var description_column := VBoxContainer.new()
	description_column.mouse_filter = Control.MOUSE_FILTER_PASS
	description_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	description_column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(description_column)
	inspect_line(description_column, description, UiSkin.TEXT)
	if not problem.is_empty():
		inspect_line(description_column, problem, UiSkin.BAD)

func open_dialog(title_text: String) -> VBoxContainer:
	if is_instance_valid(confirmation) or not is_instance_valid(panel):
		return null
	ui.hud.release_touch()
	panel.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	panel.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	confirmation = ColorRect.new()
	confirmation.color = Color(0.04, 0.04, 0.06, 0.72)
	confirmation.mouse_filter = Control.MOUSE_FILTER_STOP
	confirmation.mouse_force_pass_scroll_events = false
	ui.root.add_child(confirmation)
	confirmation.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.position = ui.hud.view_safe.position
	center.size = ui.hud.view_safe.size
	confirmation.add_child(center)
	var dialog := PanelContainer.new()
	dialog.custom_minimum_size.x = minf(530.0, ui.hud.view_safe.size.x - 36.0)
	dialog.draw.connect(func(): UiSkin.corners(dialog))
	center.add_child(dialog)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	dialog.add_child(column)
	column.add_child(UiSkin.title(title_text, 25))
	column.add_child(HSeparator.new())
	return column

func dialog_actions(parent: VBoxContainer) -> HBoxContainer:
	var buttons_row := HBoxContainer.new()
	buttons_row.alignment = BoxContainer.ALIGNMENT_END
	parent.add_child(buttons_row)
	return buttons_row

func show_confirmation(title_text: String, description: String, action_text: String, action: Callable,
		problem: String = "", icon: String = "shield", amount: int = -1) -> void:
	var column := open_dialog(title_text)
	if column == null:
		return
	if amount >= 0:
		var title := column.get_child(0) as Label
		var header := HBoxContainer.new()
		column.add_child(header)
		column.move_child(header, 0)
		title.reparent(header)
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		header.add_child(wallet_balance())
		close_button(header, dismiss_confirmation, "Cancel")
	dialog_copy(column, icon, description, problem)
	if amount >= 0:
		coin_line(column, "Amount", amount)
	var buttons_row := dialog_actions(column)
	var cancel := button_on(buttons_row, "Cancel", dismiss_confirmation)
	var owner := confirmation
	button_on(buttons_row, action_text, func():
		if confirmation == owner and dismiss_confirmation():
			action.call(), problem.is_empty(), true)
	cancel.grab_focus()

func dismiss_confirmation() -> bool:
	if not is_instance_valid(confirmation):
		return false
	confirmation.hide()
	confirmation.queue_free()
	confirmation = null
	if is_instance_valid(panel):
		panel.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
		panel.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	return true

func guild_card(parent: Container, label: String, action: Callable, accent: Color = UiSkin.LINE,
		selected: bool = false) -> VBoxContainer:
	var card := Button.new()
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	card.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.accessibility_name = label
	card.pressed.connect(click_for.bind(panel, action))
	UiSkin.button_styles(card, accent, selected)
	parent.add_child(card)
	var column := VBoxContainer.new()
	column.name = "CardContent"
	column.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	card.add_child(column)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.offset_left = 11
	column.offset_right = -11
	column.offset_top = 8
	column.offset_bottom = -8
	column.add_theme_constant_override("separation", 3)
	if parent is ChoiceGrid:
		card.custom_minimum_size = parent.cell_size
		column.minimum_size_changed.connect(parent.queue_card_height_update)
		parent.queue_card_height_update()
	else:
		column.minimum_size_changed.connect(func():
			card.custom_minimum_size.y = maxf(48.0, column.get_combined_minimum_size().y + 16.0))
		card.custom_minimum_size.y = column.get_combined_minimum_size().y + 16.0
	return column

func progress_meter(value: int, maximum: int, tone: Color = MOSS) -> ProgressBar:
	var meter := ProgressBar.new()
	meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meter.show_percentage = false
	meter.custom_minimum_size.y = 7
	meter.max_value = maximum
	meter.value = clampi(value, 0, maximum)
	meter.add_theme_stylebox_override("background", UiSkin.box(Color("#382f37"), UiSkin.LINE.darkened(0.24), 3))
	meter.add_theme_stylebox_override("fill", UiSkin.box(tone, tone, 3))
	return meter

func coin_line(parent: Container, caption: String, amount: int) -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 9)
	parent.add_child(line)
	line.add_child(UiSkin.label(caption, 14, UiSkin.GOLD))
	line.add_child(currency_row(amount, 14, 18))

func guild_filters(options: Array, selected: String, on_change: Callable, icons: Dictionary = {}) -> void:
	var header := top_row()
	var strip := ScrollContainer.new()
	strip.mouse_filter = Control.MOUSE_FILTER_PASS
	strip.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	strip.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	strip.scroll_deadzone = 12
	strip.follow_focus = true
	header.add_child(strip)
	var chips := HBoxContainer.new()
	chips.mouse_filter = Control.MOUSE_FILTER_PASS
	chips.add_theme_constant_override("separation", 5)
	strip.add_child(chips)
	var current: Button
	for filter in options:
		var button := button_on(chips, filter, on_change.bind(filter), true, filter == selected)
		button.add_theme_font_size_override("font_size", 14)
		button.custom_minimum_size.x = 54
		if icons.has(filter):
			button.icon = Art.icon(icons[filter])
			button.add_theme_constant_override("icon_max_width", 16)
		if filter == selected:
			current = button
	if is_instance_valid(current):
		strip.ensure_control_visible.call_deferred(current)
